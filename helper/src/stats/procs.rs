//! The top processes, and the name of one.
use crate::sys;
use serde_json::{Value, json};
use std::collections::HashMap;

/// Process: (processor ticks, memory in bytes).
pub type Times = HashMap<u32, (u64, u64)>;

pub fn pids() -> impl Iterator<Item = u32> {
    std::fs::read_dir("/proc")
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|e| e.file_name().to_str()?.parse().ok())
}

pub fn times() -> Times {
    let page = rustix::param::page_size() as u64;
    let one = |pid: u32| {
        let stat = sys::read(format!("/proc/{pid}/stat"));
        // The name can hold anything, so count from the bracket after it: utime and stime.
        let fields: Vec<&str> = stat.get(stat.rfind(')')? + 2..)?.split(' ').collect();
        let ticks = fields.get(11)?.parse::<u64>().ok()? + fields.get(12)?.parse::<u64>().ok()?;
        let pages: u64 = sys::read(format!("/proc/{pid}/statm")).split(' ').nth(1)?.parse().ok()?;
        Some((pid, (ticks, pages * page)))
    };
    pids().filter_map(one).collect()
}

/// By processor (100 is one core, like `top`) and by memory.
pub fn top(before: &Times, now: &Times, dt: f64) -> Value {
    let ticks = rustix::param::clock_ticks_per_second() as f64;
    let mut rows: Vec<(u32, f64, u64)> = now
        .iter()
        .map(|(pid, (spent, memory))| {
            let old = before.get(pid).map_or(*spent, |b| b.0);
            let cpu = if dt > 0.0 { 100.0 * spent.saturating_sub(old) as f64 / ticks / dt } else { 0.0 };
            (*pid, cpu, *memory)
        })
        .collect();
    let round = |v: f64| (v * 10.0).round() / 10.0;
    let first = |rows: &[(u32, f64, u64)]| -> Vec<Value> {
        let row = |r: &(u32, f64, u64)| json!({ "pid": r.0, "name": name(r.0), "cpu": round(r.1), "mem": round(r.2 as f64 / 1_048_576.0) });
        rows.iter().take(12).map(row).collect()
    };
    rows.sort_by(|a, b| b.1.total_cmp(&a.1).then(b.2.cmp(&a.2)));
    let by_cpu = first(&rows);
    rows.sort_by_key(|r| std::cmp::Reverse(r.2));
    json!({ "count": rows.len(), "byCpu": by_cpu, "byMem": first(&rows) })
}

pub fn name(pid: u32) -> String {
    let name = sys::read(format!("/proc/{pid}/comm"));
    if name.is_empty() {
        return "?".into();
    }
    if !name.starts_with("ld-linux") {
        return name;
    }
    // Started through the dynamic loader: name it after the program.
    let line = sys::read(format!("/proc/{pid}/cmdline"));
    let mut args = line.split('\0').skip(1);
    while let Some(arg) = args.next() {
        if ["--library-path", "--preload", "--audit", "--argv0"].contains(&arg) {
            args.next();
        } else if !arg.is_empty() && !arg.starts_with('-') {
            return arg.rsplit('/').next().unwrap_or(arg).to_owned();
        }
    }
    name
}
