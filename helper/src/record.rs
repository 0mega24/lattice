//! Screen recording. It runs outside the shell, so a reload or restart of the shell never cuts one.
//!
//! The video is written as Matroska, which can be played even when the recorder is killed; at the end
//! it becomes an MP4 without a new encoding.
use crate::screenshot;
use crate::sys::{self, Res};
use rustix::process::{Pid, Signal};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

const USAGE: &str = "usage: run record start \"X,Y WxH\" [none|system|mic|both] [mp4|gif] | stop | status";

/// Lines: process number of the recorder, start time, file, area. `services/Recorder.qml` watches it.
fn state_file() -> PathBuf {
    sys::runtime_dir().join("shell-recording")
}

fn state() -> Vec<String> {
    sys::read(state_file()).lines().map(Into::into).collect()
}

fn recorder() -> Option<Pid> {
    let id = state().first()?.parse().ok().filter(|id| *id > 1)?;
    Pid::from_raw(id).filter(|pid| sys::alive(*pid))
}

pub fn run(args: &[&str]) -> Res {
    match args {
        ["start", area] => start(area, "none", "mp4"),
        ["start", area, sound] => start(area, sound, "mp4"),
        ["start", area, sound, format] => start(area, sound, format),
        ["take", area, sound, format, base] => take(area, sound, format, Path::new(base)),
        ["stop"] => stop(),
        ["status"] => {
            match (recorder(), state().get(1..3)) {
                (Some(_), Some([time, file])) => println!("recording {time} {file}"),
                _ => println!("idle"),
            }
            Ok(())
        }
        _ => Err(USAGE.into()),
    }
}

fn start(area: &str, sound: &str, format: &str) -> Res {
    if recorder().is_some() {
        return Err("already recording".into());
    }
    let videos = || sys::env("XDG_VIDEOS_DIR").map_or_else(|| sys::home().join("Videos"), Into::into);
    let folder = sys::env("RECORD_DIR").map_or_else(|| videos().join("Recordings"), PathBuf::from);
    fs::create_dir_all(&folder)?;
    let base = folder.join(format!("Recording_{}", sys::date("%Y-%m-%d_%H-%M-%S")?));
    let mut own = sys::myself()?;
    own.args(["run", "record", "take", area, sound, format]).arg(base);
    own.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).spawn()?;
    Ok(())
}

fn pactl(args: &[&str]) -> Option<String> {
    let text = sys::output(Command::new("pactl").args(args), Duration::from_secs(5)).ok()?;
    Some(text.trim().to_owned()).filter(|t| !t.is_empty())
}

/// What the recorder listens to, and the modules to take out after.
fn sound_source(sound: &str) -> (Option<String>, Vec<String>) {
    let speaker = || pactl(&["get-default-sink"]).map(|s| format!("{s}.monitor"));
    let mic = || pactl(&["get-default-source"]);
    match sound {
        "system" => (speaker(), Vec::new()),
        "mic" => (mic(), Vec::new()),
        "both" => {
            let sources = [speaker(), mic()]; // before there is a new sink
            // A sink of its own mixes the two: wf-recorder takes one source.
            let sink = [
                "module-null-sink",
                "sink_name=lattice_record",
                "sink_properties=device.description=Recording",
            ];
            let mut modules: Vec<String> =
                pactl(&[&["load-module"][..], &sink].concat()).into_iter().collect();
            for source in sources.into_iter().flatten() {
                let source = format!("source={source}");
                let tap =
                    ["load-module", "module-loopback", &source, "sink=lattice_record", "latency_msec=30"];
                modules.extend(pactl(&tap));
            }
            (Some("lattice_record.monitor".into()), modules)
        }
        _ => (None, Vec::new()),
    }
}

/// Records until the recorder ends, then finishes the file and shows it.
fn take(area: &str, sound: &str, format: &str, base: &Path) -> Res {
    rustix::process::setsid()?;
    let gif = format == "gif";
    let (source, modules) = sound_source(if gif { "none" } else { sound });
    let file = |kind: &str| PathBuf::from(format!("{}.{kind}", base.display()));
    let raw = file("mkv");
    // A program started by the shell can inherit blocked or ignored signals, and then never stops.
    let mut recorder = Command::new("env");
    recorder.args(["--default-signal=INT,TERM,HUP", "wf-recorder", "-y", "-g", area]);
    if let Some(source) = source {
        recorder.arg(format!("--audio={source}"));
    }
    recorder.arg("-f").arg(&raw).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null());
    let started = recorder.spawn().map_err(Into::into).and_then(|mut recorder| {
        let time = SystemTime::now().duration_since(UNIX_EPOCH)?.as_secs();
        let text = format!("{}\n{time}\n{}\n{area}\n", recorder.id(), raw.display());
        let written = sys::replace(&state_file(), &text, 0o600);
        recorder.wait()?;
        written
    });
    let _ = fs::remove_file(state_file());
    for module in modules.iter().rev() {
        pactl(&["unload-module", module]);
    }
    started?;
    let mut result = raw.clone();
    if fs::metadata(&raw).is_ok_and(|m| m.len() > 0) {
        let made = file(if gif { "gif" } else { "mp4" });
        let mut ffmpeg = Command::new("ffmpeg");
        ffmpeg.args(["-loglevel", "error", "-y", "-i"]).arg(&raw);
        if gif {
            let set = |name: &str, or: &str| sys::env(name).unwrap_or_else(|| or.into());
            let (rate, width) = (set("GIF_RATE", "12"), set("GIF_WIDTH", "900"));
            let filter = format!(
                "fps={rate},scale=min({width}\\,iw):-1:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse"
            );
            ffmpeg.args(["-filter_complex", &filter]);
        } else {
            ffmpeg.args(["-c", "copy", "-movflags", "+faststart"]);
        }
        ffmpeg.arg(&made).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null());
        if ffmpeg.status().is_ok_and(|s| s.success()) {
            fs::remove_file(&raw)?;
            result = made;
        }
    }
    screenshot::run(&["recorded", &result.to_string_lossy()])
}

fn stop() -> Res {
    let Some(pid) = recorder() else {
        // A recorder that was killed leaves its state: bring the controls back.
        let _ = fs::remove_file(state_file());
        return Ok(());
    };
    // One that was started with blocked signals takes only the last. The file is good even then.
    for signal in [Signal::INT, Signal::TERM, Signal::KILL] {
        sys::signal(pid, signal);
        if sys::ends(pid, Duration::from_secs(3))? {
            return Ok(());
        }
    }
    Err("Recorder did not exit; recording is still active".into())
}
