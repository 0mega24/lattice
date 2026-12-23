//! Every graphics card. The load needs no root: NVIDIA through its own library, amdgpu from sysfs,
//! i915 from DRM fdinfo, which shows only the user's own processes (the compositor and the desktop
//! apps are among them).
use super::nvml::Nvml;
use super::procs;
use crate::sys;
use serde_json::{Value, json};
use std::collections::{BTreeMap, HashMap, HashSet};
use std::fs;
use std::io::{BufRead, BufReader};
use std::time::{Duration, Instant};

/// A user of a card: (PCI address, client number). It can hold many files, all with the same numbers.
type Client = (String, String);
/// Engine: nanoseconds.
type Engines = HashMap<String, u64>;

const GIB: f64 = 1_073_741_824.0;

pub struct Gpus {
    nvml: Nvml,
    /// PCI address: folder in /sys/class/drm, empty when the driver makes none.
    cards: BTreeMap<String, String>,
    screens: HashSet<String>,
    names: HashMap<String, String>,
    files: HashMap<u32, HashMap<Client, String>>,
    /// When a process was first seen; none for those that were there at the start.
    born: HashMap<u32, Option<Instant>>,
    scanned: Option<Instant>,
    previous: HashMap<Client, Engines>,
    time: Instant,
}

impl Gpus {
    pub fn new() -> Self {
        let mut gpus = Self {
            nvml: Nvml::new(),
            cards: BTreeMap::new(),
            screens: HashSet::new(),
            names: HashMap::new(),
            files: HashMap::new(),
            born: HashMap::new(),
            scanned: None,
            previous: HashMap::new(),
            time: Instant::now(),
        };
        gpus.find();
        gpus
    }

    fn find(&mut self) {
        self.cards.clear();
        self.screens.clear();
        for name in sys::names("/sys/class/drm") {
            let mut parts = name.splitn(2, '-');
            let card = parts.next().unwrap_or_default();
            if !card.strip_prefix("card").is_some_and(|n| n.starts_with(|c: char| c.is_ascii_digit())) {
                continue;
            }
            let device = fs::canonicalize(format!("/sys/class/drm/{card}/device"));
            let Some(slot) = device.ok().and_then(|d| Some(d.file_name()?.to_str()?.to_owned())) else {
                continue;
            };
            if parts.next().is_none() {
                self.cards.insert(slot, format!("/sys/class/drm/{card}"));
            } else if sys::read(format!("/sys/class/drm/{name}/status")) == "connected" {
                self.screens.insert(slot);
            }
        }
        for slot in sys::names("/sys/bus/pci/drivers/nvidia") {
            if slot.contains(':') {
                self.cards.entry(slot).or_default();
            }
        }
        for slot in self.cards.keys() {
            self.nvml.find(slot);
        }
    }

    pub fn parts(&mut self) -> Vec<Value> {
        self.find();
        let mut out = Vec::new();
        for slot in self.cards.keys() {
            let name = self.names.entry(slot.clone()).or_insert_with(|| {
                if self.nvml.has(slot) {
                    self.nvml.name(slot).replace("NVIDIA ", "").replace("GeForce ", "")
                } else {
                    pci_name(slot)
                }
            });
            let role = match (self.cards.len(), self.screens.contains(slot)) {
                (1, _) => "graphics",
                (_, true) => "screens",
                (_, false) => "compute",
            };
            out.push(json!({ "key": slot, "name": name, "role": role }));
        }
        out
    }

    /// The open DRM files: new processes at once, all of them once a minute. A look at every open file
    /// of every process costs far more than reading the known ones.
    fn scan(&mut self) {
        let now = Instant::now();
        let pids: HashSet<u32> = procs::pids().collect();
        let first = self.scanned.is_none();
        let everything = self.scanned.is_none_or(|t| now - t > Duration::from_secs(60));
        if everything {
            self.scanned = Some(now);
        }
        for pid in &pids {
            self.born.entry(*pid).or_insert((!first).then_some(now));
        }
        self.born.retain(|pid, _| pids.contains(pid));
        self.files.retain(|pid, _| pids.contains(pid));
        for (pid, born) in &self.born {
            // A process opens the card some time after it starts.
            if !everything && born.is_none_or(|t| now - t > Duration::from_secs(15)) {
                continue;
            }
            let mut found = HashMap::new();
            for fd in sys::names(format!("/proc/{pid}/fd")) {
                let target = fs::read_link(format!("/proc/{pid}/fd/{fd}"));
                if target.is_ok_and(|t| t.starts_with("/dev/dri"))
                    && let Some((client, _)) = client(*pid, &fd)
                {
                    found.entry(client).or_insert(fd);
                }
            }
            if found.is_empty() {
                self.files.remove(pid);
            } else {
                self.files.insert(*pid, found);
            }
        }
    }

    fn clients(&mut self) -> HashMap<Client, (u32, Engines)> {
        self.scan();
        let mut out = HashMap::new();
        for (pid, clients) in &self.files {
            for (key, fd) in clients {
                match client(*pid, fd) {
                    Some((now, engines)) if now == *key => {
                        out.insert(now, (*pid, engines));
                    }
                    // Closed or used again: look at this process anew.
                    _ => {
                        self.born.insert(*pid, Some(Instant::now()));
                    }
                }
            }
        }
        out
    }

    pub fn sample(&mut self, by_process: bool) -> Value {
        let files = self.cards.keys().any(|slot| !self.nvml.has(slot));
        let now = Instant::now();
        let clients = if files { self.clients() } else { HashMap::new() };
        let dt = ((now - self.time).as_secs_f64() * 1e9).max(1.0);
        let mut engines: HashMap<&str, HashMap<&str, f64>> = HashMap::new();
        let mut users: HashMap<&str, HashMap<u32, f64>> = HashMap::new();
        for (key, (pid, engine)) in &clients {
            for (name, ns) in engine {
                let old = self.previous.get(key).and_then(|e| e.get(name)).unwrap_or(ns);
                let busy = 100.0 * ns.saturating_sub(*old) as f64 / dt;
                *engines.entry(&key.0).or_default().entry(name).or_default() += busy;
                *users.entry(&key.0).or_default().entry(*pid).or_default() += busy;
            }
        }
        let mut out = Vec::new();
        for (slot, card) in &self.cards {
            let device = format!("/sys/bus/pci/devices/{slot}");
            if sys::read(format!("{device}/power/runtime_status")) == "suspended" {
                out.push(
                    json!({ "key": slot, "asleep": true, "load": 0, "video": 0, "temp": 0, "memUsed": 0,
                                 "memTotal": 0, "freq": 0, "maxFreq": 0 }),
                );
                continue;
            }
            let mut one;
            let mut busy = users.remove(slot.as_str()).unwrap_or_default();
            if self.nvml.has(slot) {
                let r = self.nvml.sample(slot);
                one = json!({ "key": slot, "asleep": false, "load": r.load, "video": r.video, "temp": r.temp,
                              "memUsed": r.used as f64 / GIB, "memTotal": r.total as f64 / GIB,
                              "freq": r.freq, "maxFreq": r.max_freq });
                busy = if by_process { self.nvml.processes(slot) } else { HashMap::new() };
            } else {
                let engines = engines.remove(slot.as_str()).unwrap_or_default();
                let most = |kinds: &[&str], wanted: bool| {
                    let of = |n: &str| kinds.iter().any(|k| n.starts_with(k)) == wanted;
                    engines.iter().filter(|(n, _)| of(n)).map(|(_, v)| v.min(100.0)).fold(0.0, f64::max)
                };
                let percent = format!("{device}/gpu_busy_percent");
                let load = if fs::exists(&percent).unwrap_or(false) {
                    sys::number(percent) as f64
                } else {
                    most(&["video", "enc", "dec", "copy"], false)
                };
                let hwmon = format!("{device}/hwmon");
                let temp = sys::names(&hwmon)
                    .iter()
                    .map(|n| sys::number(format!("{hwmon}/{n}/temp1_input")))
                    .find(|t| *t != 0)
                    .unwrap_or(0);
                let (act, max) = [
                    ("gt/gt0/rps_act_freq_mhz", "gt/gt0/rps_max_freq_mhz"),
                    ("gt_act_freq_mhz", "gt_max_freq_mhz"),
                ]
                .into_iter()
                .find(|(act, _)| fs::exists(format!("{card}/{act}")).unwrap_or(false))
                .map_or((0, 0), |(act, max)| {
                    (sys::number(format!("{card}/{act}")), sys::number(format!("{card}/{max}")))
                });
                one = json!({ "key": slot, "asleep": false, "load": load, "video": most(&["video", "enc", "dec"], true),
                              "temp": temp as f64 / 1000.0,
                              "memUsed": sys::number(format!("{device}/mem_info_vram_used")) as f64 / GIB,
                              "memTotal": sys::number(format!("{device}/mem_info_vram_total")) as f64 / GIB,
                              "freq": act, "maxFreq": max });
            }
            if by_process {
                let mut by_name: HashMap<String, f64> = HashMap::new();
                for (pid, percent) in busy {
                    *by_name.entry(procs::name(pid)).or_default() += percent;
                }
                let mut rows: Vec<_> = by_name.into_iter().filter(|(_, v)| *v >= 0.1).collect();
                rows.sort_by(|a, b| b.1.total_cmp(&a.1));
                let row =
                    |(name, v): &(String, f64)| json!({ "name": name, "pct": (v * 10.0).round() / 10.0 });
                one["clients"] = rows.iter().take(6).map(row).collect();
            }
            out.push(one);
        }
        self.previous = clients.into_iter().map(|(key, (_, engines))| (key, engines)).collect();
        self.time = now;
        out.into()
    }
}

/// The user behind an open file and the time it had on each engine; none for a file that is gone or
/// tells nothing.
fn client(pid: u32, fd: &str) -> Option<(Client, Engines)> {
    let text = sys::read(format!("/proc/{pid}/fdinfo/{fd}"));
    let (mut id, mut slot, mut engines) = (None, None, Engines::new());
    for line in text.lines() {
        let Some((name, value)) = line.split_once(':') else { continue };
        let value = value.trim();
        match name {
            "drm-client-id" => id = Some(value.to_owned()),
            "drm-pdev" => slot = Some(value.to_owned()),
            _ => {
                if let (Some(engine), Some(ns)) =
                    (name.strip_prefix("drm-engine-"), value.strip_suffix(" ns"))
                {
                    engines.insert(engine.to_owned(), ns.parse().ok()?);
                }
            }
        }
    }
    (!engines.is_empty()).then_some(((slot?, id?), engines))
}

/// The name from pci.ids, the text in brackets: "Raptor Lake-P [Iris Xe Graphics]".
fn pci_name(slot: &str) -> String {
    let id = |what: &str| {
        sys::read(format!("/sys/bus/pci/devices/{slot}/{what}")).trim_start_matches("0x").to_owned()
    };
    let (vendor, model) = (id("vendor"), id("device"));
    for path in [
        "/usr/share/hwdata/pci.ids",
        "/usr/share/misc/pci.ids",
        "/run/current-system/sw/share/hwdata/pci.ids",
    ] {
        let Ok(file) = fs::File::open(path) else { continue };
        let mut inside = false;
        for line in BufReader::new(file).split(b'\n').map_while(Result::ok) {
            let line = String::from_utf8_lossy(&line);
            if !line.starts_with(['\t', '#']) && !line.is_empty() {
                inside = line.starts_with(&vendor);
            } else if inside
                && let Some(name) = line.strip_prefix('\t').and_then(|l| l.strip_prefix(model.as_str()))
            {
                let name = name.trim();
                let short =
                    name.split_once('[').and_then(|(_, n)| n.rsplit_once(']')).map_or(name, |(n, _)| n);
                return short.trim_end_matches(" Graphics").to_owned();
            }
        }
    }
    match vendor.as_str() {
        "8086" => "Intel graphics",
        "1002" => "AMD graphics",
        "10de" => "NVIDIA graphics",
        _ => "Graphics",
    }
    .into()
}
