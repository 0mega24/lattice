//! Volumes, network shares and the drives under them. A share is never opened: asking a sleeping one
//! for its free space would mount it, or hang.
use crate::sys;
use serde::Serialize;
use serde_json::{Value, json};
use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{Duration, Instant};

const LOCAL: [&str; 16] = [
    "ext2", "ext3", "ext4", "xfs", "btrfs", "f2fs", "zfs", "bcachefs", "vfat", "exfat", "ntfs", "ntfs3",
    "fuseblk", "jfs", "reiserfs", "nilfs2",
];
const SHARES: [&str; 5] = ["nfs", "nfs4", "cifs", "smb3", "fuse.sshfs"];

#[derive(Serialize)]
pub struct Volume {
    mount: String,
    fs: String,
    used: f64,
    total: f64,
    #[serde(skip)]
    source: String,
}

#[derive(Serialize)]
pub struct Share {
    name: String,
    mount: String,
    on: bool,
}

#[derive(Serialize)]
pub struct Drive {
    pub key: String,
    name: String,
    pub bus: &'static str,
    volumes: Vec<Volume>,
}

/// /proc writes a space and other special letters as \040.
fn unescape(text: &str) -> String {
    let mut parts = text.split('\\');
    let mut out = parts.next().unwrap_or_default().to_owned();
    for part in parts {
        if let Some(code) = part.get(..3).and_then(|code| u8::from_str_radix(code, 8).ok()) {
            out.push(code.into());
            out.push_str(&part[3..]);
        } else {
            out.push('\\');
            out.push_str(part);
        }
    }
    out
}

/// A volume is one filesystem, under its shortest mount point.
pub fn mounts() -> (Vec<Volume>, Vec<Share>) {
    let mut local: Vec<((String, String), Vec<String>)> = Vec::new();
    let mut shares: Vec<Share> = Vec::new();
    for line in sys::read("/proc/self/mounts").lines() {
        let mut fields = line.split(' ');
        let (Some(source), Some(target), Some(kind)) = (fields.next(), fields.next(), fields.next()) else {
            continue;
        };
        let target = unescape(target);
        let system = || {
            let first = target.split('/').nth(1).unwrap_or_default();
            ["proc", "sys", "dev", "boot", "efi"].contains(&first)
        };
        if SHARES.contains(&kind) || (kind == "autofs" && !system()) {
            shares.retain(|s| s.mount != target);
            let name = target.rsplit('/').next().unwrap_or_default().to_owned();
            shares.push(Share { name, mount: target, on: kind != "autofs" });
        } else if LOCAL.contains(&kind) {
            let key = (source.to_owned(), kind.to_owned());
            match local.iter_mut().find(|(k, _)| *k == key) {
                Some((_, targets)) => targets.push(target),
                None => local.push((key, vec![target])),
            }
        }
    }
    let mut volumes = Vec::new();
    for ((source, fs), targets) in local {
        shares.retain(|s| !targets.contains(&s.mount));
        // The place where the user works with it, not a tool's view of the whole filesystem.
        let tool = |t: &str| t.starts_with("/mnt/btr") || t.starts_with("/run") || t.contains("/.");
        let Some(mount) = targets.into_iter().min_by_key(|t| (tool(t), t.len(), t.clone())) else { continue };
        let Ok(st) = rustix::fs::statvfs(&mount) else { continue };
        if st.f_blocks > 0 {
            let used = (st.f_blocks - st.f_bfree) * st.f_frsize;
            let total = used + st.f_bavail * st.f_frsize;
            volumes.push(Volume { mount, fs, source, used: used as f64 / 1e9, total: total as f64 / 1e9 });
        }
    }
    let mut volumes = zfs(volumes);
    volumes.sort_by(|a, b| a.mount.cmp(&b.mount));
    (volumes, shares)
}

/// ZFS says itself what a dataset uses (with children and snapshots) and how its pool is. A parent
/// that is almost only one mounted child is left out (tank above tank/home/me).
fn zfs(volumes: Vec<Volume>) -> Vec<Volume> {
    if volumes.iter().all(|v| v.fs != "zfs") {
        return volumes;
    }
    let ask = |program: &str, columns: &str| {
        sys::output(Command::new(program).args(["list", "-Hp", "-o", columns]), Duration::from_secs(2))
    };
    let (Ok(rows), Ok(pools)) = (ask("zfs", "name,used,avail"), ask("zpool", "name,health")) else {
        return volumes;
    };
    let mut usage: HashMap<&str, (f64, f64)> = HashMap::new();
    for row in rows.lines() {
        if let [name, used, avail] = row.split('\t').collect::<Vec<_>>()[..] {
            usage.insert(name, (used.parse().unwrap_or(0.0), avail.parse().unwrap_or(0.0)));
        }
    }
    let health: HashMap<&str, &str> = pools.lines().filter_map(|row| row.split_once('\t')).collect();
    let mounted: Vec<String> = volumes.iter().filter(|v| v.fs == "zfs").map(|v| v.source.clone()).collect();
    let adjust = |mut v: Volume| {
        let Some(&(used, avail)) = usage.get(v.source.as_str()).filter(|_| v.fs == "zfs") else {
            return Some(v);
        };
        let inside = format!("{}/", v.source);
        let fills =
            |c: &String| c.starts_with(&inside) && usage.get(c.as_str()).is_some_and(|u| u.0 >= 0.95 * used);
        if mounted.iter().any(fills) {
            return None;
        }
        let pool = v.source.split('/').next().unwrap_or_default();
        let state = health.get(pool).copied().unwrap_or_default().to_lowercase();
        (v.used, v.total) = (used / 1e9, (used + avail) / 1e9);
        v.fs = format!("zfs · {pool} {state}").trim_end().into();
        Some(v)
    };
    volumes.into_iter().filter_map(adjust).collect()
}

/// The drive under a device: through partitions, encryption and volume groups.
fn disk_of(source: &str) -> String {
    let name = |p: &Path| p.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
    let real = |p: PathBuf| fs::canonicalize(&p).unwrap_or(p);
    let mut path = real(Path::new("/sys/class/block").join(name(&real(source.into()))));
    loop {
        if let Some(below) = sys::names(path.join("slaves")).first() {
            path = real(path.join("slaves").join(below));
        } else if path.join("partition").exists() {
            path.pop();
        } else {
            return if path.join("size").exists() { name(&path) } else { String::new() };
        }
    }
}

fn drive_name(model: &str) -> String {
    let digits = |s: &str| !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit());
    // Crucial has only a part number: CT2000P5PSSD8 is a "P5 Plus" of 2 TB.
    if let Some(rest) = model.strip_prefix("CT")
        && let Some((series, tail)) = rest.trim_start_matches(|c: char| c.is_ascii_digit()).split_once("SSD")
        && !series.is_empty()
        && tail.starts_with(|c: char| c.is_ascii_digit())
    {
        let plus = series.strip_suffix('P').filter(|s| s.strip_prefix('P').is_some_and(digits));
        return plus.map_or_else(|| series.to_owned(), |s| format!("{s} Plus"));
    }
    // The words before the part number and the size: "WD PC SN740 SDDPMQD-1T00-1101", "Samsung SSD 860 QVO 4TB".
    let size =
        |w: &str| w.strip_suffix("GB").or(w.strip_suffix("TB")).is_some_and(|n| n.parse::<f64>().is_ok());
    let part = |w: &str| {
        w.find('-').is_some_and(|i| i > 0 && i + 1 < w.len())
            && w.bytes().all(|b| b.is_ascii_uppercase() || b.is_ascii_digit() || b == b'-')
    };
    let words = model.split_whitespace().filter(|w| !size(w) && !part(w) && *w != "SSD" && *w != "Samsung");
    let name = words.collect::<Vec<_>>().join(" ");
    if name.is_empty() { model.to_owned() } else { name }
}

/// The drives that hold a mounted volume, each with its volumes.
pub fn drives(volumes: Vec<Volume>) -> Vec<Drive> {
    let mut out: Vec<Drive> = Vec::new();
    for volume in volumes {
        let zfs = volume.fs.starts_with("zfs");
        let pool = || volume.source.split('/').next().unwrap_or_default().to_owned();
        let key = if zfs { pool() } else { disk_of(&volume.source) };
        if let Some(drive) = out.iter_mut().find(|d| d.key == key) {
            drive.volumes.push(volume);
            continue;
        }
        let block = Path::new("/sys/block").join(&key);
        let usb = || fs::canonicalize(&block).is_ok_and(|p| p.to_string_lossy().contains("/usb"));
        let bus = match key.as_str() {
            _ if zfs => "zfs",
            k if k.starts_with("nvme") => "nvme",
            _ if usb() => "usb",
            k if k.starts_with("sd") => "sata",
            _ => "",
        };
        let model = [block.join("device/model"), block.join("device/name")].into_iter().map(sys::read);
        let name =
            model.into_iter().find(|m| !zfs && !m.is_empty()).map_or_else(|| key.clone(), |m| drive_name(&m));
        out.push(Drive { key, name, bus, volumes: vec![volume] });
    }
    // Two of a kind get a number.
    let names: Vec<String> = out.iter().map(|d| d.name.clone()).collect();
    for (i, drive) in out.iter_mut().enumerate() {
        let same = |list: &[String]| list.iter().filter(|n| **n == names[i]).count();
        if same(&names) > 1 {
            drive.name = format!("{} {}", names[i], same(&names[..=i]));
        }
    }
    out.sort_by_key(|d| (d.bus != "nvme", d.volumes.iter().map(|v| v.mount.clone()).min()));
    out
}

#[derive(Default)]
pub struct Traffic {
    previous: HashMap<String, u64>,
    time: Option<Instant>,
}

impl Traffic {
    pub fn sample(&mut self, keys: &[String]) -> Value {
        let now = Instant::now();
        let dt = self.time.map_or(0.1, |t| (now - t).as_secs_f64().max(0.1));
        let mut out = Vec::new();
        for key in keys {
            let block = PathBuf::from("/sys/block").join(key);
            let stat = sys::read(block.join("stat"));
            let stat: Vec<u64> = stat.split_whitespace().filter_map(|n| n.parse().ok()).collect();
            let (Some(read), Some(written)) = (stat.get(2), stat.get(6)) else { continue };
            let total = (read + written) * 512;
            let moved = total.saturating_sub(self.previous.insert(key.clone(), total).unwrap_or(total));
            // Asking a hard disk for its temperature can keep it from spinning down.
            let awake = moved > 0 || sys::read(block.join("queue/rotational")) == "0";
            let temp = if awake { temperature(&block.join("device")) } else { 0.0 };
            out.push(json!({ "key": key, "rate": moved as f64 / dt, "temp": temp }));
        }
        self.time = Some(now);
        out.into()
    }
}

fn temperature(device: &Path) -> f64 {
    // NVMe has hwmonN in the device folder, SATA has it in a folder hwmon.
    [device.to_owned(), device.join("hwmon")]
        .iter()
        .flat_map(|dir| sys::names(dir).into_iter().filter(|n| n.starts_with("hwmon")).map(|n| dir.join(n)))
        .map(|dir| sys::number(dir.join("temp1_input")))
        .find(|t| *t != 0)
        .map_or(0.0, |t| t as f64 / 1000.0)
}

#[cfg(test)]
mod tests {
    #[test]
    fn drive_names() {
        for (model, name) in [
            ("CT2000P5PSSD8", "P5 Plus"),
            ("CT1000MX500SSD1", "MX500"),
            ("WD PC SN740 SDDPMQD-1T00-1101", "WD PC SN740"),
            ("Samsung SSD 860 QVO 4TB", "860 QVO"),
            ("ST4000DM004-2CV104", "ST4000DM004-2CV104"),
        ] {
            assert_eq!(super::drive_name(model), name);
        }
    }

    #[test]
    fn mount_points_with_a_space() {
        assert_eq!(super::unescape(r"/media/my\040disk"), "/media/my disk");
    }
}
