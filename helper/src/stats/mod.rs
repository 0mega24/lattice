//! Readings of the system as lines of JSON: one every 10 s, or every 2 s when asked.
//!
//! The shell writes what it wants on stdin, one line of words: `fast` (every 2 s), `drives` (traffic
//! and temperature per drive), `clients` (graphics use by process), `procs` (top processes), `shale`
//! (the compositor's own numbers). A line with `hw` names the parts and how full each volume is; it
//! comes at the start, when a mount changes (the kernel wakes us) and once a minute.
mod disks;
mod gpus;
mod nvml;
mod procs;

use crate::sys::{self, Res};
use rustix::event::{PollFd, PollFlags, Timespec, poll};
use serde_json::{Value, json};
use std::collections::HashSet;
use std::fs::File;
use std::io::{Read, Seek, Write};
use std::path::PathBuf;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

fn cpu_times() -> Vec<u64> {
    let text = sys::read("/proc/stat");
    let line = text.lines().next().unwrap_or_default();
    line.split_whitespace().skip(1).take(8).filter_map(|n| n.parse().ok()).collect()
}

/// "13th Gen Intel(R) Core(TM) i7-1355U" is "Core i7-1355U".
fn cpu_name(model: &str) -> String {
    let model = model.split('@').next().unwrap_or_default();
    let model = ["(R)", "(TM)", "(tm)"].iter().fold(model.to_owned(), |m, mark| m.replace(mark, ""));
    let digits = |w: &str| !w.is_empty() && w.bytes().all(|b| b.is_ascii_digit());
    let kept = model.split_whitespace().filter(|w| {
        !(["Intel", "AMD", "CPU", "Processor", "Gen"].contains(w)
            || w.strip_suffix("th").is_some_and(digits)
            || w.strip_suffix("-Core").is_some_and(digits))
    });
    let name = kept.collect::<Vec<_>>().join(" ");
    if name.is_empty() { "Processor".into() } else { name }
}

fn cpu_model() -> String {
    let info = sys::read("/proc/cpuinfo");
    let line = info.lines().find(|l| l.starts_with("model name")).unwrap_or_default();
    line.split_once(':').map(|(_, name)| name.to_owned()).unwrap_or_default()
}

fn cpu_sensor() -> Option<PathBuf> {
    let base = PathBuf::from("/sys/class/hwmon");
    sys::names(&base).into_iter().map(|n| base.join(n)).find_map(|dir| {
        let kind = sys::read(dir.join("name"));
        ["coretemp", "k10temp", "zenpower", "cpu_thermal"]
            .contains(&kind.as_str())
            .then(|| dir.join("temp1_input"))
    })
}

/// (total, available) in kB.
fn memory() -> (f64, f64) {
    let text = sys::read("/proc/meminfo");
    let get = |name: &str| {
        let line = text.lines().find_map(|l| l.strip_prefix(name)).unwrap_or_default();
        line.split_whitespace().next().and_then(|n| n.parse().ok()).unwrap_or(0.0)
    };
    (get("MemTotal:"), get("MemAvailable:"))
}

fn shale() -> Value {
    let ask = |what: &str| -> Option<Value> {
        let mut command = sys::shalec().ok()?;
        let text = sys::output(command.args(["query", what]), Duration::from_secs(1)).ok()?;
        serde_json::from_str(&text).ok()
    };
    let Some(perf) = ask("--perf") else { return Value::Null };
    let effects = ask("--effects").unwrap_or_default();
    let windows = ask("--windows").unwrap_or_default();
    let windows = windows.as_array().map(Vec::as_slice).unwrap_or_default();
    let num = |v: &Value| v.as_f64().unwrap_or(0.0);
    let or = |v: &Value, other: Value| if v.is_null() { other } else { v.clone() };
    json!({
        "fps": num(&perf["fps"]), "frames": num(&perf["frames"]), "uptime": num(&perf["uptime_s"]),
        "commitAvg": num(&perf["commit_us"]["avg"]) / 1000.0,
        "commitMax": num(&perf["commit_us"]["max"]) / 1000.0,
        "blurNodes": num(&perf["blur_nodes_active"]),
        "renderer": or(&effects["renderer"], "?".into()), "scenefx": or(&effects["scenefx_version"], "".into()),
        "blur": or(&effects["blur"]["enabled"], false.into()), "blurStrength": num(&effects["blur"]["strength"]),
        "corner": num(&effects["corner"]["configured_radius"]),
        "animations": or(&effects["animation"]["enabled"], false.into()),
        "windows": windows.len(),
        "visible": windows.iter().filter(|w| w["visible"] == true).count(),
        "floating": windows.iter().filter(|w| w["state"] == "floating").count(),
    })
}

/// The next reading. Readings land on even seconds, in step with the shell's clock.
fn next_even(step: f64) -> Instant {
    let now = SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs_f64();
    let wait = step - now % step;
    Instant::now() + Duration::from_secs_f64(if wait > 1.0 { wait } else { wait + step })
}

pub fn run() -> Res {
    let mut want: HashSet<String> = HashSet::new();
    let step = |want: &HashSet<String>| if want.contains("fast") { 2.0 } else { 10.0 };
    let (mut gpus, mut traffic) = (gpus::Gpus::new(), disks::Traffic::default());
    let (sensor, processor) = (cpu_sensor(), cpu_name(&cpu_model()));
    let (mut cpu, mut last) = (cpu_times(), Instant::now());
    let (mut procs, mut procs_time) = (procs::Times::new(), last);
    let mut drives: Vec<String> = Vec::new();
    let mut named: Option<Instant> = None;
    gpus.sample(false);
    let mut mounts = File::open("/proc/self/mountinfo")?;
    let mut stdin = std::io::stdin();
    let mut deadline = last + Duration::from_millis(500);
    loop {
        let wait = deadline.saturating_duration_since(Instant::now());
        if !wait.is_zero() {
            let limit = Timespec::try_from(wait)?;
            let mut fds = [PollFd::new(&stdin, PollFlags::IN), PollFd::new(&mounts, PollFlags::PRI)];
            match poll(&mut fds, Some(&limit)) {
                Err(rustix::io::Errno::INTR) => continue,
                other => other?,
            };
            let [asked, mounted] = [fds[0].revents(), fds[1].revents()].map(|e| !e.is_empty());
            if mounted {
                // Reading it arms the next wake-up.
                mounts.rewind()?;
                mounts.read_to_string(&mut String::new())?;
                named = None;
                deadline = deadline.min(Instant::now() + Duration::from_millis(300)); // they come in groups
            }
            if asked {
                let mut line = [0; 4096];
                let n = stdin.read(&mut line)?;
                if n == 0 {
                    return Ok(()); // the shell went away
                }
                let line = String::from_utf8_lossy(&line[..n]);
                let words: HashSet<String> =
                    line.lines().last().unwrap_or_default().split_whitespace().map(Into::into).collect();
                let fresh = |word: &str| words.contains(word) && !want.contains(word);
                if fresh("procs") {
                    (procs, procs_time) = (procs::times(), Instant::now());
                }
                if fresh("drives") {
                    traffic.sample(&drives);
                }
                // Report soon, so a new reader fills quickly.
                let soon = !words.is_subset(&want);
                deadline = next_even(step(&words));
                if soon {
                    deadline = deadline.min(Instant::now() + Duration::from_millis(500));
                }
                want = words;
            }
            continue;
        }
        deadline = next_even(step(&want));
        let (now, times) = (Instant::now(), cpu_times());
        let spent = |a: &[u64]| (a.iter().sum::<u64>() as f64, a.iter().skip(3).take(2).sum::<u64>() as f64);
        let ((total, idle), (total0, idle0)) = (spent(&times), spent(&cpu));
        let (all, free) = memory();
        let uptime = sys::read("/proc/uptime");
        let mut out = json!({
            "dt": (now - last).as_secs_f64(),
            "cpu": if total > total0 { 100.0 * (1.0 - (idle - idle0) / (total - total0)) } else { 0.0 },
            "memUsed": (all - free) / 1_048_576.0, "memTotal": all / 1_048_576.0,
            "temp": sensor.as_ref().map_or(0.0, |s| sys::number(s) as f64 / 1000.0),
            "uptime": uptime.split(' ').next().and_then(|n| n.parse::<f64>().ok()).unwrap_or(0.0),
        });
        (cpu, last) = (times, now);
        if named.is_none_or(|t| now - t > Duration::from_secs(59)) {
            named = Some(now);
            let (volumes, shares) = disks::mounts();
            let found = disks::drives(volumes);
            drives = found.iter().filter(|d| d.bus != "zfs").map(|d| d.key.clone()).collect();
            out["hw"] = json!({ "cpu": processor, "gpus": gpus.parts(), "drives": found, "shares": shares });
        }
        out["gpus"] = gpus.sample(want.contains("clients"));
        if want.contains("drives") {
            out["drives"] = traffic.sample(&drives);
        }
        if want.contains("procs") {
            let current = procs::times();
            out["processes"] = procs::top(&procs, &current, (now - procs_time).as_secs_f64());
            (procs, procs_time) = (current, now);
        }
        if want.contains("shale") {
            out["shale"] = shale();
        }
        if writeln!(std::io::stdout(), "{out}").is_err() {
            return Ok(());
        }
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn processor_names() {
        for (model, name) in [
            ("13th Gen Intel(R) Core(TM) i7-1355U", "Core i7-1355U"),
            ("AMD Ryzen 9 7950X 16-Core Processor", "Ryzen 9 7950X"),
            ("Intel(R) Core(TM) i5-8250U CPU @ 1.60GHz", "Core i5-8250U"),
            ("", "Processor"),
        ] {
            assert_eq!(super::cpu_name(model), name);
        }
    }
}
