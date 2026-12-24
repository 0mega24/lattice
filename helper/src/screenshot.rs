//! What happens to a capture: the card of the shell, or a notification; and the instant full picture.
use crate::ctl;
use crate::sys::{self, Res};
use std::fs::{self, File};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::Duration;

const USAGE: &str = "usage: run screenshot freeze OUTPUT FILE | full [save|copy|both] [OUTPUT] \
                     | saved FILE | copied FILE | recorded FILE | text FILE | keep FILE | edit FILE [satty|gradia]";

fn new_file() -> Res<PathBuf> {
    let pictures = || sys::env("XDG_PICTURES_DIR").map_or_else(|| sys::home().join("Pictures"), Into::into);
    let folder = sys::env("SCREENSHOT_DIR").map_or_else(|| pictures().join("Screenshots"), PathBuf::from);
    fs::create_dir_all(&folder)?;
    Ok(folder.join(format!("Screenshot_{}.png", sys::date("%Y-%m-%d_%H-%M-%S")?)))
}

fn copy(file: &Path) -> Res {
    let status = Command::new("wl-copy").args(["--type", "image/png"]).stdin(File::open(file)?).status()?;
    if status.success() { Ok(()) } else { Err("wl-copy failed".into()) }
}

fn grim(output: Option<&str>, file: &Path) -> Res {
    let mut grim = Command::new("grim");
    if let Some(output) = output {
        grim.args(["-o", output]);
    }
    sys::output(grim.args(["-l", "1"]).arg(file), Duration::from_secs(10)).map(|_| ())
}

/// The card of the shell (surfaces/ShotCard.qml), or a notification when the shell is not there or
/// has the card off.
fn show(file: &str, kind: &str, picture: &str, title: &str) -> Res {
    if ctl::shot(file, kind) {
        return Ok(());
    }
    // It waits for the user's choice.
    let mut own = sys::myself()?;
    own.args(["run", "screenshot", "notify", file, picture, title]);
    own.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).spawn()?;
    Ok(())
}

/// The words in a picture go to the clipboard.
fn text(file: &str) -> Res {
    let mut read = Command::new("tesseract");
    let words = sys::output(read.args([file, "stdout", "--dpi", "150"]), Duration::from_secs(30))?;
    let words = words.trim();
    if words.is_empty() {
        return show(file, "blank", file, "No text found");
    }
    let mut copy = Command::new("wl-copy").stdin(Stdio::piped()).spawn()?;
    copy.stdin.take().ok_or("wl-copy has no input")?.write_all(words.as_bytes())?;
    if !copy.wait()?.success() {
        return Err("wl-copy failed".into());
    }
    show(file, "text", file, "Text copied")
}

fn notify(file: &str, picture: &str, title: &str) -> Res {
    rustix::process::setsid()?;
    let path = Path::new(file);
    let mut send = Command::new("notify-send");
    send.args(["-a", "Screenshot", "-i", picture, "-A", "open=Open", "-A", "folder=Show folder", title])
        .arg(path.file_name().unwrap_or_default());
    // Not for ever: a notification that nobody closes would keep this process.
    let Ok(choice) = sys::output(&mut send, Duration::from_secs(600)) else { return Ok(()) };
    let open = match choice.trim() {
        "open" => path,
        "folder" => path.parent().unwrap_or(path),
        _ => return Ok(()),
    };
    Err(sys::exec(Command::new("xdg-open").arg(open)))
}

fn full(action: &str, output: Option<&str>) -> Res {
    let temp = sys::runtime_dir().join(format!("shell-screenshot.{}.png", std::process::id()));
    let (file, kind) = match action {
        "copy" => (sys::runtime_dir().join("shell-screenshot-last.png"), "copied"),
        "save" | "both" => (new_file()?, "saved"),
        _ => return Err(USAGE.into()),
    };
    grim(output, &temp)?;
    // The pictures can be on another disk, where a move is not possible.
    fs::rename(&temp, &file).or_else(|_| fs::copy(&temp, &file).and_then(|_| fs::remove_file(&temp)))?;
    if action != "save" {
        copy(&file)?;
    }
    let path = file.to_string_lossy();
    show(&path, kind, &path, &format!("Screenshot {kind}"))?;
    if kind == "saved" {
        println!("{path}");
    }
    Ok(())
}

pub fn run(args: &[&str]) -> Res {
    match args {
        ["freeze", output, file] => grim(Some(output), Path::new(file)),
        ["full"] => full("both", None),
        ["full", action] => full(action, None),
        ["full", action, output] => full(action, Some(output)),
        [kind @ ("saved" | "copied"), file] => show(file, kind, file, &format!("Screenshot {kind}")),
        ["text", file] => text(file),
        ["keep", file] => fs::copy(file, new_file()?).map(|_| ()).map_err(Into::into),
        ["edit", file, "gradia"] => {
            if !Command::new("gradia").arg(file).status().is_ok_and(|s| s.success()) {
                Command::new("flatpak").args(["run", "be.alexandervanhee.gradia", file]).status()?;
            }
            Ok(())
        }
        ["edit", file, ..] => {
            // The file is written over.
            let mut satty = Command::new("satty");
            satty.args([
                "--filename",
                file,
                "--output-filename",
                file,
                "--early-exit",
                "--init-tool",
                "brush",
            ]);
            satty.args(["--copy-command", "wl-copy --type image/png"]).status()?;
            // What was saved in the editor is what gets pasted.
            copy(Path::new(file))
        }
        ["recorded", file] => {
            if !fs::metadata(file).is_ok_and(|m| m.len() > 0) {
                let mut notice = Command::new("notify-send");
                notice
                    .args(["-a", "Screen recorder", "Recording failed", "No video was written"])
                    .status()?;
                return Err("no video was written".into());
            }
            let thumb = sys::runtime_dir().join("shell-recording-thumb.png");
            let mut ffmpeg = Command::new("ffmpeg");
            ffmpeg.args(["-loglevel", "error", "-y", "-i", file, "-frames:v", "1", "-vf", "scale=600:-1"]);
            let made = sys::output(ffmpeg.arg(&thumb), Duration::from_secs(20)).is_ok();
            let picture = if made { thumb.to_string_lossy() } else { "video-x-generic".into() };
            show(file, "recorded", &picture, "Recording saved")
        }
        ["notify", file, picture, title] => notify(file, picture, title),
        _ => Err(USAGE.into()),
    }
}
