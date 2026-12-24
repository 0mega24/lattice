//! Screens: what is connected, changes through Shale with a timed way back, and saved layouts.
use crate::sys::{self, Res};
use crate::wayland::{self, Mode, Output};
use rustix::fs::{FlockOperation, flock};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::collections::BTreeMap;
use std::fmt::Write;
use std::fs::{self, File};
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

const TRANSFORMS: [&str; 8] =
    ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"];
/// Shale takes this range and, like `wp_fractional_scale_v1`, uses steps of 1/120.
const SCALE: std::ops::RangeInclusive<f64> = 0.5..=8.0;
/// Seconds to say that a new layout is good.
const TEST: f64 = 25.0;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
struct Layout {
    identity: String,
    connector: String,
    enabled: bool,
    x: i32,
    y: i32,
    width: i32,
    height: i32,
    refresh: i32,
    scale: f64,
    transform: u32,
}

#[derive(Serialize, Deserialize)]
struct Pending {
    token: String,
    deadline: f64,
    before: Vec<Layout>,
    after: Vec<Layout>,
}

#[derive(Serialize, Deserialize)]
struct Saved {
    version: u32,
    profiles: BTreeMap<String, Vec<Layout>>,
}

fn snap(scale: f64) -> f64 {
    (scale * 120.0).round() / 120.0
}

/// At most six digits, without zeros at the end.
fn short(value: f64) -> String {
    let whole = value.abs().max(1e-9).log10().floor() as i32 + 1;
    let text = format!("{value:.*}", usize::try_from(6 - whole.max(0)).unwrap_or(0));
    if text.contains('.') { text.trim_end_matches('0').trim_end_matches('.').to_owned() } else { text }
}

fn now() -> f64 {
    SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs_f64()
}

impl From<&Output> for Layout {
    fn from(o: &Output) -> Self {
        Self {
            identity: o.identity.clone(),
            connector: o.connector.clone(),
            enabled: o.enabled,
            x: o.x,
            y: o.y,
            width: o.width,
            height: o.height,
            refresh: o.refresh,
            // Shale reports it in steps of 1/256: snap, so that saved layouts compare as equal.
            scale: snap(o.scale),
            transform: o.transform,
        }
    }
}

fn layouts(outputs: &[Output]) -> Vec<Layout> {
    outputs.iter().map(Into::into).collect()
}

struct Displays {
    runtime: PathBuf,
    saved: PathBuf,
    lua: PathBuf,
}

fn load<T: for<'a> Deserialize<'a>>(path: &Path) -> Res<Option<T>> {
    match fs::read_to_string(path) {
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(None),
        text => Ok(Some(serde_json::from_str(&text?).map_err(|e| format!("{}: {e}", path.display()))?)),
    }
}

fn discover() -> Res<Vec<Output>> {
    let mut outputs = wayland::outputs()?;
    for o in &mut outputs {
        // The serial number survives a change of connector on a dock. Screens with the same identity
        // keep their connector in it, so two of a kind are not swapped.
        let last = if o.serial.is_empty() { &o.connector } else { &o.serial };
        o.identity = [&o.make, &o.model, last].map(String::as_str).join(":");
        let listed = o.modes.iter().any(|m| (m.width, m.height, m.refresh) == (o.width, o.height, o.refresh));
        if o.width > 0 && o.height > 0 && !listed {
            o.modes.push(Mode { width: o.width, height: o.height, refresh: o.refresh, preferred: false });
        }
        o.modes.sort_by_key(|m| (-m.width, -m.height, -m.refresh));
        if o.width == 0
            && let Some(m) = o.modes.iter().find(|m| m.preferred).or(o.modes.first())
        {
            (o.width, o.height, o.refresh) = (m.width, m.height, m.refresh);
        }
    }
    let all: Vec<String> = outputs.iter().map(|o| o.identity.clone()).collect();
    for o in &mut outputs {
        if all.iter().filter(|i| **i == o.identity).count() > 1 {
            o.identity = format!("{}:{}", o.identity, o.connector);
        }
    }
    outputs.sort_by(|a, b| a.connector.cmp(&b.connector));
    Ok(outputs)
}

/// The key of a saved layout: the identities as JSON in plain ASCII.
fn signature<'a>(identities: impl Iterator<Item = &'a String>) -> String {
    let mut all: Vec<&String> = identities.collect();
    all.sort();
    let mut out = String::new();
    for c in json!(all).to_string().chars() {
        if c.is_ascii() {
            out.push(c);
        } else {
            for unit in c.encode_utf16(&mut [0; 2]) {
                let _ = write!(out, "\\u{unit:04x}");
            }
        }
    }
    out
}

fn whole(item: &Value, field: &str, low: i32, high: i32) -> Res<i32> {
    let value = item[field].as_f64().filter(|v| v.fract() == 0.0 && (low.into()..=high.into()).contains(v));
    value
        .map(|v| v as i32)
        .ok_or_else(|| format!("Invalid {field}; use a whole number from {low} to {high}").into())
}

fn validate(wanted: &Value, connected: &[Output]) -> Res<Vec<Layout>> {
    let changed = "Displays changed. Refresh the layout and try again.";
    let wanted = wanted.as_array().filter(|w| w.len() == connected.len()).ok_or(changed)?;
    let mut out: Vec<Layout> = Vec::new();
    for item in wanted {
        let output = connected.iter().find(|o| item["connector"] == o.connector.as_str()).ok_or(changed)?;
        if out.iter().any(|l| l.connector == output.connector) {
            return Err(changed.into());
        }
        let mut layout = Layout::from(output);
        layout.enabled = item["enabled"].as_bool().ok_or("Enabled must be true or false")?;
        let scale = item["scale"].as_f64().filter(|s| SCALE.contains(s));
        layout.scale = snap(scale.ok_or_else(|| {
            format!("Invalid scale; use a factor from {} to {}", SCALE.start(), SCALE.end())
        })?);
        layout.x = whole(item, "x", -32768, 32767)?;
        layout.y = whole(item, "y", -32768, 32767)?;
        layout.transform = whole(item, "transform", 0, 7)?.unsigned_abs();
        if layout.enabled {
            let mode = ["width", "height", "refresh"].map(|k| item[k].as_f64().unwrap_or(-1.0) as i32);
            let known = |m: &Mode| [m.width, m.height, m.refresh] == mode;
            if mode[0] < 1
                || mode[1] < 1
                || !(output.modes.iter().any(known) || mode == [output.width, output.height, output.refresh])
            {
                return Err(format!("Choose an advertised mode for {}", output.connector).into());
            }
            [layout.width, layout.height, layout.refresh] = mode;
        }
        out.push(layout);
    }
    if !out.iter().any(|o| o.enabled) {
        return Err("Keep at least one display enabled".into());
    }
    Ok(out)
}

fn mode_text(o: &Layout) -> String {
    let rate =
        if o.refresh > 0 { format!("@{}", short(f64::from(o.refresh) / 1000.0)) } else { String::new() };
    format!("{}x{}{rate}", o.width, o.height)
}

/// The words for `shalec monitor`: only what changes. To move or turn a screen must not set its mode.
fn changes(output: &Layout, before: Option<&Layout>) -> Vec<String> {
    let mut args = Vec::new();
    let mut add = |name: &str, value: String| args.extend([name.to_owned(), value]);
    if before.is_none_or(|b| b.enabled != output.enabled) {
        add("--enabled", output.enabled.to_string());
    }
    if !output.enabled {
        return args;
    }
    // A screen that comes on gets everything.
    let old = before.filter(|b| b.enabled);
    if old.is_none_or(|b| {
        (b.width, b.height) != (output.width, output.height)
            || output.refresh > 0 && b.refresh != output.refresh
    }) {
        add("--mode", mode_text(output));
    }
    if old.is_none_or(|b| (snap(b.scale) - snap(output.scale)).abs() > 1e-9) {
        add("--scale", short(output.scale));
    }
    if old.is_none_or(|b| b.transform != output.transform) {
        add("--transform", TRANSFORMS[output.transform as usize % 8].into());
    }
    if old.is_none_or(|b| (b.x, b.y) != (output.x, output.y)) {
        add("--pos", format!("{},{}", output.x, output.y));
    }
    args
}

/// The connector of Shale's primary screen.
fn primary() -> Option<String> {
    let text =
        sys::output(sys::shalec().ok()?.args(["query", "-M", "--json"]), Duration::from_secs(1)).ok()?;
    let screens: Value = serde_json::from_str(&text).ok()?;
    let first = screens.as_array()?.iter().find(|s| s["primary"] == true)?;
    first["connector"].as_str().map(Into::into)
}

/// `configure`, and the primary stays the one it was: without a set one Shale takes the first from the top left, so
/// a screen that moves above it would become the primary.
fn configure(outputs: &[Layout], before: &[Layout], all: bool) -> Vec<String> {
    let main = primary();
    let mut errors = arrange(outputs, before, all);
    if let Some(main) = main.filter(|m| outputs.iter().any(|o| o.enabled && o.connector == *m))
        && primary().is_some_and(|now| now != main)
    {
        let set =
            |mut c: Command| sys::output(c.args(["monitor", &main, "--primary"]), Duration::from_secs(4));
        if let Err(e) = sys::shalec().and_then(set) {
            errors.push(format!("{main}: {e}"));
        }
    }
    errors
}

/// Gives the errors. Without `all` it stops at the first.
fn arrange(outputs: &[Layout], before: &[Layout], all: bool) -> Vec<String> {
    let mut errors = Vec::new();
    // Turn screens on and move them before one goes off.
    let mut order: Vec<&Layout> = outputs.iter().collect();
    order.sort_by_key(|o| !o.enabled);
    // Shale moves a screen without a set place when another one changes: each gets its place.
    let changed = outputs.iter().any(|o| !before.contains(o));
    for output in order {
        let mut args = changes(output, before.iter().find(|b| b.connector == output.connector));
        if changed && output.enabled && !args.iter().any(|a| a == "--pos") {
            args.extend(["--pos".to_owned(), format!("{},{}", output.x, output.y)]);
        }
        if args.is_empty() {
            continue;
        }
        let set = |mut c: Command| {
            sys::output(c.args(["monitor", &output.connector]).args(args), Duration::from_secs(4))
        };
        if let Err(e) = sys::shalec().and_then(set) {
            errors.push(format!("{}: {e}", output.connector));
            if !all {
                break;
            }
        }
    }
    errors
}

fn lua(outputs: &[Layout]) -> String {
    let quote = |text: &str| {
        let mut out = String::from('"');
        for c in text.chars() {
            let _ = match c {
                '\\' | '"' => write!(out, "\\{c}"),
                c if c < ' ' => write!(out, "\\{:03}", c as u32),
                c => write!(out, "{c}"),
            };
        }
        out + "\""
    };
    let mut out = String::from(
        "-- Generated by Lattice (displays). Optional: call this after monitors.setup().\nreturn function()\n",
    );
    for o in outputs {
        // Without a serial number the identity is our own key, which Shale does not know.
        let own = o.identity.matches(':').count() != 2 || o.identity.ends_with(&format!(":{}", o.connector));
        let selector = if own { &o.connector } else { &o.identity };
        let mode = if o.enabled { format!(", mode = {}", quote(&mode_text(o))) } else { String::new() };
        let _ = writeln!(
            out,
            "    monitor({}, {{pos = {{{}, {}}}, scale = {}, transform = {}, enabled = {}{mode}}})",
            quote(selector),
            o.x,
            o.y,
            short(o.scale),
            quote(TRANSFORMS[o.transform as usize % 8]),
            o.enabled,
        );
    }
    out + "end\n"
}

impl Displays {
    fn new() -> Res<Self> {
        let config = sys::config_home().join("lattice");
        let runtime = sys::runtime_dir().join("lattice-displays");
        sys::private_dir(&runtime)?;
        Ok(Self {
            runtime,
            saved: config.join("display-layouts.json"),
            lua: config.join("display-layouts.lua"),
        })
    }

    /// One change at a time. The lock ends with the file.
    fn lock(&self) -> Res<File> {
        let file = File::create(self.runtime.join("lock"))?;
        flock(&file, FlockOperation::LockExclusive)?;
        Ok(file)
    }

    fn pending_file(&self) -> PathBuf {
        self.runtime.join("pending.json")
    }

    fn error_file(&self) -> PathBuf {
        self.runtime.join("error.json")
    }

    fn profiles(&self) -> Res<Saved> {
        Ok(load(&self.saved)?.unwrap_or_else(|| Saved { version: 1, profiles: BTreeMap::new() }))
    }

    fn state(&self, outputs: &[Output]) -> Res<Value> {
        let pending: Option<Pending> = load(&self.pending_file())?;
        let error: Option<Value> = load(&self.error_file())?;
        let signature = signature(outputs.iter().map(|o| &o.identity));
        Ok(json!({
            "outputs": outputs,
            "hasSaved": self.profiles()?.profiles.contains_key(&signature),
            "signature": signature,
            "pending": pending.map(|p| json!({ "token": p.token, "deadline": p.deadline })),
            "error": error.map_or_else(|| "".into(), |e| e["error"].clone()),
        }))
    }

    fn rollback(&self, pending: &Pending) -> Res {
        let mut before = pending.before.clone();
        let mut live = Vec::new();
        if let Ok(outputs) = discover() {
            // A screen can be gone when its cable was pulled during the test.
            before.retain(|b| outputs.iter().any(|o| o.connector == b.connector));
            if !before.is_empty() && !before.iter().any(|b| b.enabled) {
                let rescue = outputs.iter().find(|o| o.enabled);
                if let Some(o) = rescue.or_else(|| outputs.iter().find(|o| o.width > 0 && o.height > 0)) {
                    before.retain(|b| b.connector != o.connector);
                    before.push(Layout { enabled: true, x: 0, y: 0, ..o.into() });
                }
            }
            live = layouts(&outputs);
        }
        let errors = configure(&before, &live, true);
        let _ = fs::remove_file(self.pending_file());
        if !errors.is_empty() {
            let text = format!("Could not fully restore the previous layout: {}", errors.join("; "));
            sys::replace(&self.error_file(), &json!({ "error": text }).to_string(), 0o600)?;
        }
        Ok(())
    }

    /// Goes back to the old layout when nobody says that the new one is good. It runs on its own, so
    /// it works when the shell is gone.
    fn watch(&self, token: &str) -> Res {
        rustix::process::setsid()?;
        loop {
            std::thread::sleep(Duration::from_millis(250));
            let _lock = self.lock()?;
            let Some(pending) = load::<Pending>(&self.pending_file())?.filter(|p| p.token == token) else {
                return Ok(());
            };
            if now() >= pending.deadline {
                return self.rollback(&pending);
            }
        }
    }

    fn keep(&self, pending: Option<Pending>, token: &Value) -> Res<Value> {
        let pending = pending
            .filter(|p| *token == p.token.as_str() && now() < p.deadline)
            .ok_or("This display test has expired")?;
        let current = discover()?;
        let key = signature(current.iter().map(|o| &o.identity));
        if key != signature(pending.after.iter().map(|o| &o.identity)) {
            return Err("Displays changed during the test; revert and refresh".into());
        }
        // Save what is really there, with the positions that Shale gave.
        let actual = layouts(&current);
        let mut saved = self.profiles()?;
        saved.profiles.insert(key, actual.clone());
        fs::create_dir_all(self.saved.with_file_name(""))?;
        sys::replace(&self.saved, &(serde_json::to_string_pretty(&saved)? + "\n"), 0o600)?;
        sys::replace(&self.lua, &lua(&actual), 0o600)?;
        fs::remove_file(self.pending_file())?;
        self.state(&current)
    }

    fn apply(&self, wanted: &Value) -> Res<Value> {
        let connected = discover()?;
        let (before, after) = (layouts(&connected), validate(wanted, &connected)?);
        let token = format!("{:x}-{}", now().to_bits(), std::process::id());
        let pending = Pending { token, deadline: now() + TEST, before, after };
        sys::replace(&self.pending_file(), &serde_json::to_string(&pending)?, 0o600)?;
        // The way back exists before the first change.
        let guard = sys::myself().and_then(|c| {
            let mut c = c;
            c.args(["run", "displays", "watch", &pending.token]);
            Ok(sys::quiet(&mut c).spawn()?)
        });
        let failed = match guard {
            Ok(_) => configure(&pending.after, &pending.before, false),
            Err(e) => vec![e.to_string()],
        };
        if let Some(error) = failed.into_iter().next() {
            self.rollback(&pending)?;
            return Err(error.into());
        }
        let _ = fs::remove_file(self.error_file());
        self.state(&discover()?)
    }

    /// Sets the saved layout of the screens that are connected now, if there is one.
    fn restore(&self) -> Res<Value> {
        let outputs = discover()?;
        let key = signature(outputs.iter().map(|o| &o.identity));
        let Some(mut profile) = self.profiles()?.profiles.remove(&key) else { return self.state(&outputs) };
        for layout in &mut profile {
            if let Some(o) = outputs.iter().find(|o| o.identity == layout.identity) {
                layout.connector.clone_from(&o.connector);
            }
        }
        let before = layouts(&outputs);
        let wanted = validate(&serde_json::to_value(profile)?, &outputs)?;
        if let Some(error) = configure(&wanted, &before, false).into_iter().next() {
            configure(&before, &layouts(&discover()?), true);
            return Err(error.into());
        }
        self.state(&discover()?)
    }

    fn handle(&self, request: &Value) -> Res<Value> {
        let _lock = self.lock()?;
        let pending: Option<Pending> = load(&self.pending_file())?;
        match request["action"].as_str().unwrap_or("query") {
            "query" => {}
            "restore" if pending.is_some() => {} // not during a test
            "revert" => {
                if let Some(pending) = pending {
                    self.rollback(&pending)?;
                }
            }
            "keep" => return self.keep(pending, &request["token"]),
            "apply" if pending.is_some() => return Err("Keep or revert the current test first".into()),
            "apply" => return self.apply(&request["outputs"]),
            "restore" => return self.restore(),
            _ => return Err("Unknown display operation".into()),
        }
        self.state(&discover()?)
    }
}

/// One request as JSON on stdin: `{"action": "query" | "apply" | "keep" | "revert" | "restore"}`.
pub fn run(args: &[&str]) -> Res {
    let displays = Displays::new()?;
    if let ["watch", token] = args {
        return displays.watch(token);
    }
    let mut line = String::new();
    std::io::stdin().read_line(&mut line)?;
    let request = if line.trim().is_empty() { Ok(json!({})) } else { serde_json::from_str(&line) };
    let answer = request.map_err(Into::into).and_then(|r| displays.handle(&r));
    println!("{}", answer.unwrap_or_else(|e| json!({ "error": e.to_string() })));
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn output(connector: &str) -> Output {
        let mode = |width, height, refresh| Mode { width, height, refresh, preferred: false };
        Output {
            connector: connector.into(),
            identity: format!("Dell:U27:{connector}é"),
            enabled: true,
            scale: 1.5,
            width: 3840,
            height: 2160,
            refresh: 59997,
            modes: vec![mode(3840, 2160, 59997), mode(2560, 1440, 143_998)],
            ..Output::default()
        }
    }

    fn wanted(change: impl Fn(&mut Value)) -> Value {
        let mut value = json!(layouts(&[output("DP-1"), output("DP-2")]));
        change(&mut value);
        value
    }

    #[test]
    fn a_layout_that_can_not_work_is_refused() {
        type Change = fn(&mut Value);
        let connected = [output("DP-1"), output("DP-2")];
        assert!(validate(&wanted(|_| ()), &connected).is_ok());
        let bad: [(&str, Change); 9] = [
            ("Displays changed", |v| v[1]["connector"] = "DP-1".into()),
            ("Displays changed", |v| v[1]["connector"] = "DP-9".into()),
            ("Displays changed", |v| *v = json!([])),
            ("Invalid scale", |v| v[0]["scale"] = 0.1.into()),
            ("Invalid scale", |v| v[0]["scale"] = "2".into()),
            ("Invalid x", |v| v[0]["x"] = 1.5.into()),
            ("Invalid transform", |v| v[0]["transform"] = 8.into()),
            ("Choose an advertised mode for DP-1", |v| v[0]["refresh"] = 60000.into()),
            ("Keep at least one", |v| (v[0]["enabled"], v[1]["enabled"]) = (false.into(), false.into())),
        ];
        for (text, change) in bad {
            let error =
                validate(&wanted(change), &connected).err().map(|e| e.to_string()).unwrap_or_default();
            assert!(error.starts_with(text), "{text}: {error}");
        }
    }

    #[test]
    fn only_changes_are_sent() {
        let before = Layout::from(&output("DP-1"));
        let with = |change: fn(&mut Layout)| {
            let mut after = before.clone();
            change(&mut after);
            changes(&after, Some(&before)).join(" ")
        };
        assert_eq!(with(|_| ()), "");
        assert_eq!(with(|o| (o.x, o.transform) = (-5, 1)), "--transform 90 --pos -5,0");
        assert_eq!(with(|o| o.scale = 4.0 / 3.0), "--scale 1.33333");
        assert_eq!(with(|o| o.enabled = false), "--enabled false");
        let mode = "--mode 2560x1440@143.998";
        assert_eq!(with(|o| (o.width, o.height, o.refresh) = (2560, 1440, 143_998)), mode);
        let on = "--enabled true --mode 3840x2160@59.997 --scale 1.5 --transform normal --pos 0,0";
        assert_eq!(changes(&before, None).join(" "), on);
    }

    #[test]
    fn saved_layouts_keep_their_key() {
        // The key that the Python version wrote.
        let key = signature(["b:é".to_owned(), "a".to_owned()].iter());
        assert_eq!(key, r#"["a","b:\u00e9"]"#);
    }
}
