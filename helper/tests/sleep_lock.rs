//! Runs `latticectl run sleep-lock` with a bus, a logind, a session socket and a qs of its own.
#![expect(clippy::unwrap_used, clippy::expect_used, reason = "a test stops at the first surprise")]
use std::fs::{self, File};
use std::io::{PipeReader, Read, pipe};
use std::os::unix::fs::{PermissionsExt, symlink};
use std::os::unix::net::UnixListener;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::mpsc::{Receiver, Sender, channel};
use std::time::{Duration, Instant};
use zbus::blocking::{Connection, connection};
use zbus::zvariant::OwnedFd;

const SOON: Duration = Duration::from_secs(10);
const LOGIND: &str = "org.freedesktop.login1";

/// Hands the other end of each delay to the test: it reads as ended when the delay is given back.
struct Logind(Sender<PipeReader>);

#[zbus::interface(name = "org.freedesktop.login1.Manager")]
impl Logind {
    fn inhibit(&self, what: &str, who: &str, why: &str, mode: &str) -> OwnedFd {
        assert_eq!([what, who, why, mode], ["sleep", "Lattice", "Lock the session before suspend", "delay"]);
        let (ours, theirs) = pipe().unwrap();
        self.0.send(ours).unwrap();
        std::os::fd::OwnedFd::from(theirs).into()
    }
}

struct World {
    dir: PathBuf,
    address: String,
    bus: Child,
    logind: Connection,
    delays: Receiver<PipeReader>,
}

impl World {
    fn new(name: &str) -> Self {
        let dir = std::env::temp_dir().join(format!("sleep-lock-{name}-{}", std::process::id()));
        fs::create_dir_all(dir.join("shell/bin")).unwrap();
        File::create(dir.join("shell/shell.qml")).unwrap();
        fs::copy(env!("CARGO_BIN_EXE_latticectl"), dir.join("shell/bin/latticectl")).unwrap();
        // The lock is a sleep that leaves its process number.
        let at = dir.display();
        let qs = format!(
            "#!/bin/sh\ncase \"$*\" in\n*status) [ -s {at}/locked ] && echo locked ;;\n\"-n -p \"*) echo $$ > {at}/locked; exec sleep 60 ;;\nesac\n"
        );
        fs::write(dir.join("qs"), qs).unwrap();
        fs::set_permissions(dir.join("qs"), fs::Permissions::from_mode(0o755)).unwrap();
        let address = format!("unix:path={at}/bus");
        let config = format!(
            "<busconfig><type>session</type><listen>{address}</listen><policy context=\"default\">\
             <allow send_destination=\"*\"/><allow receive_sender=\"*\"/><allow own=\"*\"/></policy></busconfig>"
        );
        fs::write(dir.join("bus.conf"), config).unwrap();
        let bus = Command::new("dbus-daemon")
            .arg("--nofork")
            .arg(format!("--config-file={at}/bus.conf"))
            .spawn()
            .expect("dbus-daemon");
        soon("the bus", || dir.join("bus").exists().then_some(()));
        let (sender, delays) = channel();
        let logind = connection::Builder::address(address.as_str())
            .unwrap()
            .serve_at("/org/freedesktop/login1", Logind(sender))
            .unwrap()
            .name(LOGIND)
            .unwrap()
            .build()
            .unwrap();
        Self { dir, address, bus, logind, delays }
    }

    /// What Shale does at its start: the name is free again when the session before is gone.
    fn session(&self, name: &str) -> UnixListener {
        let _ = fs::remove_file(self.dir.join(name));
        UnixListener::bind(self.dir.join(name)).unwrap()
    }

    fn helper(&self, session: &str) -> Child {
        Command::new(self.dir.join("shell/bin/latticectl"))
            .args(["run", "sleep-lock"])
            .env("DBUS_SYSTEM_BUS_ADDRESS", &self.address)
            .env("XDG_RUNTIME_DIR", &self.dir)
            .env("WAYLAND_DISPLAY", session)
            .env("LATTICE_QS", self.dir.join("qs"))
            .spawn()
            .unwrap()
    }

    fn delay(&self) -> PipeReader {
        self.delays.recv_timeout(SOON).expect("the helper takes a delay")
    }

    fn sleep(&self) {
        let manager = "org.freedesktop.login1.Manager";
        let path = "/org/freedesktop/login1";
        self.logind.emit_signal(None::<&str>, path, manager, "PrepareForSleep", &true).unwrap();
    }
}

impl Drop for World {
    fn drop(&mut self) {
        let _ = self.bus.kill();
        let _ = self.bus.wait();
        let _ = fs::remove_dir_all(&self.dir);
    }
}

fn soon<T>(what: &str, mut check: impl FnMut() -> Option<T>) -> T {
    let began = Instant::now();
    loop {
        if let Some(found) = check() {
            return found;
        }
        assert!(began.elapsed() < SOON, "not in time: {what}");
        std::thread::sleep(Duration::from_millis(20));
    }
}

fn ends(what: &str, child: &mut Child) {
    let began = Instant::now();
    while child.try_wait().unwrap().is_none() {
        if began.elapsed() > SOON {
            child.kill().unwrap();
            child.wait().unwrap();
            panic!("still there: {what}");
        }
        std::thread::sleep(Duration::from_millis(20));
    }
}

/// Reads until the helper closes its end.
fn given_back(mut delay: PipeReader) {
    assert_eq!(delay.read(&mut [0]).unwrap(), 0);
}

#[test]
fn it_ends_with_its_session() {
    let world = World::new("ends");
    let session = world.session("wayland-0");
    let mut helper = world.helper("wayland-0");
    let delay = world.delay();
    drop(session);
    ends("the helper of a session that is gone", &mut helper);
    given_back(delay);
}

#[test]
fn each_session_has_one() {
    let world = World::new("one");
    let first = world.session("wayland-0");
    let mut one = world.helper("wayland-0");
    let _one = world.delay();
    ends("a second helper in one session", &mut world.helper("wayland-0"));
    assert!(one.try_wait().unwrap().is_none(), "the first stays");

    let other = world.session("wayland-1");
    let mut two = world.helper("wayland-1");
    let _two = world.delay();

    // The next session has the name of the first, whose helper is not gone yet.
    let next = world.session("wayland-0");
    let mut three = world.helper("wayland-0");
    let _three = world.delay();

    drop((first, other, next));
    for helper in [&mut one, &mut two, &mut three] {
        ends("a helper", helper);
    }
}

#[test]
fn the_lock_stays_when_it_ends() {
    let world = World::new("lock");
    let session = world.session("wayland-0");
    let mut helper = world.helper("wayland-0");
    let delay = world.delay();
    world.sleep();
    let locked = world.dir.join("locked");
    let lock = soon("the lock", || fs::read_to_string(&locked).ok().filter(|pid| pid.ends_with('\n')));
    given_back(delay);
    drop(session);
    ends("the helper", &mut helper);
    let there = Path::new("/proc").join(lock.trim()).exists();
    let _ = Command::new("kill").arg(lock.trim()).status();
    assert!(there, "the lock ended with the helper");
}

/// Helpers from before this rule never end: in Python, and in Rust with one file for all sessions.
#[test]
fn it_takes_over_from_older_ones() {
    let world = World::new("older");
    let _session = world.session("wayland-0");
    let script = world.dir.join("scripts/sleep-lock");
    fs::create_dir(world.dir.join("scripts")).unwrap();
    fs::write(&script, "read line\n").unwrap();
    symlink("/bin/sh", world.dir.join("python3")).unwrap();
    let mut python = Command::new(world.dir.join("python3"))
        .arg(&script)
        .env("XDG_RUNTIME_DIR", &world.dir)
        .stdin(Stdio::piped())
        .spawn()
        .unwrap();
    let held = File::create(world.dir.join("lattice-sleep-lock")).unwrap();
    held.lock().unwrap();
    let mut rust = Command::new("sleep").arg("60").stdin(held).spawn().unwrap();

    let mut helper = world.helper("wayland-0");
    let _delay = world.delay();
    ends("the helper in Python", &mut python);
    ends("the helper with the old file", &mut rust);
    helper.kill().unwrap();
    helper.wait().unwrap();
}
