import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services

// What each mode of the launcher finds. A hit: { name, note, more, icon | mark | glyph, run }.
Item {
    id: root
    property string query: ""
    readonly property var known: ({
            windows: ["@", "windows"],
            run: [">", "run"],
            calc: ["=", "sums"],
            symbols: [":", "symbols"],
            keys: ["?", "keys"],
            clipboard: ["#", "clipboard"],
            shell: ["!", "shell"]
        })
    // A mode that is off is not in the line, and its sign is plain text.
    readonly property var modes: Config.launcherModes.map(name => known[name])
    readonly property string mode: query && modes.some(m => m[0] === query[0]) ? query[0] : ""
    readonly property string words: (mode ? query.slice(1) : query).trim()
    readonly property string lower: words.toLowerCase()
    // A list that is still being read is not an empty one.
    readonly property bool busy: clipList.running || Keybinds.busy

    function matches(text) {
        const hay = text.toLowerCase();
        return lower.split(/\s+/).every(w => hay.includes(w));
    }
    function sh(script, ...args) {
        Quickshell.execDetached(["sh", "-c", script, "sh", ...args]);
    }
    function apps() {
        const counts = Store.launchCounts, hits = [];
        for (const a of DesktopEntries.applications.values) {
            if (a.noDisplay || words && !matches(`${a.name} ${a.genericName} ${a.keywords.join(" ")} ${a.id}`))
                continue;
            const name = a.name.toLowerCase(), at = words ? name.indexOf(lower) : -1;
            // How well the name fits, and how much the app is used, up to nearly as much: a well used app
            // wins from a name that fits a little better, not from the exact name.
            const fit = at < 0 ? 0 : name === lower ? 8 : at === 0 ? 4 : name[at - 1] === " " ? 3.5 : 2.5;
            const used = Math.log2(1 + (counts[a.id] || 0));
            hits.push([words ? fit + Math.min(3.5, used / 1.5) : used, a]);
        }
        return hits.sort((a, b) => b[0] - a[0] || a[1].name.localeCompare(b[1].name)).map(([, a]) => ({
                    name: a.name,
                    note: a.genericName,
                    more: a.comment || a.genericName,
                    icon: a.icon,
                    run: () => {
                        Store.recordLaunch(a.id);
                        if (a.runInTerminal)
                            Quickshell.execDetached([Config.terminal, "-e", ...a.command]);
                        else
                            a.execute();
                    }
                }));
    }
    function windows() {
        return ToplevelManager.toplevels.values.filter(t => !words || matches(`${t.title} ${t.appId}`)).map(t => {
            const entry = DesktopEntries.heuristicLookup(t.appId);
            return {
                name: t.title || t.appId,
                note: entry?.name ?? t.appId,
                // What enter does; a long title in full, as the sheet cuts it.
                more: t.title.length > 60 ? t.title : `go to this ${entry?.name ?? t.appId} window`,
                icon: entry?.icon ?? "",
                run: () => t.activate()
            };
        });
    }
    function signs() {
        const hits = [];
        for (const [sign, name] of symbols) {
            if (!words || matches(name))
                hits.push({
                    name,
                    note: "",
                    more: name,
                    glyph: sign,
                    // Into the window below, once the launcher is gone.
                    run: () => sh('sleep 0.3; wtype -- "$1"', sign)
                });
        }
        return hits;
    }
    function actions() {
        const open = panel => () => ShellState.open(panel);
        const settings = tab => () => {
                ShellState.settingsTab = tab;
                ShellState.open("settings");
            };
        // Once the launcher is gone, so it is not in the frozen picture.
        const shot = mode => () => sh('sleep 0.3; exec "$1" screenshot "$2"', Config.ctl, mode);
        const now = on => on ? "on" : "off";
        const all = [["General settings", "settings", "settings", settings(0)], ["Appearance", "settings", "image", settings(1)], ["Displays", "settings", "monitor", settings(2)], ["Bar modules", "settings", "maximize", settings(3)], ["Keybindings", "settings", "keyboard", settings(4)], ["Lock settings", "settings", "lock", settings(5)], ["Wallpapers", "desktop", "image", open("wallpapers")], ["Desktop widgets", "desktop", "grid", open("widgets")], ["Screenshot a region", "capture", "camera", shot("region")], ["Screenshot a window", "capture", "camera", shot("window")], ["Screenshot the screen", "capture", "camera", shot("full")], ["Pick a colour", "capture", "camera", shot("pick")], ["Record the screen", "capture", "record", shot("record")], ["Night light", now(Config.nightLight), "moon", () => Config.nightLight = !Config.nightLight], ["Keep awake", now(ShellState.caffeine), "coffee", () => ShellState.caffeine = !ShellState.caffeine], ["Do not disturb", now(Config.doNotDisturb), "bell-off", () => Config.doNotDisturb = !Config.doNotDisturb], ["Dashboard", "panel", "grid", open("dashboard")], ["Notifications", "panel", "bell", open("notifications")], ["Network", "controls", "wifi", open("wifi")], ["Sound", "controls", "volume", open("audio")], ["Bluetooth", "controls", "bluetooth", open("bluetooth")], ["All keys", "panel", "keyboard", open("keys")], ["Dark or light", Config.mode, "sun", () => Config.mode = Config.mode === "light" ? "dark" : "light"], ["On-screen keyboard", now(Extras.keyboard), "keyboard", () => Extras.keyboard = !Extras.keyboard], ["Lock the screen", "session", "lock", () => Session.lock()], ["Session", "power", "power", open("session")]];
        return all.filter(a => !words || matches(a[0] + " " + a[1])).map(a => ({
                    name: a[0],
                    note: a[1],
                    more: a[1],
                    mark: a[2],
                    run: a[3]
                }));
    }
    readonly property var results: {
        switch (mode) {
        case "@":
            return windows();
        case ">":
            return words ? [
                {
                    // The command itself stands where it was typed.
                    name: "",
                    more: "run",
                    mark: "terminal",
                    run: () => sh(words)
                }
            ] : [];
        case "=":
            return sum && words ? [
                {
                    name: sum,
                    more: "copy",
                    mark: "calculator",
                    run: () => Quickshell.execDetached(["wl-copy", "--", sum])
                }
            ] : [];
        case ":":
            return signs();
        case "?":
            return Keybinds.binds.filter(b => !words || matches(`${b.keys} ${b.label} ${b.command}`)).map(b => ({
                        name: b.label,
                        note: b.keys,
                        // The search for latticectl in front of a command says nothing.
                        more: b.command.replace(/^\/bin\/sh -c\s*/, "").replace(/^"\$\(command -v (\w+)[^)]*\)"/, "$1"),
                        mark: "keyboard",
                        run: () => sh(b.command)
                    }));
        case "#":
            return clips.filter(l => !words || matches(l)).map(l => {
                const id = l.split("\t")[0], picture = l.match(/\[\[ binary data .* (\d+)x(\d+) \]\]/);
                return {
                    name: picture ? `picture, ${picture[1]} × ${picture[2]}` : l.replace(/^\d+\t/, ""),
                    mark: picture ? "image" : "clipboard",
                    more: picture ? "a picture you copied" : l.replace(/^\d+\t/, ""),
                    clip: picture ? id : "",
                    run: () => sh('printf "%s" "$1" | cliphist decode | wl-copy', l)
                };
            });
        case "!":
            return actions();
        }
        return apps();
    }

    onModeChanged: {
        if (mode === "#")
            clipList.running = true;
        if (mode === "?")
            Keybinds.refresh();
    }
    onWordsChanged: if (mode === "=")
        wait.restart()

    property string sum: ""
    Timer {
        id: wait
        interval: 120
        onTriggered: {
            qalc.running = false;
            qalc.command = ["qalc", "-t", root.words];
            qalc.running = root.words !== "";
        }
    }
    Process {
        id: qalc
        stdout: StdioCollector {
            onStreamFinished: root.sum = text.trim()
        }
    }
    property var clips: []
    // False without cliphist.
    property bool keeps: true
    Process {
        id: clipList
        command: ["sh", "-c", "command -v cliphist >/dev/null || exit 9; cliphist list"]
        onExited: code => root.keeps = code !== 9
        stdout: StdioCollector {
            onStreamFinished: root.clips = text.split("\n").filter(l => l)
        }
    }
    // Copied pictures are unpacked for the time the launcher is open (components/Mark.qml).
    Component.onDestruction: if (clips.length)
        sh('rm -rf "$XDG_RUNTIME_DIR/lattice-clips"')

    // [[sign, name], ...], made by scripts/gen-symbols.py; read when they are asked for.
    property var symbols: []
    FileView {
        path: root.mode === ":" ? Qt.resolvedUrl("../data/symbols.json").toString().replace("file://", "") : ""
        onLoaded: root.symbols = JSON.parse(text())
    }
}
