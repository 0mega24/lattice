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
// apps (none), @ windows, > run, = calc, : symbols, ? keys, # clipboard.
// Enter runs the selected row, alt+1..9 runs a row directly.
Item {
    id: root
    readonly property var modes: [["@", "windows"], [">", "run"], ["=", "calc"], [":", "symbols"], ["?", "keys"], ["#", "clipboard"]]
    readonly property string query: field.text
    readonly property string prefix: modes.some(m => m[0] === query[0]) ? query[0] : ""
    readonly property string term: (prefix ? query.slice(1) : query).trim()
    readonly property string termLower: term.toLowerCase()
    property int current: 0
    readonly property int maxRows: 9

    implicitWidth: Theme.panelRegular + 80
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
            const score = (term && name.startsWith(termLower) ? 100 : 0) + (term && name.includes(termLower) ? 50 : 0) + (counts[app.id] || 0);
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
    function iconFor(name) {
        return (name && Quickshell.iconPath(name, true)) || Quickshell.iconPath("application-x-executable", true);
    }
    function windowResults() {
        return ToplevelManager.toplevels.values.filter(t => !term || matches(`${t.title} ${t.appId}`)).map(t => ({
                    label: t.title || t.appId,
                    value: t.appId,
                    image: root.iconFor(DesktopEntries.heuristicLookup(t.appId)?.icon ?? ""),
                    run: () => t.activate()
                }));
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
            placeholder: "search apps, or start with @ > = : ? #"
            onAccepted: root.run(root.current)
            altKeys: event => root.handleKey(event)
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.topMargin: Theme.mini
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
}
