//! The shell's colors for other programs: Vesktop, Spotify, GTK apps, Ghostty and Neovim.
use crate::picture;
use crate::sys::{self, Res};
use serde_json::Value;
use std::collections::HashMap;
use std::fmt::Write;
use std::fs;
use std::os::unix::fs::FileTypeExt;
use std::path::Path;
use std::process::Command;
use std::time::{Duration, SystemTime, UNIX_EPOCH};
use zbus::blocking::{Connection, Proxy, fdo::DBusProxy};
use zbus::zvariant::Value as Variant;

struct Palette(Value);

impl Palette {
    /// rrggbb; Qt may give #aarrggbb.
    fn get(&self, name: &str) -> Res<&str> {
        let text = self.0[name].as_str().map(|t| t.trim_start_matches('#')).unwrap_or_default();
        let hex = text.len().checked_sub(6).and_then(|at| text.get(at..));
        hex.filter(|h| h.bytes().all(|b| b.is_ascii_hexdigit()))
            .ok_or_else(|| format!("no color {name}").into())
    }
}

/// `colours light|dark PALETTE VESKTOP SPOTIFY`: the palette as JSON, and the themes that get it, by
/// name, empty for none. One program that fails stops no other.
pub fn sync(args: &[&str]) -> Res {
    let [mode @ ("light" | "dark"), palette, vesktop_theme, spotify_theme] = args else {
        return Err("usage: run colours light|dark PALETTE VESKTOP SPOTIFY".into());
    };
    let palette = Palette(serde_json::from_str(palette)?);
    let results = [
        ("vesktop", vesktop(&palette, vesktop_theme)),
        ("spotify", spotify(&palette, spotify_theme)),
        ("gtk", gtk(*mode == "dark")),
    ];
    let failed: Vec<String> =
        results.into_iter().filter_map(|(name, r)| r.err().map(|e| format!("{name}: {e}"))).collect();
    if failed.is_empty() { Ok(()) } else { Err(failed.join("; ").into()) }
}

/// The Vesktop theme in the folder `name`, made from the theme Midnight. Vencord watches the themes
/// folder, not the folders in it, and imports the enabled themes again when a file there changes: so
/// the entry file is written too, with a new `?v=`, which keeps Chromium from using the old colors
/// from its cache.
fn vesktop(palette: &Palette, name: &str) -> Res {
    let themes = sys::config_home().join("vesktop/themes");
    let theme = themes.join(name);
    if name.is_empty() || !theme.join("theme.css").is_file() {
        return Ok(());
    }
    let mut css = String::new();
    for (i, part) in include_str!("vesktop.css").split('@').enumerate() {
        css += if i % 2 == 1 { palette.get(part)? } else { part };
    }
    sys::replace(&theme.join("colors.css"), &css, 0o644)?;
    let stamp = SystemTime::now().duration_since(UNIX_EPOCH)?.as_nanos();
    let entry = format!(
        "/**\n * Vesktop entry: loads the theme in ./{name}/ (colors and layout).\n \
         * Written by latticectl when the colors of the shell change.\n */\n\
         @import url('./{name}/theme.css');\n@import url('./{name}/colors.css?v={stamp}');\n"
    );
    sys::replace(&themes.join("midnight.css"), &entry, 0o644)
}

/// The Spicetify theme `name`: color.ini for `spicetify apply`, and colors.css in Spotify's own
/// folder, which the theme loads again by itself.
fn spotify(palette: &Palette, name: &str) -> Res {
    // Like the shell: the window (gaps, player bar) is the background, the panels on it are the
    // surface, and things on the panels are raised.
    const ROLES: [(&str, &str); 21] = [
        ("text", "foreground"),
        ("subtext", "muted"),
        ("main", "surface"),
        ("main-elevated", "raised"),
        ("highlight", "raised"),
        ("highlight-elevated", "container"),
        ("sidebar", "background"),
        ("player", "background"),
        ("card", "raised"),
        ("shadow", ""),
        ("selected-row", "foreground"),
        ("button", "accent"),
        ("button-active", "accent"),
        ("button-disabled", "border"),
        ("tab-active", "container"),
        ("notification", "container"),
        ("notification-error", "red"),
        ("misc", "muted"),
        ("container", "container"),
        ("border", "border"),
        ("on-accent", "onAccent"),
    ];
    if name.is_empty() {
        return Ok(());
    }
    let config = sys::config_home().join("spicetify");
    let (mut ini, mut plain, mut parts) = (String::from("[Base]\n"), String::new(), String::new());
    for (role, color) in ROLES {
        let hex = if color.is_empty() { "000000" } else { palette.get(color)? };
        let rgb = u32::from_str_radix(hex, 16)?;
        writeln!(ini, "{role} = {hex}")?;
        writeln!(plain, "    --spice-{role}: #{hex};")?;
        writeln!(parts, "    --spice-rgb-{role}: {},{},{};", rgb >> 16, rgb >> 8 & 255, rgb & 255)?;
    }
    let theme = config.join("Themes").join(name);
    if theme.is_dir() {
        sys::replace(&theme.join("color.ini"), &ini, 0o600)?;
    }
    let settings = sys::read(config.join("config-xpui.ini"));
    let get = |key: &str| {
        let value =
            |line: &str| Some(line.strip_prefix(key)?.trim_start().strip_prefix('=')?.trim().to_owned());
        settings.lines().find_map(value).unwrap_or_default()
    };
    let own = Path::new(&get("spotify_path")).join("Apps/xpui");
    let ours = get("current_theme") == name;
    let folder = if ours && rustix::fs::access(&own, rustix::fs::Access::WRITE_OK).is_ok() {
        own
    } else {
        // A read-only Spotify (Nix) links its xpui/colors.css to here; the install makes the folder.
        sys::cache_home().join("spicetify")
    };
    if !folder.is_dir() {
        return Ok(());
    }
    sys::replace(&folder.join("colors.css"), &format!(":root {{\n{plain}\n{parts}}}\n"), 0o644)
}

/// GNOME's color scheme, which the desktop portal hands to Chromium, Electron, Firefox, libadwaita
/// and Qt, and the settings files of GTK 3 and 4 for what does not ask the portal.
fn gtk(dark: bool) -> Res {
    let (scheme, theme) = if dark { ("prefer-dark", "adw-gtk3-dark") } else { ("prefer-light", "adw-gtk3") };
    for version in ["3.0", "4.0"] {
        let folder = sys::config_home().join(format!("gtk-{version}"));
        let path = folder.join("settings.ini");
        let old = fs::read_to_string(&path).unwrap_or_else(|_| "[Settings]\n".into());
        let mut lines: Vec<String> = old.lines().map(Into::into).collect();
        let prefer = u8::from(dark).to_string();
        for (key, value) in
            [("gtk-application-prefer-dark-theme", prefer.as_str()), ("gtk-theme-name", theme)]
        {
            let new = format!("{key}={value}");
            match lines.iter_mut().find(|l| l.starts_with(&format!("{key}="))) {
                Some(line) => *line = new,
                None => lines.push(new),
            }
        }
        let new = lines.join("\n") + "\n";
        if new != old {
            fs::create_dir_all(&folder)?;
            // In place: the file can be a link into a dotfiles folder.
            fs::write(&path, new)?;
        }
    }
    let settings = |args: &[&str]| {
        let mut command = Command::new("gsettings");
        sys::output(
            command.arg(args[0]).arg("org.gnome.desktop.interface").args(&args[1..]),
            Duration::from_secs(5),
        )
    };
    for (key, value) in [("color-scheme", scheme), ("gtk-theme", theme)] {
        // Only what changed, so apps are not told to draw again for nothing.
        if settings(&["get", key])?.trim() != format!("'{value}'") {
            settings(&["set", key, value])?;
        }
    }
    Ok(())
}

/// `reload ghostty`, `reload nvim`: the running ones read their colors again.
pub fn reload(args: &[&str]) -> Res {
    match args {
        ["ghostty"] => ghostty(),
        ["nvim"] => {
            nvim();
            Ok(())
        }
        _ => Err("usage: run reload ghostty|nvim".into()),
    }
}

/// Through its GTK action on D-Bus. `SIGUSR2` does not work: Shale blocks it, and the apps it starts
/// inherit that.
fn ghostty() -> Res {
    let bus = Connection::session()?;
    let names = DBusProxy::new(&bus)?;
    for name in names.list_names()? {
        if !name.starts_with(':') {
            continue;
        }
        // By the command line and not the name: it can run through ld-linux. Nix wraps it: the
        // command line is only "ghostty" then, and the program is bin/.ghostty-wrapped.
        let Ok(pid) = names.get_connection_unix_process_id(name.clone().into()) else { continue };
        let program = fs::read_link(format!("/proc/{pid}/exe")).unwrap_or_default();
        let line = format!("{} {}", sys::read(format!("/proc/{pid}/cmdline")), program.display());
        if !line.contains("bin/ghostty") && !line.contains("bin/.ghostty") {
            continue;
        }
        let nodes: String =
            Proxy::new(&bus, name.as_str(), "/com/mitchellh", "org.freedesktop.DBus.Introspectable")?
                .call("Introspect", &())
                .unwrap_or_default();
        let node = nodes.split("<node name=\"").nth(1).and_then(|n| n.split('"').next());
        let Some(node) = node else { continue };
        let actions = Proxy::new(&bus, name.as_str(), format!("/com/mitchellh/{node}"), "org.gtk.Actions")?;
        let (none, data): (Vec<Variant<'_>>, HashMap<&str, Variant<'_>>) = (Vec::new(), HashMap::new());
        let _ = actions.call::<_, _, ()>("Activate", &("reload-config", none, data));
    }
    Ok(())
}

/// Each Neovim listens in the run folder. Those with another color scheme are left alone.
fn nvim() {
    let folder = sys::env("XDG_RUNTIME_DIR").unwrap_or_else(|| {
        let temp = sys::env("TMPDIR").unwrap_or_else(|| "/tmp".into());
        format!("{temp}/nvim.{}", sys::env("USER").unwrap_or_default())
    });
    let ask = "get(g:, \"colors_name\", \"\") ==# \"gowall\" ? execute(\"colorscheme gowall\") : \"\"";
    for name in sys::names(&folder) {
        let socket = Path::new(&folder).join(&name);
        let ours = name.starts_with("nvim.")
            && name.strip_suffix(".0").is_some()
            && fs::metadata(&socket).is_ok_and(|m| m.file_type().is_socket());
        if ours {
            let mut command = Command::new("nvim");
            command.arg("--server").arg(&socket).args(["--remote-expr", ask]);
            let _ = sys::output(&mut command, Duration::from_secs(2));
        }
    }
}

/// `gowall PROGRAM PICTURE MODE COLOURS`: gowall takes the colors of a picture and writes them for
/// the terminal and the editor. Then those read them again, and the file COLOURS is printed.
pub fn gowall(args: &[&str]) -> Res {
    let [program, picture, mode, colours] = args else {
        return Err("usage: run gowall PROGRAM PICTURE light|dark COLOURS".into());
    };
    let mut picture = Path::new(picture).to_owned();
    let kind = picture.extension().unwrap_or_default().to_ascii_lowercase();
    // It reads PNG and JPEG only.
    if !["png", "jpg", "jpeg"].iter().any(|k| *k == kind) {
        let whole = picture::read(&picture.to_string_lossy())?;
        let scale = (1920.0 / f64::from(whole.width().max(whole.height()))).min(1.0);
        let size = |side: u32| (f64::from(side) * scale).round().max(1.0) as u32;
        let all = (0.0, 0.0, f64::from(whole.width()), f64::from(whole.height()));
        let copy = sys::cache_home().join("lattice/gowall.png");
        fs::create_dir_all(copy.with_file_name(""))?;
        picture::cut(&whole, all, size(whole.width()), size(whole.height()))?.save(&copy)?;
        picture = copy;
    }
    sys::output(
        Command::new(program).args(["apply", "--mode", mode, "--"]).arg(&picture),
        Duration::from_secs(60),
    )?;
    if let Err(error) = ghostty() {
        eprintln!("ghostty: {error}");
    }
    // Neovim answers slowly, and the shell waits for the colors.
    let mut own = sys::myself()?;
    sys::quiet(own.args(["run", "reload", "nvim"])).spawn()?;
    print!("{}", fs::read_to_string(colours)?);
    Ok(())
}
