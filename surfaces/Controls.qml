pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

// What you change often, as one list on sheets of glass under the right end of the bar: the levels, what is connected,
// the switches. One row is chosen, by the keys or the pointer, and only that has a ground. A list opens below its own row.
Item {
    id: root
    // How far it is in, 0 to 1, and how low it may come.
    property real shown: 1
    property real most: 900
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int rowTall: Math.round(Config.controlsHeight * Config.textScale)
    readonly property real gap: Config.pieceGap
    implicitWidth: Math.round(Config.controlsWidth * Config.textScale)
    implicitHeight: stack.height

    // The open list: it stays while the panel goes away.
    property string list: ""
    function read() {
        if (["controls", "wifi", "bluetooth", "audio"].includes(ShellState.panel))
            list = ShellState.panel === "controls" ? "" : ShellState.panel;
    }
    Component.onCompleted: read()
    Connections {
        target: ShellState
        function onPanelChanged() {
            root.read();
        }
    }
    function turn(name) {
        ShellState.go(list === name ? "controls" : name);
    }

    // The rows come one after the other.
    function come(i) {
        return Math.max(0, Math.min(1, shown * 1.6 - i * 0.12));
    }

    property var chosen: null
    function targets(from) {
        const found = [];
        function walk(item) {
            for (const child of item.children) {
                if (!child.visible)
                    continue;
                if (typeof child.activate === "function")
                    found.push(child);
                else
                    walk(child);
            }
        }
        walk(from);
        return found;
    }
    // The nearest one in a direction.
    function step(dx, dy) {
        const all = targets(stack).filter(t => t.enabled);
        const place = t => t.mapToItem(stack, t.width / 2, t.height / 2);
        if (!chosen || !all.includes(chosen)) {
            // An open list is what the keys are for.
            chosen = (list ? targets(view).find(t => t.enabled) : null) ?? all[0] ?? null;
            return;
        }
        const from = place(chosen);
        let best = null, least = Infinity;
        for (const t of all) {
            const p = place(t), x = p.x - from.x, y = p.y - from.y;
            const ahead = dx ? x * dx : y * dy, aside = Math.abs(dx ? y : x);
            if (t === chosen || ahead < 4 || dx && aside > 4)
                continue;
            const far = ahead * 8 + aside;
            if (far < least) {
                least = far;
                best = t;
            }
        }
        if (best)
            chosen = best;
        view.reveal(chosen);
    }
    function handleKey(event) {
        const k = event.key, now = chosen && targets(stack).includes(chosen) ? chosen : null;
        const control = event.modifiers & Qt.ControlModifier;
        if (k === Qt.Key_Down || control && k === Qt.Key_J)
            step(0, 1);
        else if (k === Qt.Key_Up || control && k === Qt.Key_K)
            step(0, -1);
        else if (k === Qt.Key_Left || k === Qt.Key_Right || now?.adjusts && (k === Qt.Key_H || event.text === "l")) {
            const d = k === Qt.Key_Left || k === Qt.Key_H ? -1 : 1;
            now?.adjusts ? now.adjusted(d) : step(d, 0);
        } else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            const all = targets(stack).filter(t => t.enabled), d = k === Qt.Key_Tab ? 1 : -1;
            chosen = all[(all.indexOf(now) + d + all.length) % all.length];
            view.reveal(chosen);
        } else if (now && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space))
            now.activate();
        else if (now?.dismiss && event.text.toLowerCase() === "x")
            now.dismiss();
        else if (event.text === "W" && Network.status.hasWifi && !Network.busy)
            Network.run({
                action: "radio",
                enabled: !Network.status.wifi
            });
        else if (event.text === "B" && Bt.adapter)
            Bt.toggle();
        else if (event.text.length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            // The open list first: its letters may stand elsewhere too. Caps Lock turns the letters around.
            const all = targets(view).concat(targets(stack)).filter(t => t.key);
            const other = event.text === event.text.toLowerCase() ? event.text.toUpperCase() : event.text.toLowerCase();
            const hit = all.find(t => t.key === event.text) ?? all.find(t => t.key === other);
            if (!hit)
                return false;
            hit.activate();
        } else
            return false;
        return true;
    }

    Column {
        id: stack
        width: parent.width
        spacing: root.gap

        ControlSheet {
            width: parent.width
            opacity: root.come(0)
            // A recording that runs.
            ControlRow {
                visible: Recorder.recording
                panel: root
                key: "x"
                icon: "record"
                live: true
                words: "Stop"
                value: "recording for " + Recorder.format(Recorder.elapsed)
                onUsed: Recorder.stop()
            }
            ControlRow {
                panel: root
                key: "v"
                icon: Audio.muted ? "volume-x" : "volume"
                words: "Volume"
                live: !Audio.muted
                level: Audio.volume / 100
                off: Audio.muted
                onUsed: Audio.toggleMute()
                onMoved: v => Audio.setVolume(v)
            }
            ControlRow {
                panel: root
                key: "m"
                icon: Audio.micMuted ? "mic-off" : "mic"
                words: "Microphone"
                live: !Audio.micMuted
                level: Audio.micVolume / 100
                off: Audio.micMuted
                onUsed: Audio.toggleMic()
                onMoved: v => Audio.setMicVolume(v)
            }
            ControlRow {
                id: light
                visible: Brightness.available
                panel: root
                key: "g"
                icon: "sun"
                words: "Brightness"
                live: true
                level: Brightness.percent / 100
                tone: Brightness.percent < 30 ? Colors.yellow : Colors.glassBright
                onUsed: root.chosen = light
                onMoved: v => Brightness.setPercent(v)
            }
        }
        ControlSheet {
            width: parent.width
            opacity: root.come(1)
            ControlRow {
                panel: root
                key: "a"
                icon: "music"
                words: "Sound"
                live: Audio.sink !== null
                value: Audio.sink?.description ?? "no output"
                opens: true
                open: root.list === "audio"
                onUsed: root.turn("audio")
            }
            ControlSlot {
                id: soundAt
                width: parent.width
                full: root.sheetTall
                on: root.list === "audio"
            }
            ControlRow {
                panel: root
                key: "w"
                icon: Network.wired ? "plug" : Network.status.wifi ? "wifi" : "wifi-off"
                words: "Network"
                live: Network.primary !== null
                value: Network.label
                opens: true
                open: root.list === "wifi"
                onUsed: root.turn("wifi")
            }
            ControlSlot {
                id: networkAt
                width: parent.width
                full: root.sheetTall
                on: root.list === "wifi"
            }
            ControlRow {
                panel: root
                key: "b"
                icon: "bluetooth"
                words: "Bluetooth"
                live: Bt.enabled
                value: Bt.enabled ? (Bt.adapter?.devices.values.filter(d => d.connected).map(d => d.name).join(", ") || "on") : Bt.adapter ? "off" : "no adapter"
                opens: true
                open: root.list === "bluetooth"
                onUsed: root.turn("bluetooth")
            }
            ControlSlot {
                id: bluetoothAt
                width: parent.width
                full: root.sheetTall
                on: root.list === "bluetooth"
            }
            ControlRow {
                panel: root
                key: "e"
                icon: "monitor"
                words: "Displays"
                live: true
                value: Displays.outputs.filter(o => o.enabled).map(o => o.connector).join(", ")
                onUsed: root.displays()
            }
        }
        // Config.controls lists the switches by name, in order (data/settings.json).
        ControlSheet {
            visible: grid.names.length > 0
            width: parent.width
            opacity: root.come(2)
            Grid {
                id: grid
                width: parent.width
                readonly property var names: Config.controls.filter(n => root.available[n] ?? true)
                columns: names.length > 5 ? Math.ceil(names.length / 2) : Math.max(1, names.length)
                Repeater {
                    model: grid.names
                    Loader {
                        required property string modelData
                        width: grid.width / grid.columns
                        height: Math.round(root.rowTall * 1.35)
                        sourceComponent: root.switches[modelData]
                    }
                }
            }
        }
    }

    // The one open list, below the row it belongs to.
    Flickable {
        id: view
        parent: ({
                wifi: networkAt,
                bluetooth: bluetoothAt
            })[root.last] ?? soundAt
        anchors.fill: parent
        contentHeight: loader.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        function reveal(item) {
            if (!item || !root.targets(contentItem).includes(item))
                return;
            const y = item.mapToItem(contentItem, 0, 0).y;
            contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), Math.max(y + item.height - height, Math.min(contentY, y))));
        }
        Loader {
            id: loader
            width: view.width
            sourceComponent: ({
                    wifi: networkC,
                    bluetooth: bluetoothC,
                    audio: soundC
                })[root.last] ?? null
        }
    }
    // What the list shows, also while it closes.
    property string last: ""
    onListChanged: {
        chosen = null;
        view.contentY = 0;
        if (list)
            last = list;
    }
    // Half a row at its end says that there is more. All it may take is the rest of the screen.
    readonly property real partTall: Math.round(rowTall * 0.86)
    readonly property real sheetTall: Math.min(loader.height, 8.5 * partTall, Math.max(3 * partTall, most - rested))
    // The height of all but the open list: six rows, those that come and go, the switches and three sheets.
    readonly property real rested: (6 + (Recorder.recording ? 1 : 0) + (Brightness.available ? 1 : 0)) * rowTall + grid.height + 36 + 2 * gap
    Component {
        id: networkC
        ListNetwork {
            panel: root
            onDone: root.forceActiveFocus()
        }
    }
    Component {
        id: bluetoothC
        ListBluetooth {
            panel: root
        }
    }
    Component {
        id: soundC
        ListSound {
            panel: root
        }
    }

    function displays() {
        ShellState.settingsTab = 2;
        ShellState.go("settings");
    }
    readonly property var switches: ({
            quiet: quietC,
            night: nightC,
            awake: awakeC,
            mode: modeC,
            profile: profileC,
            keyboard: keyboardC,
            lock: lockC,
            keys: keysC,
            settings: settingsC,
            power: powerC
        })
    // One whose tool or service is missing takes no place.
    readonly property var available: ({
            profile: Extras.hasPowerProfiles,
            keyboard: Extras.hasWtype
        })
    Component {
        id: quietC
        ControlSwitch {
            panel: root
            key: "d"
            icon: Config.doNotDisturb ? "bell-off" : "bell"
            words: "Quiet"
            on: Config.doNotDisturb
            onUsed: Config.doNotDisturb = !Config.doNotDisturb
        }
    }
    Component {
        id: nightC
        ControlSwitch {
            panel: root
            key: "n"
            icon: "moon"
            words: Config.nightLight ? Config.nightLightTemp + " K" : "Night"
            on: Config.nightLight
            enabled: NightLight.available
            onUsed: Config.nightLight = !Config.nightLight
        }
    }
    Component {
        id: awakeC
        ControlSwitch {
            panel: root
            key: "c"
            icon: "coffee"
            words: "Awake"
            on: ShellState.caffeine
            onUsed: ShellState.caffeine = !ShellState.caffeine
        }
    }
    Component {
        id: modeC
        ControlSwitch {
            panel: root
            key: "t"
            icon: Config.mode === "light" ? "sun" : "moon"
            words: Config.mode === "light" ? "Light" : "Dark"
            onUsed: Config.mode = Config.mode === "light" ? "dark" : "light"
        }
    }
    // power-profiles-daemon: saver, balanced, performance in turn.
    Component {
        id: profileC
        ControlSwitch {
            panel: root
            readonly property var order: [PowerProfile.PowerSaver, PowerProfile.Balanced].concat(PowerProfiles.hasPerformanceProfile ? [PowerProfile.Performance] : [])
            key: "o"
            icon: "activity"
            words: PowerProfiles.profile === PowerProfile.PowerSaver ? "Saver" : PowerProfiles.profile === PowerProfile.Performance ? "Fast" : "Balanced"
            on: PowerProfiles.profile !== PowerProfile.Balanced
            onUsed: PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length]
        }
    }
    Component {
        id: keyboardC
        ControlSwitch {
            panel: root
            key: "i"
            icon: "keyboard"
            words: "Keyboard"
            on: Extras.keyboard
            onUsed: Extras.keyboard = !Extras.keyboard
        }
    }
    Component {
        id: lockC
        ControlSwitch {
            panel: root
            key: "L"
            icon: "lock"
            words: "Lock"
            onUsed: Session.lock()
        }
    }
    Component {
        id: keysC
        ControlSwitch {
            panel: root
            key: "?"
            icon: "command"
            words: "Keys"
            onUsed: ShellState.go("keys")
        }
    }
    Component {
        id: settingsC
        ControlSwitch {
            panel: root
            key: ","
            icon: "settings"
            words: "Settings"
            onUsed: {
                ShellState.settingsTab = 0;
                ShellState.go("settings");
            }
        }
    }
    Component {
        id: powerC
        ControlSwitch {
            panel: root
            key: "p"
            icon: "power"
            words: "Power"
            onUsed: ShellState.go("session")
        }
    }
}
