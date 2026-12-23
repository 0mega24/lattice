//! A picture of windows, the ones on hidden workspaces too, for the overview.
use crate::sys::{self, Res};
use rustix::fs::Mode;
use std::path::Path;
use std::process::{Command, Stdio};
use std::time::Duration;

/// `windows FOLDER IDENTIFIER...` writes `IDENTIFIER.png` for each window, and prints the identifiers that
/// have a picture.
pub fn run(args: &[&str]) -> Res {
    let [dir, windows @ ..] = args else { return Err("usage: run windows FOLDER IDENTIFIER...".into()) };
    let dir = Path::new(dir);
    rustix::process::umask(Mode::from_raw_mode(0o077));
    std::fs::create_dir_all(dir)?;
    let mut jobs = Vec::new();
    for window in windows {
        let grim = Command::new("grim")
            .args(["-T", window, "-s", "0.35", "-l", "1"])
            .arg(dir.join(format!("{window}.png")))
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn();
        if let Ok(grim) = grim {
            jobs.push((window, grim));
        }
    }
    for (window, mut grim) in jobs {
        if !sys::ends(sys::pid(grim.id())?, Duration::from_secs(3))? {
            grim.kill()?;
        }
        if grim.wait()?.success() {
            println!("{window}");
        }
    }
    Ok(())
}
