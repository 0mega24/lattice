#!/usr/bin/env python3
"""Stream system stats as JSON lines: one sample every 10 s, or every 2 s when asked.

The shell writes what it wants on stdin, one line of words: "fast" (every 2 s), "drives" (traffic and
temperature per drive), "clients" (graphics use by process), "procs" (top processes), "shale" (the
compositor's own stats). A line with "hw" names the parts and how full each volume is; it comes at the
start, when a mount changes (the kernel wakes us) and once a minute.

Graphics load needs no root: NVIDIA through its own library (NVML), amdgpu from sysfs, i915 from DRM
fdinfo, which shows only the user's own processes (the compositor and the desktop apps are among them).
A network share is never opened: asking a sleeping one for its free space would mount it, or hang.
"""
import ctypes, glob, json, os, re, select, subprocess, sys, time
from pathlib import Path

SHALEC = str(Path(__file__).resolve().parent / "shalec")
ENGINE = re.compile(r"drm-engine-([\w-]+):\s*(\d+) ns")
PCI = re.compile(r"[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.\d$")


def read(path, default=""):
    try:
        with open(path) as f:
            return f.read().strip()
    except (OSError, UnicodeDecodeError):
        return default


def number(path):
    text = read(path)
    return int(text) if text.lstrip("-").isdigit() else 0


def cpu_times():
    return list(map(int, open("/proc/stat").readline().split()[1:9]))


def cpu_name():
    name = re.search(r"model name\s*:\s*(.*)", read("/proc/cpuinfo"))
    name = re.sub(r"\((R|TM|tm)\)|\d+th Gen|Intel|AMD|CPU|Processor|\d+-Core|@.*", "", name.group(1) if name else "")
    return " ".join(name.split()) or "Processor"


def cpu_sensor():
    for d in glob.glob("/sys/class/hwmon/hwmon*"):
        if read(d + "/name") in ("coretemp", "k10temp", "zenpower", "cpu_thermal"):
            return d + "/temp1_input"
    return ""


class Nvml:
    """The few calls of NVIDIA's management library we need. It comes with the driver."""

    class Process(ctypes.Structure):
        _fields_ = [("pid", ctypes.c_uint), ("time", ctypes.c_ulonglong), ("sm", ctypes.c_uint),
                    ("mem", ctypes.c_uint), ("enc", ctypes.c_uint), ("dec", ctypes.c_uint)]

    def __init__(self):
        self.lib, self.cards, self.seen = None, {}, {}
        if not glob.glob("/sys/bus/pci/drivers/nvidia/*:*"):
            return
        for name in ("libnvidia-ml.so.1", "/run/opengl-driver/lib/libnvidia-ml.so.1"):
            try:
                lib = ctypes.CDLL(name)
            except OSError:
                continue
            if lib.nvmlInit_v2() == 0:
                self.lib = lib
                break

    def card(self, slot):
        if self.lib and slot not in self.cards:
            handle = ctypes.c_void_p()
            if self.lib.nvmlDeviceGetHandleByPciBusId_v2(slot.encode(), ctypes.byref(handle)) == 0:
                self.cards[slot] = handle
        return self.cards.get(slot)

    def get(self, slot, call, *args, kind=ctypes.c_uint, size=1):
        out = (kind * size)()
        ok = getattr(self.lib, "nvmlDeviceGet" + call)(self.cards[slot], *args, out) == 0
        return list(out) if ok else [0] * size

    def name(self, slot):
        out = ctypes.create_string_buffer(96)
        self.lib.nvmlDeviceGetName(self.cards[slot], out, 96)
        return out.value.decode(errors="replace")

    def sample(self, slot):
        total, _, used = self.get(slot, "MemoryInfo", kind=ctypes.c_ulonglong, size=3)
        video = ctypes.c_uint()
        self.lib.nvmlDeviceGetDecoderUtilization(self.cards[slot], ctypes.byref(video), ctypes.byref(ctypes.c_uint()))
        return {"load": self.get(slot, "UtilizationRates", size=2)[0], "video": video.value,
                "temp": self.get(slot, "Temperature", 0)[0], "memUsed": used / 2**30, "memTotal": total / 2**30,
                "freq": self.get(slot, "ClockInfo", 0)[0], "maxFreq": self.get(slot, "MaxClockInfo", 0)[0]}

    def processes(self, slot):
        """{pid: percent} since the last call."""
        rows, count = (self.Process * 256)(), ctypes.c_uint(256)
        since = ctypes.c_ulonglong(self.seen.get(slot, 0))
        if self.lib.nvmlDeviceGetProcessUtilization(self.cards[slot], rows, ctypes.byref(count), since) != 0:
            return {}
        used = rows[:min(count.value, 256)]
        self.seen[slot] = max([r.time for r in used], default=since.value)
        return {str(r.pid): r.sm for r in used if r.sm <= 100}


def pci_name(device):
    """The marketing name from pci.ids, the text in brackets: "Raptor Lake-P [Iris Xe Graphics]"."""
    vendor, model = read(device + "/vendor")[2:], read(device + "/device")[2:]
    for ids in ("/usr/share/hwdata/pci.ids", "/usr/share/misc/pci.ids", "/run/current-system/sw/share/hwdata/pci.ids"):
        inside = False
        try:
            lines = open(ids, errors="replace")
        except OSError:
            continue
        with lines:
            for line in lines:
                if line[0] not in "\t#\n":
                    inside = line.startswith(vendor)
                elif inside and line.startswith("\t" + model):
                    name = line[5:].strip()
                    found = re.search(r"\[(.*)\]", name)
                    return re.sub(r" Graphics$", "", found.group(1) if found else name)
    return {"8086": "Intel graphics", "1002": "AMD graphics", "10de": "NVIDIA graphics"}.get(vendor, "Graphics")


class Gpus:
    def __init__(self):
        self.nvml, self.names = Nvml(), {}
        self.files, self.young, self.scanned = {}, {}, 0
        self.previous, self.time = {}, time.monotonic()
        self.find()

    def find(self):
        """Every graphics card, by its PCI address."""
        self.cards, self.screens = {}, set()
        for card in sorted(glob.glob("/sys/class/drm/card[0-9]*")):
            slot = os.path.basename(os.path.realpath(card.split("-")[0] + "/device"))
            if "-" not in os.path.basename(card):
                self.cards[slot] = card
            elif read(card + "/status") == "connected":
                self.screens.add(slot)
        for device in glob.glob("/sys/bus/pci/drivers/nvidia/*:*"):
            self.cards.setdefault(os.path.basename(device), "")

    def asleep(self, slot):
        return read(f"/sys/bus/pci/devices/{slot}/power/runtime_status") == "suspended"

    def parts(self):
        self.find()
        out = []
        for slot in self.cards:
            if slot not in self.names:
                if self.nvml.card(slot):
                    self.names[slot] = re.sub(r"NVIDIA |GeForce ", "", self.nvml.name(slot))
                else:
                    self.names[slot] = pci_name(f"/sys/bus/pci/devices/{slot}")
            role = "graphics" if len(self.cards) == 1 else "screens" if slot in self.screens else "compute"
            out.append({"key": slot, "name": self.names[slot], "role": role})
        return out

    def scan(self):
        """The open DRM files: new processes at once, all of them once a minute. Looking at every open
        file costs 25 ms, reading the known ones 1 ms."""
        now = time.monotonic()
        pids = {p for p in os.listdir("/proc") if p.isdigit()}
        first, everything = not self.scanned, now - self.scanned > 60
        if everything:
            self.scanned = now
        for pid in pids:
            self.young.setdefault(pid, 0 if first else now)
        for pid in [p for p in self.young if p not in pids]:
            del self.young[pid]
            self.files.pop(pid, None)
        for pid, born in self.young.items():
            # A process opens the card some time after it starts.
            if not everything and now - born > 15:
                continue
            found = {}
            try:
                for fd in os.listdir(f"/proc/{pid}/fd"):
                    if os.readlink(f"/proc/{pid}/fd/{fd}").startswith("/dev/dri/"):
                        # One client can have many files, all with the same numbers.
                        found.setdefault(self.client(pid, fd)[0], fd)
            except OSError:
                pass
            found.pop(None, None)
            if found:
                self.files[pid] = found
            else:
                self.files.pop(pid, None)

    @staticmethod
    def client(pid, fd):
        """((card, client), {engine: ns}), or (None, {}) for a file that is gone or tells nothing."""
        text = read(f"/proc/{pid}/fdinfo/{fd}")
        client, slot = re.search(r"drm-client-id:\s*(\d+)", text), re.search(r"drm-pdev:\s*(\S+)", text)
        if not client or not slot or "drm-engine-" not in text:
            return None, {}
        return (slot.group(1), client.group(1)), {n: int(v) for n, v in ENGINE.findall(text)}

    def clients(self):
        """{(card, client): (pid, {engine: ns})}"""
        self.scan()
        out = {}
        for pid, clients in self.files.items():
            for key, fd in clients.items():
                now, engines = self.client(pid, fd)
                if now == key:
                    out[key] = (pid, engines)
                else:
                    self.young[pid] = time.monotonic()  # closed or used again: look at this process anew
        return out

    def sample(self, want):
        fdinfo = any(slot not in self.nvml.cards for slot in self.cards)
        now, clients = time.monotonic(), self.clients() if fdinfo else {}
        dt = max(1, (now - self.time) * 1e9)
        engines, users = {}, {}
        for key, (pid, engine) in clients.items():
            old = self.previous.get(key, (pid, engine))[1]
            for name, ns in engine.items():
                busy = 100 * max(0, ns - old.get(name, ns)) / dt
                engines.setdefault(key[0], {}).setdefault(name, []).append(busy)
                users.setdefault(key[0], {}).setdefault(pid, []).append(busy)
        self.previous, self.time = clients, now
        out = []
        for slot, card in self.cards.items():
            one = {"key": slot, "asleep": self.asleep(slot), "load": 0, "video": 0, "temp": 0, "memUsed": 0,
                   "memTotal": 0, "freq": 0, "maxFreq": 0}
            if one["asleep"]:
                out.append(one)
                continue
            device = f"/sys/bus/pci/devices/{slot}"
            busy = {n: min(100.0, sum(v)) for n, v in engines.get(slot, {}).items()}
            by_pid = {pid: sum(v) for pid, v in users.get(slot, {}).items()}
            if slot in self.nvml.cards:
                one.update(self.nvml.sample(slot))
                by_pid = self.nvml.processes(slot) if "clients" in want else {}
            else:
                render = [v for n, v in busy.items() if not n.startswith(("video", "enc", "dec", "copy"))]
                one["load"] = max(render, default=0)
                one["video"] = max([v for n, v in busy.items() if n.startswith(("video", "enc", "dec"))], default=0)
                if os.path.exists(device + "/gpu_busy_percent"):
                    one["load"] = number(device + "/gpu_busy_percent")
                one["memUsed"] = number(device + "/mem_info_vram_used") / 2**30
                one["memTotal"] = number(device + "/mem_info_vram_total") / 2**30
                for sensor in glob.glob(device + "/hwmon/hwmon*/temp1_input"):
                    one["temp"] = number(sensor) / 1000
                for act, top in (("gt/gt0/rps_act_freq_mhz", "gt/gt0/rps_max_freq_mhz"), ("gt_act_freq_mhz", "gt_max_freq_mhz")):
                    if os.path.exists(f"{card}/{act}"):
                        one["freq"], one["maxFreq"] = number(f"{card}/{act}"), number(f"{card}/{top}")
                        break
            if "clients" in want:
                names = {}
                for pid, pct in by_pid.items():
                    names[comm(pid)] = names.get(comm(pid), 0) + pct
                one["clients"] = sorted(({"name": n, "pct": round(v, 1)} for n, v in names.items() if v >= 0.1),
                                        key=lambda x: -x["pct"])[:6]
            out.append(one)
        return out


LOCAL_FS = {"ext2", "ext3", "ext4", "xfs", "btrfs", "f2fs", "zfs", "bcachefs", "vfat", "exfat",
            "ntfs", "ntfs3", "fuseblk", "jfs", "reiserfs", "nilfs2"}
SHARE_FS = {"nfs", "nfs4", "cifs", "smb3", "fuse.sshfs"}


def mounts():
    """(volumes, shares). A volume is one filesystem, under its shortest mount point."""
    local, shares = {}, {}
    for line in open("/proc/self/mounts").read().splitlines():
        source, target, fstype = line.split()[:3]
        target = re.sub(r"\\(\d{3})", lambda m: chr(int(m.group(1), 8)), target)
        if fstype in SHARE_FS or (fstype == "autofs" and not re.match(r"/(proc|sys|dev|boot|efi)\b", target)):
            shares[target] = {"name": os.path.basename(target), "mount": target, "on": fstype != "autofs"}
        elif fstype in LOCAL_FS:
            local.setdefault((source, fstype), []).append(target)
    volumes = []
    for (source, fstype), targets in local.items():
        shares = {t: s for t, s in shares.items() if t not in targets}
        # The place where the user works with it, not a tool's view of the whole filesystem.
        target = min(targets, key=lambda t: (t.startswith(("/mnt/btr", "/run")) or "/." in t, len(t), t))
        try:
            st = os.statvfs(target)
        except OSError:
            continue
        used = (st.f_blocks - st.f_bfree) * st.f_frsize
        if st.f_blocks > 0:
            volumes.append({"mount": target, "fs": fstype, "source": source, "used": used / 1e9,
                            "total": (used + st.f_bavail * st.f_frsize) / 1e9})
    return sorted(zfs_adjust(volumes), key=lambda m: m["mount"]), list(shares.values())


def disk_of(source):
    """The drive under a device: through partitions, encryption and volume groups."""
    path = os.path.realpath("/sys/class/block/" + os.path.basename(os.path.realpath(source)))
    while True:
        below = glob.glob(path + "/slaves/*")
        if below:
            path = os.path.realpath(below[0])
        elif os.path.exists(path + "/partition"):
            path = os.path.dirname(path)
        else:
            return os.path.basename(path) if os.path.exists(path + "/size") else ""


def drive_name(disk):
    model = read(f"/sys/block/{disk}/device/model") or read(f"/sys/block/{disk}/device/name")
    crucial = re.match(r"CT\d+(\w+?)SSD\d+", model)
    if crucial:
        return re.sub(r"^(P\d+)P$", r"\1 Plus", crucial.group(1))
    # The words before the part number and the size: "WD PC SN740 SDDPMQD-1T00-1101", "Samsung SSD 860 QVO 4TB".
    words = [w for w in model.split() if not re.fullmatch(r"\d+(\.\d+)?[GT]B|[A-Z0-9]+-[A-Z0-9-]+|SSD|Samsung", w)]
    return " ".join(words) or model or disk


def drives(volumes):
    """The drives that hold a mounted volume, each with its volumes."""
    out = {}
    for v in volumes:
        zfs = v["fs"].startswith("zfs")
        disk = v["source"].split("/")[0] if zfs else disk_of(v["source"])
        if disk not in out:
            bus = "zfs" if zfs else "nvme" if disk.startswith("nvme") else "usb" if "/usb" in os.path.realpath(f"/sys/block/{disk}") else "sata" if disk.startswith("sd") else ""
            out[disk] = {"key": disk, "name": disk if zfs else drive_name(disk), "bus": bus, "volumes": []}
        out[disk]["volumes"].append({k: v[k] for k in ("mount", "fs", "used", "total")})
    names = [d["name"] for d in out.values()]
    for i, d in enumerate(out.values()):
        if names.count(d["name"]) > 1:
            d["name"] += f" {names[:i + 1].count(names[i])}"
    return sorted(out.values(), key=lambda d: (d["bus"] != "nvme", min(v["mount"] for v in d["volumes"])))


class DriveTraffic:
    def __init__(self):
        self.previous, self.time = {}, 0

    def sample(self, keys):
        now, out = time.monotonic(), []
        for key in keys:
            stat = [int(n) for n in read(f"/sys/block/{key}/stat").split()]
            if len(stat) < 7:
                continue
            total = (stat[2] + stat[6]) * 512
            moved = total - self.previous.get(key, total)
            self.previous[key] = total
            one = {"key": key, "rate": moved / max(0.1, now - self.time), "temp": 0}
            # Asking a hard disk for its temperature can keep it from spinning down.
            if moved or read(f"/sys/block/{key}/queue/rotational") == "0":
                for sensor in glob.glob(f"/sys/block/{key}/device/hwmon*/temp1_input") + glob.glob(f"/sys/block/{key}/device/hwmon/hwmon*/temp1_input"):
                    one["temp"] = number(sensor) / 1000
            out.append(one)
        self.time = now
        return out


def zfs_adjust(entries):
    """ZFS: use `zfs list` usage (includes children and snapshots), label the
    pool's health, and hide parent datasets whose space is almost entirely one
    mounted child (e.g. tank and tank/data above tank/home/omega24)."""
    if not any(m["fs"] == "zfs" for m in entries):
        return entries
    try:
        rows = subprocess.run(["zfs", "list", "-Hp", "-o", "name,used,avail"], capture_output=True, text=True, timeout=2).stdout
        pools = subprocess.run(["zpool", "list", "-Hp", "-o", "name,health"], capture_output=True, text=True, timeout=2).stdout
    except Exception:
        return entries
    usage = {}
    for row in rows.splitlines():
        name, used, avail = row.split("\t")
        usage[name] = (int(used), int(avail))
    health = dict(row.split("\t") for row in pools.splitlines() if "\t" in row)
    mounted = {m["source"] for m in entries if m["fs"] == "zfs"}
    out = []
    for m in entries:
        if m["fs"] != "zfs" or m["source"] not in usage:
            out.append(m)
            continue
        used, avail = usage[m["source"]]
        children = [c for c in mounted if c.startswith(m["source"] + "/")]
        if any(usage.get(c, (0, 0))[0] >= 0.95 * used for c in children):
            continue
        pool = m["source"].split("/")[0]
        m.update(used=used / 1e9, total=(used + avail) / 1e9,
                 fs=f"zfs · {pool} {health.get(pool, '').lower()}".strip())
        out.append(m)
    return out


TICKS = os.sysconf("SC_CLK_TCK")
PAGE = os.sysconf("SC_PAGE_SIZE")


def proc_times():
    """{pid: (cpu_ticks, rss_bytes)} for all visible processes."""
    out = {}
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            stat = open(f"/proc/{d}/stat").read()
            fields = stat[stat.rindex(")") + 2:].split()
            # utime, stime are fields 14 and 15 (index 11, 12 after the name)
            ticks = int(fields[11]) + int(fields[12])
            rss = int(open(f"/proc/{d}/statm").read().split()[1]) * PAGE
            out[d] = (ticks, rss)
        except (OSError, ValueError, IndexError):
            pass
    return out


def processes(prev, now, dt):
    """Top processes by CPU (% of one core, like top) and by memory."""
    rows = []
    for pid, (ticks, rss) in now.items():
        old = prev.get(pid)
        cpu = 100 * (ticks - old[0]) / TICKS / dt if old and dt > 0 else 0.0
        rows.append((pid, cpu, rss))
    def row(r):
        return {"pid": int(r[0]), "name": comm(r[0]), "cpu": round(r[1], 1), "mem": round(r[2] / 1048576, 1)}
    by_cpu = [row(r) for r in sorted(rows, key=lambda r: -r[1])[:12]]
    by_mem = [row(r) for r in sorted(rows, key=lambda r: -r[2])[:12]]
    return {"count": len(rows), "byCpu": by_cpu, "byMem": by_mem}


def comm(pid):
    try:
        name = open(f"/proc/{pid}/comm").read().strip()
        if name.startswith("ld-linux"):
            # Launched through the dynamic loader: name it after the program.
            args = open(f"/proc/{pid}/cmdline").read().split("\0")
            rest, skip = [], False
            for a in args[1:]:
                if skip:
                    skip = False
                elif a in ("--library-path", "--preload", "--audit", "--argv0"):
                    skip = True
                elif a and not a.startswith("-"):
                    rest.append(a)
            name = os.path.basename(rest[0]) if rest else name
        return name
    except OSError:
        return "?"


def shale():
    def q(*args):
        try:
            out = subprocess.run([SHALEC, "query", *args], capture_output=True, text=True, timeout=1).stdout
            return json.loads(out)
        except Exception:
            return None
    perf, effects, windows = q("--perf"), q("--effects"), q("--windows")
    if not perf:
        return None
    windows = windows or []
    return {
        "fps": perf.get("fps", 0), "frames": perf.get("frames", 0), "uptime": perf.get("uptime_s", 0),
        "commitAvg": perf.get("commit_us", {}).get("avg", 0) / 1000, "commitMax": perf.get("commit_us", {}).get("max", 0) / 1000,
        "blurNodes": perf.get("blur_nodes_active", 0),
        "renderer": (effects or {}).get("renderer", "?"), "scenefx": (effects or {}).get("scenefx_version", ""),
        "blur": (effects or {}).get("blur", {}).get("enabled", False), "blurStrength": (effects or {}).get("blur", {}).get("strength", 0),
        "corner": (effects or {}).get("corner", {}).get("configured_radius", 0),
        "animations": (effects or {}).get("animation", {}).get("enabled", False),
        "windows": len(windows), "visible": sum(1 for w in windows if w.get("visible")),
        "floating": sum(1 for w in windows if w.get("state") == "floating"),
    }


def main():
    want = set(sys.argv[1:])
    gpus, traffic = Gpus(), DriveTraffic()
    sensor, processor = cpu_sensor(), cpu_name()
    cpu, procs, disks = cpu_times(), {}, []
    last = procs_time = time.monotonic()
    gpus.sample(want)
    named = 0
    mountinfo = open("/proc/self/mountinfo")
    watch = select.poll()
    watch.register(sys.stdin, select.POLLIN)
    watch.register(mountinfo, select.POLLPRI)

    def step():
        return 2 if "fast" in want else 10

    def next_even():
        """Readings land on even seconds, in step with the shell's clock."""
        wait = step() - time.time() % step()
        return time.monotonic() + (wait if wait > 1 else wait + step())

    deadline = time.monotonic() + 0.5
    while True:
        wait = deadline - time.monotonic()
        if wait > 0:
            for fd, event in watch.poll(wait * 1000):
                if fd != sys.stdin.fileno():
                    mountinfo.seek(0)
                    mountinfo.read()  # arms the next wake-up
                    named = 0
                    deadline = min(deadline, time.monotonic() + 0.3)  # mounts come in groups
                    continue
                line = os.read(fd, 4096).decode()
                if not line:  # the shell went away
                    return
                words = set(line.splitlines()[-1].split())
                fresh, want = words - want, words
                if "procs" in fresh:
                    procs, procs_time = proc_times(), time.monotonic()
                if "drives" in fresh:
                    traffic.sample(disks)
                # Report soon, so a new reader fills quickly.
                deadline = min(next_even(), time.monotonic() + 0.5) if fresh else next_even()
            continue
        deadline = next_even()
        now, times = time.monotonic(), cpu_times()
        total = sum(times) - sum(cpu)
        idle = times[3] + times[4] - cpu[3] - cpu[4]
        m = {l.split(":")[0]: int(l.split()[1]) for l in open("/proc/meminfo")}
        out = {
            "dt": now - last, "cpu": 100 * (1 - idle / total) if total > 0 else 0,
            "memUsed": (m["MemTotal"] - m["MemAvailable"]) / 1048576, "memTotal": m["MemTotal"] / 1048576,
            "temp": number(sensor) / 1000 if sensor else 0, "uptime": float(read("/proc/uptime").split()[0]),
        }
        cpu, last = times, now
        if now - named > 59 or not named:
            named = now
            volumes, shares = mounts()
            found = drives(volumes)
            disks = [d["key"] for d in found if d["bus"] != "zfs"]
            out["hw"] = {"cpu": processor, "gpus": gpus.parts(), "drives": found, "shares": shares}
        out["gpus"] = gpus.sample(want)
        if "drives" in want:
            out["drives"] = traffic.sample(disks)
        if "procs" in want:
            current = proc_times()
            out["processes"] = processes(procs, current, now - procs_time)
            procs, procs_time = current, now
        if "shale" in want:
            out["shale"] = shale()
        print(json.dumps(out), flush=True)


if __name__ == "__main__":
    main()
