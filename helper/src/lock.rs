//! Starts the lock (lock.qml, a Quickshell of its own) with what it needs to know.
use crate::sys::{self, Res};
use serde_json::Value;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};
use std::time::Duration;

/// `lock-capture OUTPUT FILE`: a raw picture in full size, which the lock blurs on the GPU. No `-s`
/// and no PNG: scaling in grim alone costs half a second of processor time on a 4K screen.
pub fn capture(args: &[&str]) -> Res {
    let [output, file] = args else { return Err("usage: run lock-capture OUTPUT FILE".into()) };
    let mut grim = Command::new("grim");
    let done = sys::output(grim.args(["-o", output, "-t", "ppm", file]), Duration::from_millis(900));
    if done.is_err() {
        let _ = fs::remove_file(file);
    }
    done.map(|_| ())
}

/// Connector of the primary screen (empty shows the prompt on every screen), and how far its picture
/// is set in from the left, top, right and bottom edge (underscan).
fn primary() -> Res<(String, String)> {
    let text = sys::output(sys::shalec()?.args(["query", "-M", "--json"]), Duration::from_secs(1))?;
    let screens: Value = serde_json::from_str(&text)?;
    let first = screens.as_array().and_then(|all| all.iter().find(|s| s["primary"] == true));
    let Some(screen) = first else { return Ok(Default::default()) };
    let connector = screen["connector"].as_str().unwrap_or_default().to_owned();
    let get = |area: &str| ["x", "y", "width", "height"].map(|k| screen[area][k].as_i64());
    let [Some(x), Some(y), Some(w), Some(h)] = get("rectangle") else {
        return Ok((connector, String::new()));
    };
    let [Some(cx), Some(cy), Some(cw), Some(ch)] = get("content_rectangle") else {
        return Ok((connector, String::new()));
    };
    let (left, top) = (cx - x, cy - y);
    Ok((connector, format!("{left},{top},{},{}", w - left - cw, h - top - ch)))
}

/// The PAM service that checks the password, and its folder. The first of:
/// 1. a `lattice` service of the system: `NixOS` writes it for `security.pam.services.lattice = {};`;
/// 2. lock/pam/quickshell, which includes system-auth (Arch and the others that have it);
/// 3. the system's `login` service (`NixOS` without the line above: it has no system-auth).
pub fn pam_service(root: &Path, system: &Path) -> (&'static str, PathBuf) {
    if system.join("lattice").is_file() {
        ("lattice", system.into())
    } else if system.join("system-auth").is_file() {
        ("quickshell", root.join("lock/pam"))
    } else {
        ("login", system.into())
    }
}

/// `pam [FOLDER]` prints the service and its folder.
pub fn print_pam(args: &[&str]) -> Res {
    let (service, folder) = pam_service(&sys::root()?, Path::new(args.first().unwrap_or(&"/etc/pam.d")));
    println!("{service} {}", folder.display());
    Ok(())
}

pub fn run(preview: bool) -> Res<ExitCode> {
    let root = sys::root()?;
    let (service, folder) = pam_service(&root, Path::new("/etc/pam.d"));
    // Nothing here may stop the lock: it can do without.
    let (screen, insets) = primary().unwrap_or_default();
    let snapshots = sys::runtime_dir().join(format!("quickshell-lock-{}", std::process::id()));
    sys::private_dir(&snapshots)?;
    let status = sys::qs()
        .args(["-n", "-p"])
        .arg(root.join(if preview { "preview.qml" } else { "lock.qml" }))
        .env("QS_LOCK_CAPTURE_DIR", &snapshots)
        .env("QS_LOCK_CAPTURE_HELPER", root.join("bin/latticectl"))
        .env("QS_LOCK_PRIMARY", screen)
        .env("QS_LOCK_INSETS", insets)
        .env("QS_LOCK_PAM_SERVICE", service)
        .env("QS_LOCK_PAM_DIR", folder)
        .status();
    let _ = fs::remove_dir_all(snapshots);
    Ok(ExitCode::from(status?.code().map_or(1, |code| code as u8)))
}
