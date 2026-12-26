//! What Shale binds and scripts call.
use crate::shale::Shale;
use crate::sys::{self, Res};
use crate::{lock, setup, watch};
use rustix::fs::{FlockOperation, flock};
use rustix::process::{Pid, Signal};
use serde_json::Value;
use std::fs::File;
use std::path::{Component, Path, PathBuf};
use std::process::{Command, ExitCode, Stdio};
use std::time::Duration;

const USAGE: &str = "\
latticectl start | restart | stop | lock | suspend | sleep-lock
latticectl doctor | setup [--yes]
latticectl open PANEL | launcher [QUERY] | close | wallpaper FILE [SHADER]
latticectl screenshot [region | window | screen | record | full | pick] | record | shot-keys
latticectl labels [ACTION]      a key on every window; ACTION is a command of Shale, {} is the window
latticectl authix [toggle | open | close | lock | status | accounts | copy NAME | add SOURCE | search QUERY]
latticectl FUNCTION [ARGS]     any other function of the running shell
latticectl run HELPER [ARGS]   a helper of the shell";

fn instances() -> String {
    sys::output(sys::qs_client().args(["list", "--all"]), Duration::from_secs(5)).unwrap_or_default()
}

/// The Lattice shells on this display, from any folder: after an update the running shell is in
/// another Nix store path than this program. With no display (ssh), the shells on all displays.
fn shells() -> Vec<Pid> {
    let display = sys::env("WAYLAND_DISPLAY").map(|d| format!("wayland/{d}"));
    let (mut pid, mut ours, mut out) = (None, false, Vec::new());
    for line in instances().lines() {
        let Some((name, value)) = line.trim().split_once(": ") else { continue };
        match name {
            "Process ID" => pid = value.trim().parse().ok().and_then(Pid::from_raw),
            "Config path" => ours = value.trim().ends_with("/lattice/shell.qml"),
            "Display connection" if ours && display.as_ref().is_none_or(|d| d == value.trim()) => {
                out.extend(pid);
            }
            _ => {}
        }
    }
    out
}

/// By process number: `qs kill` lets the crash supervisor of 0.3.2 start the shell again.
fn stop() -> Res {
    watch::forget();
    let shells = shells();
    for pid in &shells {
        sys::signal(*pid, Signal::TERM);
    }
    for pid in shells {
        if !sys::ends(pid, Duration::from_secs(3))? {
            sys::signal(pid, Signal::KILL);
        }
    }
    Ok(())
}

fn sleep_lock() -> Res {
    let mut own = sys::myself()?;
    own.args(["run", "sleep-lock"]);
    sys::detach(&own)
}

/// A shell that still starts is not in the list, and `-n` does not see it either: one start at a time, and the next
/// one finds the shell of this one. The programs that we start do not get the file, so the lock ends with it.
fn one_start() -> Res<File> {
    let lock = File::create(sys::runtime_dir().join("lattice-start.lock"))?;
    flock(&lock, FlockOperation::LockExclusive)?;
    Ok(lock)
}

/// Also true for a shell that crashed and comes back in its own process: it is in the list again soon.
fn runs() -> bool {
    for _ in 0..100 {
        if !shells().is_empty() {
            return true;
        }
        if !watch::shell().is_some_and(sys::alive) {
            return false;
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    false
}

/// The programs of the shell get its environment. Over ssh that has the session type tty and no DISPLAY, and then
/// Electron and X11 programs end at once: these are the values of the desktop session.
fn session_env(qs: &mut Command) {
    qs.env("XDG_SESSION_TYPE", "wayland");
    let mut systemctl = Command::new("systemctl");
    systemctl.args(["--user", "show-environment"]);
    let text = sys::output(&mut systemctl, Duration::from_secs(5)).unwrap_or_default();
    let value = |name: &str| text.lines().find_map(|line| line.strip_prefix(name)?.strip_prefix('='));
    if value("WAYLAND_DISPLAY") != sys::env("WAYLAND_DISPLAY").as_deref() {
        return; // a nested session
    }
    for name in ["DISPLAY", "XDG_CURRENT_DESKTOP"] {
        if let Some(value) = value(name) {
            qs.env(name, value);
        }
    }
}

fn launch() -> Res<Pid> {
    let mut qs = sys::qs();
    session_env(&mut qs);
    // It ends when the shell has loaded, and says that all is well also when it has not.
    let mut qs = qs.args(["-n", "-d", "-p"]).arg(sys::root()?).spawn()?;
    if sys::ends(sys::pid(qs.id())?, Duration::from_secs(10))? {
        qs.wait()?;
    }
    shells().first().copied().ok_or_else(|| "lattice did not start".into())
}

/// Starts the shell when none runs, or in place of the one that runs, and something that watches it.
fn start(replace: bool) -> Res {
    let _lock = one_start()?;
    let running = runs();
    if replace {
        stop()?;
    } else if running {
        return Ok(());
    }
    let shell = launch();
    watch::want(shell.as_ref().ok().copied())?;
    let mut own = sys::myself()?;
    own.args(["run", "watch"]);
    sys::detach(&own)?;
    shell.map(|_| ())
}

/// For the watcher, after the shell ended by itself. When somebody was faster it is their shell from now on.
pub fn start_again(wanted: impl Fn() -> bool) -> Res {
    let _lock = one_start()?;
    if !wanted() {
        return Ok(());
    }
    if runs() {
        return watch::want(shells().first().copied());
    }
    let shell = launch();
    // `stop` does not wait for the lock: what it could not find yet ends here.
    if !wanted() {
        return stop();
    }
    watch::want(shell.ok())
}

fn ask(pid: Pid, call: &[&str]) -> Res<String> {
    let mut qs = sys::qs_client();
    qs.args(["ipc", "--pid", &pid.as_raw_nonzero().to_string(), "call"]).args(call);
    sys::output(&mut qs, Duration::from_secs(10))
}

/// Calls a function of the running shell, and starts the shell first when none runs.
fn ipc(call: &[&str]) -> Res<ExitCode> {
    if shells().is_empty() {
        start(false)?;
    }
    for _ in 0..30 {
        if let Some(text) = shells().first().and_then(|pid| ask(*pid, call).ok()) {
            print!("{text}");
            return Ok(ExitCode::SUCCESS);
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    Err("lattice did not answer".into())
}

/// Shows a finished capture as a card. False when the shell is not there or has the card off.
pub fn shot(file: &str, kind: &str) -> bool {
    let answer = |pid: &Pid| ask(*pid, &["lattice", "shot", file, kind]).ok();
    shells().first().and_then(answer).is_some_and(|text| text.trim() == "card")
}

/// The boxes of the windows in view on all monitors, the topmost last.
fn boxes(state: &Value) -> Vec<&Value> {
    let front_first = state["stack"]["windows"].as_array().into_iter().flatten();
    front_first.rev().map(|id| &state["windows"][id.to_string()]["box"]).filter(|b| b.is_object()).collect()
}

/// What the capture tool needs of Shale: the connector of the focused screen, those of the screens that are
/// switched off (they give no picture), and the windows as JSON.
fn view() -> Res<[(&'static str, String); 3]> {
    let shale = Shale::connect(Duration::from_secs(1))?;
    let dark = shale.monitors().filter(|s| s["awake"] == false).filter_map(|s| s["connector"].as_str());
    let focused = &shale.state["focus"]["monitor"];
    let screen = shale.monitors().find(|s| s["id"] == *focused).and_then(|s| s["connector"].as_str());
    Ok([
        ("LATTICE_SCREEN", screen.unwrap_or_default().to_owned()),
        ("LATTICE_DARK", dark.collect::<Vec<_>>().join(",")),
        ("LATTICE_WINDOWS", serde_json::to_string(&boxes(&shale.state))?),
    ])
}

/// region, window, screen and record are the capture tool (capture.qml), which ends after one capture.
/// full and pick are in the shell.
fn screenshot(mode: &str) -> Res<ExitCode> {
    let (mode, kind) = if mode == "record" { ("region", "record") } else { (mode, "shot") };
    if !["region", "window", "screen"].contains(&mode) {
        return ipc(&["lattice", "screenshot", mode]);
    }
    let tool = sys::root()?.join("capture.qml");
    let mine = format!("Config path: {}", tool.display());
    if instances().lines().any(|line| line.trim() == mine) {
        return Ok(ExitCode::SUCCESS);
    }
    let mut qs = sys::qs();
    qs.args(["-n", "-p"]).arg(tool);
    qs.env("LATTICE_MODE", mode).env("LATTICE_KIND", kind);
    // It can do without: then a click does not pick a window.
    qs.envs(view().into_iter().flatten());
    sys::detach(&qs)?;
    Ok(ExitCode::SUCCESS)
}

fn suspend() -> Res<ExitCode> {
    let mut ask = sys::qs_client();
    ask.args(["ipc", "-p"]).arg(sys::root()?.join("lock.qml")).args(["call", "lock", "suspend"]);
    if ask.stdout(Stdio::null()).stderr(Stdio::null()).status().is_ok_and(|s| s.success()) {
        return Ok(ExitCode::SUCCESS);
    }
    let mut own = sys::myself()?;
    Err(sys::exec(own.arg("lock").env("QS_SUSPEND_AFTER_LOCK", "1")))
}

pub fn run(action: &str, args: &[&str]) -> Res<ExitCode> {
    let first = args.first().copied();
    let done = |result: Res| result.map(|()| ExitCode::SUCCESS);
    match action {
        "start" | "restart" => {
            if let Err(error) = sleep_lock() {
                eprintln!("sleep-lock: {error}");
            }
            done(start(true))
        }
        "stop" => done(stop()),
        "lock" => lock::run(first == Some("--preview")),
        "suspend" => suspend(),
        "sleep-lock" => done(sleep_lock()),
        "doctor" => setup::doctor(),
        "setup" => setup::setup(args),
        // The action is a command of Shale, {} is the window: labels node {} -c.
        "labels" => ipc(&["lattice", "labels", &args.join(" ")]),
        "launcher" => ipc(&["lattice", "launcher", first.unwrap_or_default()]),
        // The second is the transition, for this change only.
        "wallpaper" => {
            let file =
                plain(&std::path::absolute(first.ok_or("usage: latticectl wallpaper FILE [SHADER]")?)?);
            std::fs::metadata(&file)?;
            ipc(&["lattice", "wallpaper", &file.to_string_lossy(), args.get(1).unwrap_or(&"")])
        }
        "screenshot" => screenshot(first.unwrap_or("region")),
        // X Y W H, then the sound (none, system, mic, both) and the format (mp4, gif).
        "record-rect" => {
            let [x, y, w, h, rest @ ..] = args else {
                return Err("usage: latticectl record-rect X Y W H [SOUND] [FORMAT]".into());
            };
            let (sound, format) = (rest.first().unwrap_or(&"none"), rest.get(1).unwrap_or(&"mp4"));
            ipc(&["lattice", "recordRect", x, y, w, h, sound, format])
        }
        // The keyboard to the card of the last capture, without the mouse.
        "shot-keys" => ipc(&["lattice", "shotKeys"]),
        "authix" | "totp" => match args {
            [name @ ("copy" | "add" | "search"), rest @ ..] => ipc(&["authix", name, &rest.join(" ")]),
            [] => ipc(&["authix", "toggle"]),
            [name, ..] => ipc(&["authix", name]),
        },
        "help" | "--help" | "-h" => {
            println!("{USAGE}");
            Ok(ExitCode::SUCCESS)
        }
        _ => ipc(&[&["lattice", action], args].concat()),
    }
}

/// A full path without its `..`, as Python's `abspath` makes it. Links stay: the maps of a wallpaper are kept by the path the picker
/// gives, and on NixOS the file behind the link moves with each rebuild.
fn plain(path: &Path) -> PathBuf {
    let mut out = PathBuf::new();
    for part in path.components() {
        if part == Component::ParentDir {
            out.pop();
        } else {
            out.push(part);
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn the_order_of_the_windows_goes_over_all_monitors() {
        let state = json!({
            "monitors": { "1": { "stack": [5, 7] }, "2": { "stack": [6] } },
            "windows": { "5": { "box": { "x": 5 } }, "6": { "box": { "x": 6 } }, "7": { "box": { "x": 7 } } },
            "stack": { "windows": [5, 6, 7] },
        });
        assert_eq!(boxes(&state), [&json!({ "x": 7 }), &json!({ "x": 6 }), &json!({ "x": 5 })]);
    }

    #[test]
    fn a_wallpaper_keeps_the_path_of_its_link() {
        let dir = std::env::temp_dir().join(format!("lattice-link-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        std::fs::write(dir.join("real.jpg"), "").unwrap();
        std::os::unix::fs::symlink("real.jpg", dir.join("link.jpg")).unwrap();
        let found = plain(&dir.join("x/.././link.jpg"));
        std::fs::remove_dir_all(&dir).unwrap();
        assert_eq!(found, dir.join("link.jpg"));
    }
}
