pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root
    property var monitors: []
    property var outputs: []
    property string lastReport: ""
    // Raw text of the last output query / parsed monitor state. Reports
    // usually repeat the same data; replacing the arrays anyway
    // re-runs every binding on them and rebuilds the workspace buttons.
    property string lastOutputs: ""
    property string lastMonitors: ""
    readonly property string focusedOutput: {
        const focused = monitors.find(m => m.focused);
        const output = focused ? outputs.find(o => o.id === focused.id) : null;
        return output ? output.connector || output.name : "";
    }
    // Shale's primary monitor, not the focused one. Empty until the first query.
    readonly property string primaryOutput: {
        const output = outputs.find(o => o.primary && o.enabled);
        return output ? output.connector || output.name : "";
    }
    // The first screen stands in while no primary is known (before the first query, or with the
    // primary off), so there is always exactly one.
    function isPrimary(name) {
        return Quickshell.screens.length < 2 || name === (primaryOutput || Quickshell.screens[0]?.name);
    }
    function parseReport(raw) {
        const line = raw.startsWith("report ") ? raw.slice(7) : raw;
        if (!line.startsWith("W"))
            return;
        const report = line.slice(1); // keeps ":L" (layout) for monocleFor()
        if (report === lastReport)
            return;
        lastReport = report;
        rebuild();
        queryOutputs();
    }
    function rebuild() {
        // Monitor IDs can contain f/F, which are also desktop state letters.
        // Match known IDs from query -M instead of guessing where IDs end.
        const ids = outputs.map(o => o.id.slice(2)).sort((a, b) => b.length - a.length);
        if (ids.length === 0)
            return;
        const blocks = new RegExp("([Mm])(" + ids.join("|") + ")(?=[oOfFuU])([^Mm]*)", "g");
        const parsed = [];
        const found = [];
        let block;
        while ((block = blocks.exec(lastReport)) !== null)
            found.push(block);
        for (const [i, block] of found.entries()) {
            // ":LM" after a monitor's desktops: its focused desktop uses the monocle layout.
            const segment = lastReport.slice(block.index, found[i + 1]?.index ?? lastReport.length);
            const desktops = [];
            const regex = /([oOfFuU])([^oOfFuU]*)/g;
            let match;
            while ((match = regex.exec(block[3])) !== null)
                desktops.push({
                    letter: match[1],
                    name: match[2].split(":")[0]
                });
            parsed.push({
                id: "0x" + block[2],
                focused: block[1] === "M",
                monocle: /:LM/.test(segment),
                desktops
            });
        }
        const key = JSON.stringify(parsed);
        if (key !== lastMonitors) {
            lastMonitors = key;
            monitors = parsed;
        }
    }
    // Layer-shell windows are positioned inside Shale's underscan area.
    // Coordinates returned here are relative to the physical output.
    function contentFor(screen) {
        const output = outputs.find(o => o.connector === screen?.name || o.name === screen?.name);
        const full = output?.rectangle;
        const content = output?.content_rectangle;
        return content && full ? {
            x: content.x - full.x,
            y: content.y - full.y,
            width: content.width,
            height: content.height
        } : {
            x: 0,
            y: 0,
            width: screen?.width ?? 1,
            height: screen?.height ?? 1
        };
    }
    function desktopsFor(name) {
        const output = outputs.find(o => o.connector === name || o.name === name);
        const monitor = output ? monitors.find(m => m.id === output.id) : null;
        return monitor ? monitor.desktops : [];
    }
    // Monitor IDs whose shown desktop has a tiled or full-screen window. Floating
    // windows leave the desktop (and its widgets) visible around them.
    property var coveredIds: []
    function coveredFor(name) {
        const output = outputs.find(o => o.connector === name || o.name === name);
        return output ? coveredIds.includes(output.id) : false;
    }
    function monocleFor(name) {
        const output = outputs.find(o => o.connector === name || o.name === name);
        return monitors.find(m => m.id === output?.id)?.monocle ?? false;
    }
    function focus(screenName, desktop) {
        Quickshell.execDetached([Config.ctl, "run", "shalec", "desktop", screenName + "/" + desktop, "-f"]);
    }
    property Process windowQuery: Process {
        command: [Config.ctl, "run", "shalec", "query", "--windows", "--json"]
        onExited: if (root.windowsStale)
            root.queryWindows()
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const ids = [...new Set(JSON.parse(text).filter(w => w.visible && w.state !== "floating").map(w => w.monitor.id))].sort();
                    if (ids.join() !== root.coveredIds.join())
                        root.coveredIds = ids;
                } catch (e) {}
            }
        }
    }
    // A change during a query needs one more query: nothing asks again later.
    property bool windowsStale: false
    property bool outputsStale: false
    function queryWindows() {
        windowsStale = windowQuery.running;
        windowQuery.running = true;
    }
    function queryOutputs() {
        outputsStale = outputQuery.running;
        outputQuery.running = true;
    }
    // Shale's idle stage: true from the dimmed screen until the next input.
    property bool away: false
    function take(line) {
        const kind = line.slice(0, line.indexOf(" "));
        if (kind === "report") {
            parseReport(line);
            settle.restart();
        } else if (kind === "monitor_geometry" || kind === "monitor_connect" || kind === "monitor_disconnect" || kind === "monitor_primary")
            queryOutputs();
        else if (kind === "idle_state")
            away = line !== "idle_state active";
    }
    // One action in Shale can send several reports: ask once, after the last.
    property Timer settle: Timer {
        interval: 30
        onTriggered: root.queryWindows()
    }
    // Before Shale had monitor_geometry, a new mode, scale or position showed only here.
    readonly property string geometry: Quickshell.screens.map(s => [s.name, s.x, s.y, s.width, s.height, s.devicePixelRatio].join()).join(" ")
    onGeometryChanged: queryOutputs()
    // What the blur below our glass shows. Shale keeps rules it got from outside through its own reload, so those of
    // an earlier run are taken away first. The names have no such rule in the user's file: the first one wins.
    readonly property string glassRule: Config.ready ? `blur_xray=${Config.glassShows === "wallpaper" ? "true" : "auto"} blur_strength=${Config.glassBlur}` : ""
    onGlassRuleChanged: {
        if (!glassRule)
            return;
        glass.running = false;
        glass.command = glass.start.concat([Config.ctl, glassRule, "quickshell-main", "quickshell-launcher", "quickshell-dock"]);
        glass.running = true;
    }
    property Process glass: Process {
        readonly property var start: ["sh", "-c", `ctl=$1 new=$2; shift 2
            "$ctl" run shalec rule -l | while IFS=': ' read -r id name rest; do
                case "$rest" in blur_xray=true* | blur_xray=auto*) ;; *) continue ;; esac
                for own; do [ "$name" = "$own" ] && "$ctl" run shalec rule -r "$id"; done
            done
            for own; do "$ctl" run shalec rule -a "$own" $new; done`, "sh"]
        stderr: StdioCollector {
            onStreamFinished: if (text)
                console.warn("glass:", text)
        }
    }
    property Process initial: Process {
        command: [Config.ctl, "run", "shalec", "wm", "-g"]
        running: true
        stdout: SplitParser {
            onRead: line => root.parseReport(line)
        }
    }
    property Process subscription: Child {
        run: [Config.ctl, "run", "shalec", "subscribe"]
        running: true
        onStarted: {
            root.queryOutputs();
            root.queryWindows();
        }
        stdout: SplitParser {
            onRead: line => root.take(line)
        }
        onExited: retry.restart()
    }
    property Timer retry: Timer {
        interval: 5000
        onTriggered: {
            subscription.running = true;
            initial.running = true;
        }
    }
    property Process outputQuery: Process {
        command: [Config.ctl, "run", "shalec", "query", "-M", "--json"]
        onExited: if (root.outputsStale)
            root.queryOutputs()
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === root.lastOutputs)
                    return;
                try {
                    root.outputs = JSON.parse(text);
                    root.lastOutputs = text;
                    root.rebuild();
                } catch (e) {}
            }
        }
    }
}
