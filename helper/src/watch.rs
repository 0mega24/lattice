//! `latticectl run watch`: starts the shell again when it ends by itself, in the session that it was started in.
//!
//! The file of [`wanted`] is there while the shell should run, with its process number in it. `stop` takes it
//! away. Each `start` that replaces a shell makes a new one, and its watcher takes over.
//!
//! A program of ours and not a unit or a hook of Shale: it must work without systemd, share the lock of `start`, and
//! know a stop from a death.
use crate::ctl;
use crate::sys::{self, Res};
use rustix::event::{PollFd, PollFlags, Timespec, poll};
use rustix::fs::{FlockOperation, flock};
use rustix::process::{Pid, PidfdFlags, pidfd_open};
use std::fs::{self, File, OpenOptions};
use std::io::Write;
use std::os::unix::fs::MetadataExt;
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::time::{Duration, Instant};

const MOST: usize = 5;
const MINUTE: Duration = Duration::from_secs(60);
const NAME: &str = "lattice-shell-";

/// One for each display: a nested session has a shell of its own.
fn wanted() -> PathBuf {
    let display = sys::env("WAYLAND_DISPLAY").unwrap_or_default();
    sys::runtime_dir().join(format!("{NAME}{}", display.replace('/', "_")))
}

/// The shell of this display, listed or not. Quickshell starts itself again after a crash, in the same process.
pub fn shell() -> Option<Pid> {
    sys::read(wanted()).parse().ok().and_then(Pid::from_raw)
}

pub fn want(shell: Option<Pid>) -> Res {
    Ok(fs::write(wanted(), shell.map(|pid| pid.as_raw_nonzero().to_string()).unwrap_or_default())?)
}

/// With no display (ssh) the shells of all displays, as `stop`.
pub fn forget() {
    if sys::env("WAYLAND_DISPLAY").is_some() {
        let _ = fs::remove_file(wanted());
        return;
    }
    for name in sys::names(sys::runtime_dir()).iter().filter(|name| name.starts_with(NAME)) {
        let _ = fs::remove_file(sys::runtime_dir().join(name));
    }
}

/// One line for the user, in the folder of the state of the shell.
fn say(what: &str) -> Res {
    let dir = sys::state_home().join("lattice");
    fs::create_dir_all(&dir)?;
    let mut log = OpenOptions::new().create(true).append(true).open(dir.join("watch.log"))?;
    Ok(writeln!(log, "{} {what}", sys::date("%F %T")?)?)
}

/// Shale never writes to a client that asks nothing: there is something to read when the session is gone.
fn over(session: &UnixStream) -> Res<bool> {
    Ok(poll(&mut [PollFd::new(session, PollFlags::IN)], Some(&Timespec::default()))? > 0)
}

fn wait(shell: Pid, session: &UnixStream) -> Res {
    match pidfd_open(shell, PidfdFlags::empty()) {
        Err(rustix::io::Errno::SRCH) => {}
        fd => {
            poll(&mut [PollFd::new(&fd?, PollFlags::IN), PollFd::new(session, PollFlags::IN)], None)?;
        }
    }
    Ok(())
}

pub fn run() -> Res {
    let display = sys::env("WAYLAND_DISPLAY").ok_or("there is no Wayland session")?;
    let session = UnixStream::connect(sys::runtime_dir().join(display))?;
    let file = File::open(wanted())?;
    if flock(&file, FlockOperation::NonBlockingLockExclusive).is_err() {
        return Ok(()); // it has a watcher
    }
    let ours = file.metadata()?.ino();
    let still_wanted =
        || !over(&session).unwrap_or(true) && fs::metadata(wanted()).is_ok_and(|m| m.ino() == ours);
    let mut deaths: Vec<Instant> = Vec::new();
    loop {
        let shell = shell();
        if let Some(pid) = shell {
            wait(pid, &session)?;
        }
        if !still_wanted() {
            return Ok(());
        }
        deaths.retain(|death| death.elapsed() < MINUTE);
        deaths.push(Instant::now());
        let name = shell.map_or("the shell".into(), |pid| format!("the shell ({})", pid.as_raw_nonzero()));
        if deaths.len() == MOST {
            return say(&format!(
                "{name} ended {MOST} times in a minute: it stays off until latticectl start"
            ));
        }
        say(&format!("{name} ended by itself: it starts again"))?;
        ctl::start_again(still_wanted)?;
    }
}
