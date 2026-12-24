//! Locks the session before every suspend (lid, `loginctl`, idle).
//!
//! It holds logind's delay for sleep. When the machine is about to sleep it starts the lock, waits
//! until the screen is locked, and gives the delay back. It ends with its session.
use crate::sys::{self, Res};
use rustix::fs::{FlockOperation, flock};
use rustix::process::{Pid, Signal};
use std::fs::{self, File};
use std::io;
use std::os::unix::fs::MetadataExt;
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::process::Stdio;
use std::time::{Duration, Instant};
use zbus::blocking::{Connection, Proxy};
use zbus::zvariant::OwnedFd;

/// Tells the lock that there is no time for its way in. Its answer is "locked" when nothing of the
/// desktop is left on the screens; without a lock there is none.
fn hurry() -> Option<String> {
    let mut ask = sys::qs_client();
    ask.args(["ipc", "-p"]).arg(sys::root().ok()?.join("lock.qml")).args(["call", "lock", "sleep"]);
    sys::output(&mut ask, Duration::from_secs(1)).ok()
}

fn lock(limit: Duration) {
    let began = Instant::now();
    let mut started = false;
    while began.elapsed() < limit {
        match hurry() {
            Some(answer) if answer.trim() == "locked" => return,
            // Also when the user had just unlocked: that lock ends while we ask.
            None if !started => {
                started = true;
                if let Err(error) = start("lock") {
                    eprintln!("sleep-lock: {error}");
                }
            }
            _ => {}
        }
        std::thread::sleep(Duration::from_millis(100));
    }
}

fn start(action: &str) -> Res {
    let mut own = sys::myself()?;
    own.arg(action)
        .env("QS_LOCK_INSTANT", "1")
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null());
    sys::detach(&own)
}

/// Helpers from before they ended with their session: in Python, or with one lock file for the user.
/// They would hold back the sleep of every later session. A lock that one of them started stays.
fn end_older_ones() {
    let runtime = sys::runtime_dir();
    let shared = runtime.join("lattice-sleep-lock");
    let ours = format!("XDG_RUNTIME_DIR={}", runtime.display());
    for name in sys::names("/proc") {
        let Some(pid) = name.parse().ok().and_then(Pid::from_raw) else { continue };
        let line = sys::read(format!("/proc/{name}/cmdline"));
        let python = line.contains("python")
            && line.trim_end_matches('\0').ends_with("/scripts/sleep-lock")
            && sys::read(format!("/proc/{name}/environ")).split('\0').any(|value| value == ours);
        let files = PathBuf::from(format!("/proc/{name}/fd"));
        let holds = |file: &String| fs::read_link(files.join(file)).is_ok_and(|to| to == shared);
        if python || sys::names(&files).iter().any(holds) {
            sys::signal(pid, Signal::TERM);
        }
    }
}

pub fn run() -> Res {
    let display = sys::env("WAYLAND_DISPLAY").ok_or("there is no Wayland session")?;
    let socket = sys::runtime_dir().join(display);
    let mut session =
        UnixStream::connect(&socket).map_err(|error| format!("{}: {error}", socket.display()))?;
    // One for each session: two would start two locks on suspend. The number of the socket, not its
    // name: the next session has the same name. The lock on the file ends with this process.
    let path = sys::runtime_dir().join(format!("lattice-sleep-lock-{}", fs::metadata(&socket)?.ino()));
    let file = File::create(&path)?;
    if flock(&file, FlockOperation::NonBlockingLockExclusive).is_err() {
        return Ok(());
    }
    std::thread::spawn(move || {
        // Shale never writes to a client that asks nothing: this returns when the session is gone.
        // The kernel gives the delay back, and a lock that is up runs on by itself.
        let _ = io::copy(&mut session, &mut io::sink());
        let _ = fs::remove_file(path);
        std::process::exit(0);
    });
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
    // 5 s, or what logind.conf says; it sleeps then, locked or not.
    let limit = Duration::from_micros(manager.get_property::<u64>("InhibitDelayMaxUSec")? / 10 * 9);
    let changes = manager.receive_signal("PrepareForSleep")?;
    let mut delay = Some(hold()?);
    end_older_ones();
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
        lock(limit);
        delay = None;
    }
    Err("logind went away".into())
}
