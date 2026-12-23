//! A picture of every window, the ones on hidden workspaces too, for the overview.
use crate::sys::{self, Res};
use crate::wayland;
use rustix::fs::Mode;
use serde_json::Value;
use std::path::Path;
use std::process::{Command, Stdio};
use std::time::Duration;

/// `windows FOLDER [SCALE]` prints Shale's list of windows, each with the file of its picture as `shot`.
pub fn run(args: &[&str]) -> Res {
    let [dir, scale @ ..] = args else { return Err("usage: run windows FOLDER [SCALE]".into()) };
    let (dir, scale) = (Path::new(dir), scale.first().unwrap_or(&"0.35"));
    rustix::process::umask(Mode::from_raw_mode(0o077));
    std::fs::create_dir_all(dir)?;
    let text = sys::output(sys::shalec()?.args(["query", "--windows"]), Duration::from_secs(3))?;
    let mut list: Vec<Value> = serde_json::from_str(&text).unwrap_or_default();
    let mut handles = wayland::windows()?;
    let mut jobs = Vec::new();
    for window in &mut list {
        window["shot"] = "".into();
        let (app, title) =
            (window["app_id"].as_str().unwrap_or_default(), window["title"].as_str().unwrap_or_default());
        // Shale and the window list have no number in common.
        let exact = handles.iter().position(|h| h.app_id == app && h.title == title);
        let Some(at) = exact.or_else(|| handles.iter().position(|h| h.app_id == app)) else { continue };
        let handle = handles.remove(at);
        let file = dir.join(format!("{}.png", handle.identifier));
        let grim = Command::new("grim")
            .args(["-T", &handle.identifier, "-s", scale, "-l", "1"])
            .arg(&file)
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn();
        if let Ok(grim) = grim {
            jobs.push((window, file, grim));
        }
    }
    for (window, file, mut grim) in jobs {
        if !sys::ends(sys::pid(grim.id())?, Duration::from_secs(3))? {
            grim.kill()?;
        }
        if grim.wait()?.success() {
            window["shot"] = file.to_string_lossy().into();
        }
    }
    println!("{}", Value::from(list));
    Ok(())
}
