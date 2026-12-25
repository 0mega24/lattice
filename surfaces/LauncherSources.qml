import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import "../services/labels.js" as Labels

// What each mode of the launcher finds. A hit: { name, note, more, icon | mark | glyph, run }, and when it has them: `open`, what a shortcut
// on the desktop would open; `acts()`, more hits for what else can be done with it; `keep()`, for ctrl d; `badge`, a sign that says
// it is kept or added; `stays`, when the launcher stays open after it.
Item {
    id: root
    property string query: ""
    readonly property var known: ({
            windows: ["@", Tr.t("mode.windows")],
            run: [">", Tr.t("mode.run")],
            calc: ["=", Tr.t("mode.calc")],
            symbols: [":", Tr.t("mode.symbols")],
            keys: ["?", Tr.t("mode.keys")],
            clipboard: ["#", Tr.t("mode.clipboard")],
            shell: ["!", Tr.t("mode.shell")],
            remind: ["+", Tr.t("mode.remind")]
        })
    // What it picks apps for (ShellState.launcherFor); kept while the launcher fades.
    property string goal: ShellState.launcherFor
    Connections {
        target: ShellState
        function onPanelChanged() {
            if (ShellState.panel === "launcher")
                root.goal = ShellState.launcherFor;
        }
    }
    Component.onCompleted: goal = ShellState.launcherFor
    // The hit whose actions are the list now.
    property var acting: null
    readonly property string title: acting ? acting.name : goal === "desktop" ? Tr.t("launcher.toDesktop") : goal === "dock" ? Tr.t("launcher.toDock") : ""

    // Modes of plugins (plugins/README.md), "plugin:<name>" in the list.
    Instantiator {
        id: plugged
        model: Config.launcherModes.filter(n => n.startsWith("plugin:"))
        delegate: Loader {
            id: one
            required property string modelData
            readonly property bool on: item !== null && root.mode === item.sign
            source: Plugins.url(modelData, "Launcher")
            Binding {
                target: one.item
                property: "words"
                value: one.on ? root.words : ""
                when: one.item !== null
            }
        }
        onObjectAdded: root.plugs = Array.from({
            length: count
        }, (_, i) => objectAt(i))
        onObjectRemoved: root.plugs = []
    }
    property var plugs: []
    function pluginOf(name) {
        const item = plugs.find(l => l?.modelData === name)?.item;
        return item ? [item.sign, item.label] : null;
    }
    readonly property var plugin: plugs.find(l => l?.on)?.item ?? null
    // A mode that is off is not in the line, and its sign is plain text.
    readonly property var modes: Config.launcherModes.map(name => known[name] ?? pluginOf(name)).filter(m => m)
    readonly property string mode: !title && query && modes.some(m => m[0] === query[0]) ? query[0] : ""
    readonly property string words: (mode ? query.slice(1) : query).trim()
    readonly property string lower: words.toLowerCase()
    // A list that is still being read is not an empty one.
    readonly property bool busy: clipList.running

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
                    open: a.id,
                    acts: () => appActs(a),
                    run: () => {
                        Store.recordLaunch(a.id);
                        if (a.runInTerminal)
                            Quickshell.execDetached([Config.terminal, "-e", ...a.command]);
                        else
                            a.execute();
                    }
                }));
    }
    // What else there is for an app: its own actions, the dock and the desktop.
    function appActs(a) {
        // The line has the name of the app.
        const start = (name, run) => ({
                    name,
                    mark: "app-window",
                    run: () => {
                        Store.recordLaunch(a.id);
                        run();
                    }
                });
        const docked = DockApps.has(a.id), there = Shortcuts.has(a.id);
        // Many programs bring a "new window" of their own.
        return [...(a.actions.some(e => /^new-?window$/i.test(e.id)) ? [] : [start(Tr.t("shot.open"), () => a.execute())]), ...a.actions.map(e => start(e.name, () => e.execute())),
            {
                name: docked ? Tr.t("dock.unpin") : Tr.t("dock.pin"),
                mark: docked ? "pin-off" : "pin",
                stays: true,
                run: () => {
                    DockApps.toggle(a.id);
                    // A pin says nothing while there is no dock.
                    if (!docked && !Config.fixed.includes("dock"))
                        Config.dock = true;
                }
            },
            {
                name: there ? Tr.t("launcher.offDesktop") : Tr.t("launcher.toDesktop"),
                mark: there ? "x" : "plus",
                stays: true,
                run: () => Shortcuts.toggle(a.id, ShellState.focusedScreen ?? Widgets.screens[0])
            }
        ];
    }
    // Apps to choose for the dock or the desktop, where enter adds one or takes it away; for the desktop a typed place, link or command too.
    function picks() {
        const dock = goal === "dock", has = id => dock ? DockApps.has(id) : Shortcuts.has(id);
        const toggle = id => dock ? DockApps.toggle(id) : Shortcuts.toggle(id, ShellState.screen ?? ShellState.focusedScreen ?? Widgets.screens[0]);
        const all = apps().map(h => Object.assign(h, {
                badge: has(h.open) ? "check" : "",
                stays: true,
                acts: null,
                run: () => toggle(h.open)
            }));
        const typed = !dock && /^([~/>]|[a-z][a-z0-9+.-]*:)/i.test(words) ? Shortcuts.read(words) : null;
        return (typed ? [Object.assign(typed, {
                    more: words,
                    badge: has(words) ? "check" : "",
                    stays: true,
                    run: () => toggle(words)
                })] : []).concat(all);
    }
    function windows() {
        // A window in the scratchpad takes no focus by its id.
        return Object.values(Shale.windows).filter(w => w.state !== "scratchpad" && (!words || matches(`${w.title} ${w.app_id}`))).map(w => {
            const entry = Spaces.entryOf(w.app_id), app = entry?.name ?? w.app_id, title = Labels.bare(Shale.titleOf(w), app);
            return {
                name: title || app,
                note: app,
                more: title ? Tr.t("launcher.goTo", {
                    name: app
                }) : "",
                icon: entry?.icon ?? "",
                run: () => Shale.focusWindow(w.id),
                acts: () => [
                        {
                            name: Tr.t("launcher.goHere"),
                            mark: "app-window",
                            run: () => Shale.focusWindow(w.id)
                        },
                        {
                            name: Tr.t("dock.close"),
                            mark: "x",
                            stays: true,
                            run: () => Shale.run(["node", String(w.id), "-c"])
                        }
                    ]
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
        const now = on => on ? Tr.t("state.on") : Tr.t("state.off");
        const states = ["state.on", "state.off", "mode.light", "mode.dark"].map(k => Tr.t(k));
        const all = [[Tr.t("action.general"), Tr.t("group.settings"), "settings", settings(0)], [Tr.t("action.appearance"), Tr.t("group.settings"), "image", settings(1)], [Tr.t("action.displays"), Tr.t("group.settings"), "monitor", settings(2)], [Tr.t("action.bar"), Tr.t("group.settings"), "maximize", settings(3)], [Tr.t("action.keys"), Tr.t("group.settings"), "keyboard", settings(4)], [Tr.t("action.lockSettings"), Tr.t("group.settings"), "lock", settings(5)], [Tr.t("action.wallpaper"), Tr.t("group.desktop"), "image", open("wallpapers")], [Tr.t("action.widgets"), Tr.t("group.desktop"), "grid", open("widgets")], [Tr.t("action.shotRegion"), Tr.t("group.capture"), "camera", shot("region")], [Tr.t("action.shotWindow"), Tr.t("group.capture"), "camera", shot("window")], [Tr.t("action.shotScreen"), Tr.t("group.capture"), "camera", shot("full")], [Tr.t("action.pick"), Tr.t("group.capture"), "camera", shot("pick")], [Tr.t("action.record"), Tr.t("group.capture"), "record", shot("record")], [Tr.t("switch.night"), now(Config.nightLight), "moon", () => Config.nightLight = !Config.nightLight], [Tr.t("switch.awake"), now(ShellState.caffeine), "coffee", () => ShellState.caffeine = !ShellState.caffeine], [Tr.t("switch.quiet"), now(Config.doNotDisturb), "bell-off", () => Config.doNotDisturb = !Config.doNotDisturb], [Tr.t("action.dashboard"), Tr.t("group.panel"), "grid", open("dashboard")], [Tr.t("action.notifications"), Tr.t("group.panel"), "bell", open("notifications")], [Tr.t("action.network"), Tr.t("group.controls"), "wifi", open("wifi")], [Tr.t("action.sound"), Tr.t("group.controls"), "volume", open("audio")], [Tr.t("action.bluetooth"), Tr.t("group.controls"), "bluetooth", open("bluetooth")], [Tr.t("action.mode"), Config.mode === "light" ? Tr.t("mode.light") : Tr.t("mode.dark"), "sun", () => Config.mode = Config.mode === "light" ? "dark" : "light"], [Tr.t("switch.keyboard"), now(Extras.keyboard), "keyboard", () => Extras.keyboard = !Extras.keyboard], [Tr.t("action.lock"), Tr.t("group.session"), "lock", () => Session.lock()], [Tr.t("action.session"), Tr.t("group.power"), "power", open("session")]];
        return all.filter(a => !words || matches(a[0] + " " + a[1])).map(a => ({
                    name: a[0],
                    note: a[1],
                    // Whether it is on; the name of its group says nothing new.
                    more: states.includes(a[1]) ? a[1] : "",
                    mark: a[2],
                    run: a[3]
                }));
    }
    // The typed one, and what there is: enter does it.
    function reminders() {
        const r = words ? Agenda.read(words, 0) : null, told = r?.at ? `${Tr.date(new Date(r.at), Tr.t("date.long"))}, ${Qt.formatTime(new Date(r.at), Config.use24Hour ? "HH:mm" : "h:mm ap")}` : Tr.t("agenda.note");
        const fresh = r?.text ? [
            {
                name: r.text,
                note: told,
                more: r.every ? `${told}, ${Tr.t("agenda.every." + r.every)}` : told,
                mark: "plus",
                run: () => Agenda.add(words, 0)
            }
        ] : [];
        return fresh.concat(Agenda.next.filter(n => !words || matches(n.text)).map(n => ({
                    name: n.text,
                    note: Agenda.when(n),
                    more: Agenda.when(n) + ", " + (n.kind === "event" ? Tr.t("agenda.calendar") : Tr.t("agenda.doIt")),
                    mark: n.kind === "event" ? "calendar" : n.every ? "rotate" : "bell",
                    run: () => {
                        if (n.kind !== "event")
                            Agenda.done(n.id);
                    }
                })));
    }
    // Copied things: the kept ones first, then the history.
    function copies() {
        const act = (name, mark, run, stays) => ({
                    name,
                    mark,
                    run,
                    stays
                });
        const own = kept.filter(k => !words || matches(k.name)).map(k => {
            const picture = k.file.endsWith(".img"), copy = () => sh('wl-copy < "$1"', k.file), drop = () => clipDo('rm -f -- "$1"', k.file);
            return {
                name: picture ? Tr.t("launcher.picture") : k.name,
                more: sure === k.file ? Tr.t("launcher.sure") : picture ? Tr.t("launcher.imageMore") : "",
                icon: picture ? k.file : "",
                picture: picture ? k.file : "",
                mark: "clipboard",
                badge: "pin",
                run: copy,
                // It is nowhere else: a second press.
                keep: () => sure === k.file ? drop() : sure = k.file,
                acts: () => [act(Tr.t("launcher.copyIt"), "clipboard", copy), act(Tr.t("launcher.unkeep"), "pin-off", drop, true)]
            };
        });
        // What is kept is not there twice.
        const twice = l => kept.some(k => k.name && k.name === l.replace(/^\d+\t/, "").trim());
        return own.concat(clips.filter(l => (!words || matches(l)) && !twice(l)).map(l => {
            const id = l.split("\t")[0], picture = l.match(/\[\[ binary data .* (\d+)x(\d+) \]\]/), name = l.replace(/^\d+\t/, "");
            const copy = () => sh('printf "%s" "$1" | cliphist decode | wl-copy', l);
            // Only the user can read what is kept.
            const keep = () => clipDo('umask 077; mkdir -p "$2" && f="$2/$(date +%s%N)" && printf "%s" "$1" | cliphist decode > "$f.part" && mv "$f.part" "$f.$3"', l, keptDir, picture ? "img" : "txt");
            return {
                name: picture ? Tr.t("launcher.image", {
                    w: picture[1],
                    h: picture[2]
                }) : name,
                mark: picture ? "image" : "clipboard",
                clip: picture ? id : "",
                run: copy,
                keep,
                acts: () => [act(Tr.t("launcher.copyIt"), "clipboard", copy), act(Tr.t("launcher.keep"), "pin", keep, true), act(Tr.t("shot.delete"), "trash", () => clipDo('printf "%s" "$1" | cliphist delete', l), true)]
            };
        }));
    }
    // The kept one that the next press on its key deletes.
    property string sure: ""
    onQueryChanged: sure = ""
    Timer {
        running: root.sure !== ""
        interval: 4000
        onTriggered: root.sure = ""
    }
    readonly property string keptDir: Store.dir + "/clips"
    function clipDo(script, ...args) {
        clipJob.exec(["sh", "-c", script, "sh", ...args]);
    }
    Process {
        id: clipJob
        onExited: root.readClips()
    }
    function readClips() {
        clipList.running = true;
        keptList.running = true;
    }
    // [{file, name}], the newest first.
    property var kept: []
    Process {
        id: keptList
        command: ["sh", "-c", 'cd "$1" 2>/dev/null || exit 0; for f in $(ls -r); do case $f in *.txt) printf "%s\\t" "$f"; head -c 400 "$f" | tr "\\n\\t\\0" "   "; echo;; *.img) printf "%s\\t\\n" "$f";; esac; done', "sh", root.keptDir]
        stdout: StdioCollector {
            onStreamFinished: root.kept = text.split("\n").filter(l => l).map(l => ({
                        file: root.keptDir + "/" + l.split("\t")[0],
                        name: l.slice(l.indexOf("\t") + 1).trim()
                    }))
        }
    }
    readonly property var results: {
        if (acting)
            return acting.acts().filter(h => !words || matches(h.name));
        if (goal)
            return picks();
        switch (mode) {
        case "@":
            return windows();
        case ">":
            return words ? [
                {
                    // The command itself stands where it was typed.
                    name: "",
                    more: Tr.t("launcher.run"),
                    mark: "terminal",
                    open: ">" + words,
                    // A name that is no program is told; what a program says is its own.
                    run: () => sh('sh -c "$1"; case $? in 126|127) notify-send -a Lattice -- "$2" "$1";; esac', words, Tr.t("launcher.notRun"))
                }
            ] : [];
        case "=":
            return sum && words ? [
                {
                    name: sum,
                    more: Tr.t("launcher.copy"),
                    mark: "calculator",
                    run: () => Quickshell.execDetached(["wl-copy", "--", sum])
                }
            ] : [];
        case ":":
            return signs();
        case "?":
            return Keybinds.joined.filter(b => !words || matches(`${b.keys} ${b.others.join(" ")} ${b.label} ${b.command}`)).map(b => ({
                        name: b.label,
                        note: b.keys,
                        // The search for latticectl in front of a command says nothing.
                        more: b.others.concat(b.command === b.label ? [] : [b.command.replace(/^\/bin\/sh -c\s*/, "").replace(/^"\$\(command -v (\w+)[^)]*\)"/, "$1")]).join(", "),
                        mark: "keyboard",
                        run: () => sh(b.command)
                    }));
        case "#":
            return copies();
        case "!":
            return actions();
        case "+":
            return reminders();
        }
        return plugin ? plugin.hits ?? [] : apps();
    }

    onModeChanged: if (mode === "#")
        readClips()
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
        onLoaded: {
            root.symbols = JSON.parse(text());
            faces.running = true;
        }
    }
    // Those that no font here has would show as an empty box. Without fc-list all of them stay.
    Process {
        id: faces
        command: ["sh", "-c", "fc-list : charset | sed 's/.*charset=//' | tr ' ' '\\n' | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: {
                // The fonts share most of their ranges: joined, a few hundred are left of many thousand.
                const spans = [];
                for (const [from, to = from] of text.split("\n").filter(l => l).map(l => l.split("-").map(n => parseInt(n, 16))).sort((a, b) => a[0] - b[0])) {
                    const last = spans[spans.length - 1];
                    if (last && from <= last[1] + 1)
                        last[1] = Math.max(last[1], to);
                    else
                        spans.push([from, to]);
                }
                if (spans.length)
                    root.symbols = root.symbols.filter(([sign]) => {
                        const c = sign.codePointAt(0);
                        let low = 0;
                        for (let high = spans.length; low < high; ) {
                            const mid = (low + high) >> 1;
                            if (spans[mid][1] < c)
                                low = mid + 1;
                            else
                                high = mid;
                        }
                        return low < spans.length && spans[low][0] <= c;
                    });
            }
        }
    }
}
