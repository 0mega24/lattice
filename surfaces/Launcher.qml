pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// One field, many sources. The first character picks the source:
// apps (none), @ windows, > run, = calc, : symbols, ? keys, # clipboard,
// ! shell actions (every surface and setting, from the keyboard).
// Config.launcherModes turns modes on and off; an off mode's prefix is plain text.
// Enter runs the selected row, alt+1..9 runs a row directly. The pane on the
// right shows what enter will do.
Item {
    id: root
    readonly property var prefixes: ({
            windows: "@",
            run: ">",
            calc: "=",
            symbols: ":",
            keys: "?",
            clipboard: "#",
            shell: "!"
        })
    readonly property var modes: Config.launcherModes.map(n => [prefixes[n], n])
    readonly property string query: field.text
    readonly property string prefix: modes.some(m => m[0] === query[0]) ? query[0] : ""
    readonly property string term: (prefix ? query.slice(1) : query).trim()
    readonly property string termLower: term.toLowerCase()
    property int current: 0
    readonly property int maxRows: Config.launcherRows

    implicitWidth: Theme.panelWide
    // What enter does, per mode, for the preview pane.
    readonly property var verbs: ({
            "": "open",
            "@": "go there",
            ">": "run",
            "=": "copy",
            ":": "type",
            "?": "run",
            "#": "copy",
            "!": "do it"
        })
    readonly property var selectedResult: results[current] ?? null
    readonly property string latticectl: Qt.resolvedUrl("../bin/latticectl").toString().replace("file://", "")
    implicitHeight: panel.implicitHeight

    // Each result: { label, value, icon | image, run() }.
    readonly property var results: {
        switch (prefix) {
        case "@":
            return windowResults();
        case ">":
            return term ? [
                {
                    label: term,
                    value: "sh -c",
                    icon: "terminal",
                    run: () => Quickshell.execDetached(["sh", "-c", term])
                }
            ] : [];
        case "=":
            return calcResult ? [
                {
                    label: calcResult,
                    value: "enter copies",
                    icon: "calculator",
                    run: () => Quickshell.execDetached(["wl-copy", "--", calcResult.replace(/^.*= /, "")])
                }
            ] : [];
        case ":":
            return symbolResults();
        case "?":
            return keyResults();
        case "#":
            return clipResults();
        case "!":
            return actionResults();
        default:
            return appResults();
        }
    }
    onResultsChanged: current = 0

    function matches(text) {
        const hay = text.toLowerCase();
        return termLower.split(/\s+/).every(t => hay.includes(t));
    }
    function appResults() {
        const counts = Store.launchCounts;
        const scored = [];
        for (const app of DesktopEntries.applications.values) {
            if (app.noDisplay)
                continue;
            const name = app.name.toLowerCase();
            if (term && !matches(`${app.name} ${app.genericName} ${app.keywords.join(" ")} ${app.id}`))
                continue;
            // How well the name fits, and how much the app is used, up to nearly as much: a well used
            // app wins from a name that fits a little better, not from the exact name.
            const at = term ? name.indexOf(termLower) : -1;
            const fit = at < 0 ? 0 : name === termLower ? 8 : at === 0 ? 4 : name[at - 1] === " " ? 3.5 : 2.5;
            const used = Math.log2(1 + (counts[app.id] || 0));
            const score = term ? fit + Math.min(3.5, used / 1.5) : used;
            scored.push({
                app,
                score
            });
        }
        scored.sort((a, b) => b.score - a.score || a.app.name.localeCompare(b.app.name));
        return scored.slice(0, 40).map(({
                app
            }) => ({
                    label: app.name,
                    value: app.genericName || "",
                    detail: app.comment || "",
                    // Shown when the icon theme has neither the app's icon nor a general one.
                    icon: "app-window",
                    image: root.iconFor(app.icon),
                    run: () => {
                        Store.recordLaunch(app.id);
                        if (app.runInTerminal)
                            Quickshell.execDetached([Config.terminal, "-e", ...app.command]);
                        else
                            app.execute();
                    }
                }));
    }
    // Shell actions: [label, where, icon, run]. Settings sections open the
    // settings window on that section.
    function actionResults() {
        const settings = i => () => {
                ShellState.settingsTab = i;
                ShellState.open("settings");
            };
        // After the launcher has gone, so it is not in the frozen frame.
        const capture = mode => () => Quickshell.execDetached(["sh", "-c", 'sleep 0.25; exec "$1" screenshot "$2"', "sh", latticectl, mode]);
        const all = [["General settings", "settings", "settings", settings(0)], ["Appearance", "settings", "image", settings(1)], ["Displays", "settings", "monitor", settings(2)], ["Bar modules", "settings", "maximize", settings(3)], ["Keybindings", "settings", "keyboard", settings(4)], ["Lock settings", "settings", "lock", settings(5)], ["Wallpapers", "desktop", "image", () => ShellState.open("wallpapers")], ["Desktop widgets", "desktop", "grid", () => ShellState.open("widgets")], ["Screenshot a region", "capture", "camera", capture("region")], ["Screenshot a window", "capture", "camera", capture("window")], ["Screenshot the screen", "capture", "camera", capture("full")], ["Pick a colour", "capture", "camera", capture("pick")], ["Record the screen", "capture", "record", capture("record")], ["Night light", Config.nightLight ? "on" : "off", "moon", () => Config.nightLight = !Config.nightLight], ["Keep awake", ShellState.caffeine ? "on" : "off", "coffee", () => ShellState.caffeine = !ShellState.caffeine], ["Do not disturb", Config.doNotDisturb ? "on" : "off", "bell-off", () => Config.doNotDisturb = !Config.doNotDisturb], ["Dashboard", "panel", "grid", () => ShellState.open("dashboard")], ["Notifications", "panel", "bell", () => ShellState.open("notifications")], ["Network", "controls", "wifi", () => ShellState.open("wifi")], ["Sound", "controls", "volume", () => ShellState.open("audio")], ["Bluetooth", "controls", "bluetooth", () => ShellState.open("bluetooth")], ["Lock the screen", "session", "lock", () => Session.lock()], ["Session", "power", "power", () => ShellState.open("session")]];
        return all.filter(a => !term || matches(a[0] + " " + a[1])).map(a => ({
                    label: a[0],
                    value: a[1],
                    icon: a[2],
                    run: a[3]
                }));
    }
    function iconFor(name) {
        return (name && Quickshell.iconPath(name, true)) || Quickshell.iconPath("application-x-executable", true);
    }
    function windowResults() {
        return ToplevelManager.toplevels.values.filter(t => !term || matches(`${t.title} ${t.appId}`)).map(t => {
            const entry = DesktopEntries.heuristicLookup(t.appId);
            return {
                label: t.title || t.appId,
                value: entry?.name ?? t.appId,
                icon: "app-window",
                image: root.iconFor(entry?.icon ?? ""),
                run: () => t.activate()
            };
        });
    }
    function symbolResults() {
        if (!term)
            return [];
        const out = [];
        for (const [ch, name] of symbols) {
            if (matches(name))
                out.push({
                    label: `${ch}   ${name}`,
                    value: "enter types",
                    run: () => typeText(ch)
                });
            if (out.length >= 40)
                break;
        }
        return out;
    }
    function keyResults() {
        return Keybinds.binds.filter(b => !term || matches(`${b.keys} ${b.label} ${b.group}`)).map(b => ({
                    label: b.label,
                    value: b.keys,
                    icon: "keyboard",
                    run: () => Quickshell.execDetached(["sh", "-c", b.command])
                }));
    }
    function clipResults() {
        if (!clipAvailable)
            return [
                {
                    label: "Install cliphist for clipboard history",
                    value: "",
                    icon: "clipboard",
                    run: () => {}
                }
            ];
        return clipLines.filter(l => !term || matches(l)).slice(0, 40).map(line => ({
                    label: line.replace(/^\d+\t/, ""),
                    value: "",
                    icon: "clipboard",
                    run: () => Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", line])
                }));
    }
    // The launcher holds the keyboard, so type into the window under it after it closes.
    function typeText(text) {
        Quickshell.execDetached(["sh", "-c", 'sleep 0.2; wtype -- "$1"', "sh", text]);
    }

    function run(i) {
        const r = results[i];
        if (!r)
            return;
        ShellState.close();
        r.run();
    }
    function handleKey(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_J || event.key === Qt.Key_N))) {
            current = Math.min(results.length - 1, current + 1);
            return true;
        }
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_K || event.key === Qt.Key_P))) {
            current = Math.max(0, current - 1);
            return true;
        }
        if (event.modifiers & Qt.AltModifier && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            run(event.key - Qt.Key_1);
            return true;
        }
        // Backspace in an empty field must not go back a panel.
        return event.key === Qt.Key_Backspace;
    }

    // calc
    property string calcResult: ""
    onTermChanged: if (prefix === "=")
        calcDelay.restart()
    onPrefixChanged: {
        if (prefix === "#")
            clipProc.running = true;
        if (prefix === "?")
            Keybinds.refresh();
    }
    Timer {
        id: calcDelay
        interval: 120
        onTriggered: {
            calcProc.running = false;
            if (!root.term) {
                root.calcResult = "";
                return;
            }
            calcProc.command = ["qalc", "-t", root.term];
            calcProc.running = true;
        }
    }
    Process {
        id: calcProc
        stdout: StdioCollector {
            onStreamFinished: root.calcResult = text.trim() ? `${root.term} = ${text.trim()}` : ""
        }
    }

    // symbols (data/symbols.json: [[char, name], ...], made by scripts/gen-symbols.py)
    property var symbols: []
    FileView {
        path: Qt.resolvedUrl("../data/symbols.json").toString().replace("file://", "")
        onLoaded: root.symbols = JSON.parse(text())
    }

    // clipboard
    property bool clipAvailable: false
    property var clipLines: []
    Process {
        id: clipProc
        command: ["sh", "-c", "command -v cliphist >/dev/null && cliphist list"]
        stdout: StdioCollector {
            onStreamFinished: root.clipLines = text.split("\n").filter(l => l)
        }
        onExited: code => root.clipAvailable = code === 0
    }

    // IPC sets the query after open(), so after this panel exists.
    Connections {
        target: ShellState
        function onLauncherQueryChanged() {
            field.text = ShellState.launcherQuery;
        }
    }
    Component.onCompleted: {
        field.text = ShellState.launcherQuery;
        Qt.callLater(field.focusInput);
    }

    Panel {
        id: panel
        width: root.width
        title: root.prefix ? root.modes.find(m => m[0] === root.prefix)[1] : "launch"
        crumb: "lattice"
        shortcut: "super d"
        keys: root.prefix ? [["↵", "run"], ["alt 1-9", "pick"], ["⌫", "all"]] : root.modes
        Field {
            id: field
            Layout.fillWidth: true
            placeholder: "search apps, or start with @ > = : ? # !"
            onAccepted: root.run(root.current)
            altKeys: event => root.handleKey(event)
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Theme.mini
            spacing: Theme.gap
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 0
                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: Math.min(count, root.maxRows) * (Theme.rowHeight + Theme.mini)
                    visible: count > 0
                    clip: true
                    spacing: Theme.mini
                    model: root.results
                    currentIndex: root.current
                    highlightMoveDuration: 0
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Entry {
                        required property var modelData
                        required property int index
                        width: list.width
                        key: index < 9 ? "alt " + (index + 1) : ""
                        label: modelData.label
                        value: modelData.value ?? ""
                        icon: modelData.icon ?? ""
                        image: modelData.image ?? ""
                        iconRoom: 20
                        selected: index === root.current
                        onActivated: root.run(index)
                    }
                }
                Label {
                    visible: list.count === 0
                    Layout.fillWidth: true
                    Layout.margins: Theme.gap
                    text: root.prefix === "=" ? "type an expression" : root.prefix === ">" ? "type a command" : root.prefix === ":" ? "type a symbol name" : "no match"
                    color: Colors.faint
                    mono: true
                    font.pixelSize: Theme.textSmall
                }
            }
            // What enter will do with the selected row.
            Rectangle {
                Layout.preferredWidth: 240
                Layout.fillHeight: true
                // Room for an icon, a name and two lines, so one result and the next look the same.
                Layout.minimumHeight: Math.max(192, about.implicitHeight + 2 * Theme.pad)
                visible: root.selectedResult !== null
                radius: Theme.radiusRow
                color: Colors.layer2
                ColumnLayout {
                    id: about
                    anchors.fill: parent
                    anchors.margins: Theme.pad
                    spacing: Theme.gap
                    AppIcon {
                        visible: (root.selectedResult?.image ?? "") !== ""
                        source: root.selectedResult?.image ?? ""
                        size: 48
                    }
                    Icon {
                        visible: (root.selectedResult?.image ?? "") === "" && (root.selectedResult?.icon ?? "") !== ""
                        name: root.selectedResult?.icon ?? ""
                        size: 32
                        color: Colors.accent
                    }
                    Label {
                        Layout.fillWidth: true
                        text: root.selectedResult?.label ?? ""
                        font.pixelSize: Theme.textLarge
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: root.selectedResult?.detail || root.selectedResult?.value || ""
                        color: Colors.dim
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                    }
                    Item {
                        Layout.fillHeight: true
                    }
                    Row {
                        spacing: 8
                        KeyChip {
                            key: "↵"
                        }
                        Label {
                            text: root.verbs[root.prefix] ?? "open"
                            mono: true
                            font.pixelSize: Theme.textSmall
                            color: Colors.dim
                            height: 18
                        }
                    }
                }
            }
        }
    }
}
