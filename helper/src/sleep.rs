//! Locks the session before every suspend (lid, `loginctl`, idle).
//!
//! It holds logind's delay for sleep. When the machine is about to sleep it starts the lock, waits
//! until the screen is locked, and gives the delay back.
use crate::sys::{self, Res};
use rustix::fs::{FlockOperation, flock};
use rustix::process::getuid;
use std::fs::File;
use std::process::Stdio;
use std::time::{Duration, Instant};
use zbus::blocking::{Connection, Proxy};
use zbus::zvariant::OwnedFd;

/// logind waits 5 s at most (`InhibitDelayMaxSec`).
const LIMIT: Duration = Duration::from_millis(4500);

fn locked() -> bool {
    let Ok(root) = sys::root() else { return false };
    let mut ask = sys::qs();
    ask.args(["ipc", "-p"]).arg(root.join("lock")).args(["call", "lock", "status"]);
    sys::output(&mut ask, Duration::from_secs(1)).is_ok_and(|text| text.trim() == "locked")
}

fn start(action: &str) -> Res {
    let mut own = sys::myself()?;
    own.arg(action).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null());
    sys::detach(&own)
}

/// A helper from before the update, in Python, that still runs in this session.
fn old_one() -> bool {
    let mine = |pid: &String| {
        use std::os::unix::fs::MetadataExt;
        std::fs::metadata(format!("/proc/{pid}")).is_ok_and(|m| m.uid() == getuid().as_raw())
    };
    sys::names("/proc").iter().filter(|n| n.parse::<u32>().is_ok()).filter(|n| mine(n)).any(|pid| {
        let line = sys::read(format!("/proc/{pid}/cmdline"));
        line.contains("python") && line.trim_end_matches('\0').ends_with("/scripts/sleep-lock")
    })
}

pub fn run() -> Res {
    // Two would start two locks on suspend. The lock on the file ends with this process.
    let file = File::create(sys::runtime_dir().join("lattice-sleep-lock"))?;
    if flock(&file, FlockOperation::NonBlockingLockExclusive).is_err() || old_one() {
        return Ok(());
    }
    let bus = Connection::system()?;
    let manager = Proxy::new(
        &bus,
        "org.freedesktop.login1",
        "/org/freedesktop/login1",
        "org.freedesktop.login1.Manager",
    )?;
    let hold = || -> Res<OwnedFd> {
        Ok(manager.call("Inhibit", &("sleep", "Lattice", "Lock the session before suspend", "delay"))?)
    };
    let changes = manager.receive_signal("PrepareForSleep")?;
    let mut delay = Some(hold()?);
    for change in changes {
        let sleeping: bool = change.body().deserialize()?;
        if !sleeping {
            if delay.is_none() {
                delay = Some(hold()?);
            }
            // Timers stood still during sleep: the shell sets its clock now.
            start("wake")?;
            continue;
        }
        if !locked() {
            if let Err(error) = start("lock") {
                eprintln!("sleep-lock: {error}");
            }
            let began = Instant::now();
            while began.elapsed() < LIMIT && !locked() {
                std::thread::sleep(Duration::from_millis(100));
            }
        }
        delay = None;
    }
    Err("logind went away".into())
}
