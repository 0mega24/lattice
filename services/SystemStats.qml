pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme

// The machine, part by part: one entry for each processor, graphics card, drive and share it really has.
// One long-lived sampler (`latticectl run stats`) feeds it. `users` (bar, desktop widget) want a reading every
// 2 s, `detailUsers` (the dashboard) also what its open tab shows. With only `watchers` (the bar's
// busy and full parts) there is a reading every 10 s.
Singleton {
    id: root
    property int users: 0
    property int detailUsers: 0
    property int watchers: 0
    readonly property bool active: users + detailUsers + watchers > 0 && !Shale.away
    // What each dashboard tab needs on top of the loads; see the words in helper/src/stats/mod.rs.
    readonly property var tabWants: ({
            system: " drives",
            storage: " drives",
            graphics: " clients",
            processes: " procs"
        })
    readonly property string want: users + detailUsers === 0 ? "" : "fast" + (detailUsers > 0 ? tabWants[Config.dashboardTabs[ShellState.dashTab]] ?? "" : "")
    onWantChanged: sampler.sendWant()

    property real cpu: 0
    property real memUsed: 0
    property real memTotal: 1
    property real temp: 0
    property real uptime: 0
    readonly property real memPercent: memUsed / Math.max(1, memTotal)

    // The parts: {cpu, gpus: [{key, name, role}], drives: [{key, name, bus, volumes: [{mount, fs, used, total}]}],
    // shares: [{name, mount, on}]}, sizes in GB. Changes only when a mount changes, else once a minute.
    property var hw: ({
            cpu: "Processor",
            gpus: [],
            drives: [],
            shares: []
        })
    // Readings per graphics card and per drive, by key.
    property var gpus: ({})
    property var traffic: ({})
    // The last 80 s of each load, by key, one point every 2 s.
    property var history: ({})
    readonly property int points: 40
    // Seconds left of a part's graph: a minute after it was last over 15 % busy.
    property var graphFor: ({})

    // What works: the processor, then the graphics cards. {key, name, role, load, temp, asleep, live}
    readonly property var loads: [
        {
            key: "cpu",
            name: hw.cpu,
            role: "processor",
            load: cpu,
            temp: temp,
            asleep: false,
            live: graphFor.cpu > 0
        }
    ].concat(hw.gpus.map(g => ({
                key: g.key,
                name: g.name,
                role: g.role,
                load: gpus[g.key]?.load ?? 0,
                temp: gpus[g.key]?.temp ?? 0,
                asleep: gpus[g.key]?.asleep ?? false,
                live: graphFor[g.key] > 0
            })))
    // Memory: the machine's, then each card that has its own. {key, name, used, total}
    readonly property var memories: [
        {
            key: "ram",
            name: "Memory",
            used: memUsed,
            total: memTotal
        }
    ].concat(hw.gpus.filter(g => gpus[g.key]?.memTotal > 0).map(g => ({
                key: g.key,
                name: g.name,
                used: gpus[g.key].memUsed,
                total: gpus[g.key].memTotal
            })))
    // Drives for the overviews: without boot partitions and the like, until one of those is nearly full.
    readonly property var drives: hw.drives.map(d => Object.assign({}, d, {
            volumes: d.volumes.filter(v => v.total > 3 || fullLevel(v) > 0)
        })).filter(d => d.volumes.length > 0)
    readonly property var volumes: drives.reduce((a, d) => a.concat(d.volumes), [])
    readonly property var fullest: volumes.reduce((a, v) => !a || v.used / v.total > a.used / a.total ? v : a, null)
    readonly property real free: volumes.reduce((a, v) => a + v.total - v.used, 0)

    // Parts that need attention: over 80 % busy for 10 s, or a volume over 85 % full;
    // the worst first. {name, value, level}
    property var hotFor: ({})
    readonly property var attention: loads.filter(l => hotFor[l.key] >= 10).map(l => ({
                name: l.name,
                value: Math.round(l.load) + " %",
                level: 0
            })).concat(volumes.filter(v => fullLevel(v) > 0).sort((a, b) => b.used / b.total - a.used / a.total).map(v => ({
                name: v.mount,
                value: Math.round(100 * v.used / v.total) + " % full",
                level: fullLevel(v)
            }))).sort((a, b) => b.level - a.level)

    // Top processes: {count, byCpu: [...], byMem: [...]} with {pid, name, cpu, mem}.
    property var processes: ({
            count: 0,
            byCpu: [],
            byMem: []
        })
    // How Shale draws: {fps, commitAvg, commitMax, blurNodes}, times in ms, and its effects as `query --effects`
    // tells them. Null without an answer. Measurements, so not in its stream: asked with each reading, while
    // the tab that shows them is open.
    property var shale: null
    property var effects: null
    property var fpsHistory: []
    readonly property bool showsShale: detailUsers > 0 && Config.dashboardTabs[ShellState.dashTab] === "graphics"
    onShowsShaleChanged: if (showsShale) {
        Shale.run(["query", "--effects"], answer => effects = answer.ok ? JSON.parse(answer.output) : null);
        measure();
    }
    function measure() {
        Shale.run(["query", "--perf"], answer => {
            const perf = answer.ok ? JSON.parse(answer.output) : null;
            shale = perf && {
                fps: perf.fps,
                commitAvg: perf.commit_us.avg / 1000,
                commitMax: perf.commit_us.max / 1000,
                blurNodes: perf.blur_nodes_active
            };
            if (perf)
                fpsHistory = fpsHistory.concat([perf.fps]).slice(-points);
        });
    }

    function formatUptime() {
        const m = Math.floor(uptime / 60);
        const d = Math.floor(m / 1440), h = Math.floor(m % 1440 / 60), min = m % 60;
        return (d ? d + "d " : "") + (h ? h + "h " : "") + min + "m";
    }
    function size(gb) {
        return gb >= 1000 ? (gb / 1000).toFixed(gb >= 10000 ? 0 : 1) + " TB" : gb.toFixed(gb >= 100 ? 0 : 1) + " GB";
    }
    // 0 fine, 1 take note, 2 act.
    function fullLevel(volume) {
        const part = volume.used / volume.total;
        return part * 100 >= Config.diskFull ? 2 : part * 100 >= Config.diskNote ? 1 : 0;
    }
    function heatLevel(temp) {
        return temp >= Config.heatHigh ? 2 : temp >= Config.heatNote ? 1 : 0;
    }
    function fullTone(volume, calm) {
        return [calm, Colors.yellow, Colors.red][fullLevel(volume)];
    }
    function heatTone(temp, calm) {
        return [calm, Colors.yellow, Colors.red][heatLevel(temp)];
    }
    // The `count` entries of `list` with the highest score, in their own order: long lists fold.
    function top(list, count, score) {
        if (list.length <= count)
            return list;
        const kept = [...list].sort((a, b) => score(b) - score(a)).slice(0, count);
        return list.filter(x => kept.includes(x));
    }
    function mean(key) {
        const h = history[key] ?? [];
        return h.reduce((a, v) => a + v, 0) / Math.max(1, h.length);
    }

    function take(d) {
        cpu = d.cpu;
        memUsed = d.memUsed;
        memTotal = d.memTotal;
        temp = d.temp;
        uptime = d.uptime;
        if (d.hw)
            hw = d.hw;
        const now = {}, seen = {
            cpu: d.cpu
        };
        for (const g of d.gpus) {
            now[g.key] = g;
            seen[g.key] = g.load;
        }
        gpus = now;
        // A slow reading is an average, so it stands for every 2 s it covers.
        const steps = Math.max(1, Math.round(d.dt / 2));
        const lines = {}, graph = {}, hot = {};
        for (const key in seen) {
            lines[key] = (history[key] ?? []).concat(Array(Math.min(points, steps)).fill(seen[key])).slice(-points);
            graph[key] = seen[key] >= 15 ? 60 : Math.max(0, (graphFor[key] ?? 0) - d.dt);
            hot[key] = seen[key] >= (hotFor[key] >= 10 ? Config.busyLoad - 10 : Config.busyLoad) ? Math.min(20, (hotFor[key] ?? 0) + d.dt) : 0;
        }
        history = lines;
        graphFor = graph;
        hotFor = hot;
        if (d.drives) {
            const t = {};
            for (const one of d.drives)
                t[one.key] = one;
            traffic = t;
        }
        if (d.processes)
            processes = d.processes;
        if (showsShale)
            measure();
    }

    Child {
        id: sampler
        running: root.active
        stdinEnabled: true
        run: [Config.ctl, "run", "stats"]
        function sendWant() {
            if (running)
                write(root.want + "\n");
        }
        onStarted: {
            // The time in between is unknown: start the lines again.
            root.history = {};
            root.hotFor = {};
            sendWant();
        }
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.take(JSON.parse(line));
                } catch (e) {
                    console.warn("stats:", e);
                }
            }
        }
    }
}
