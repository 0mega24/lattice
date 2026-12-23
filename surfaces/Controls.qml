pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

// What you change often, as areas of glass under the right end of the bar. An icon switches, words open: the list of
// networks, devices or outputs comes in its place, below its own row, and the neighbour folds to its icon.
Item {
    id: root
    // How far it is in, 0 to 1, and how low it may come.
    property real shown: 1
    property real most: 900
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int tall: Math.round(Config.controlsHeight * Config.textScale)
    readonly property real gap: Config.pieceGap
    readonly property real half: (width - gap) / 2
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
    onChosenChanged: {
        for (const t of targets(stack))
            t.focused = t === chosen;
    }
    function targets(from) {
        const found = [];
        function walk(item) {
            for (const child of item.children) {
                if (!child.visible)
                    continue;
                if (typeof child.activate === "function" && child.focused !== undefined)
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

        // A recording that runs.
        Row {
            visible: Recorder.recording
            width: parent.width
            height: root.tall
            opacity: root.come(0)
            ControlPiece {
                width: parent.width
                key: "x"
                onUsed: Recorder.stop()
                Icon {
                    id: dot
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    name: "record"
                    size: 18
                    color: Colors.red
                }
                ControlWords {
                    x: 50
                    width: parent.width - 80
                    anchors.verticalCenter: parent.verticalCenter
                    letters: root.letters
                    words: "Stop recording"
                    about: Recorder.format(Recorder.elapsed)
                }
            }
        }
        ControlLevel {
            width: parent.width
            height: root.tall
            opacity: root.come(0)
            letters: root.letters
            icon: Audio.muted ? "volume-x" : "volume"
            words: "Volume"
            about: Audio.sink?.description ?? ""
            value: Audio.volume / 100
            off: Audio.muted
            key: "v"
            more: true
            moreKey: "a"
            open: root.list === "audio"
            onMuted: Audio.toggleMute()
            onMoved: v => Audio.setVolume(v)
            onOpened: root.turn("audio")
        }
        ControlSlot {
            id: soundAt
            width: parent.width
            full: root.sheetTall
            on: root.list === "audio"
        }
        Row {
            width: parent.width
            height: root.tall
            spacing: root.gap
            opacity: root.come(1)
            ControlLevel {
                width: root.half
                height: parent.height
                letters: root.letters
                icon: Audio.micMuted ? "mic-off" : "mic"
                words: "Microphone"
                value: Audio.micVolume / 100
                off: Audio.micMuted
                key: "m"
                onMuted: Audio.toggleMic()
                onMoved: v => Audio.setMicVolume(v)
            }
            ControlLevel {
                visible: Brightness.available
                width: root.half
                height: parent.height
                letters: root.letters
                icon: "sun"
                words: "Display"
                value: Brightness.percent / 100
                tone: Brightness.percent < 30 ? Colors.yellow : Colors.glassBright
                key: "e"
                more: true
                moreIcon: "chevron-right"
                mutes: false
                onMoved: v => Brightness.setPercent(v)
                onOpened: root.displays()
                onMuted: root.displays()
            }
            // Without a light to set, only the way to the displays.
            ControlLink {
                visible: !Brightness.available
                width: root.half
                height: parent.height
                letters: root.letters
                icon: "monitor"
                words: "Displays"
                about: Displays.outputs.filter(o => o.enabled).map(o => o.connector).join(", ")
                key: "e"
                onSwitched: root.displays()
                onOpened: root.displays()
            }
        }
        Row {
            id: links
            width: parent.width
            height: root.tall
            spacing: root.gap
            opacity: root.come(2)
            readonly property real folded: Math.round(root.tall * 0.9)
            // The open one takes the room of the other.
            property real share: root.list === "wifi" ? width - folded - spacing : root.list === "bluetooth" ? folded : root.half
            Behavior on share {
                enabled: root.shown === 1
                Glide {}
            }
            ControlLink {
                width: links.share
                height: parent.height
                letters: root.letters
                icon: Network.wired ? "plug" : Network.status.wifi ? "wifi" : "wifi-off"
                words: "Network"
                about: Network.label
                key: "w"
                switchKey: root.list === "wifi" ? "r" : "W"
                switches: Network.status.hasWifi === true
                live: Network.primary !== null
                open: root.list === "wifi"
                onSwitched: if (!Network.busy)
                    Network.run({
                        action: "radio",
                        enabled: !Network.status.wifi
                    })
                onOpened: root.turn("wifi")
            }
            ControlLink {
                width: links.width - links.share - links.spacing
                height: parent.height
                letters: root.letters
                icon: "bluetooth"
                words: "Bluetooth"
                about: Bt.enabled ? (Bt.adapter?.devices.values.filter(d => d.connected).map(d => d.name).join(", ") || "on") : Bt.adapter ? "off" : "no adapter"
                key: "b"
                switchKey: root.list === "bluetooth" ? "r" : "B"
                switches: Bt.adapter !== null && !Bt.pending
                live: Bt.enabled
                open: root.list === "bluetooth"
                onSwitched: Bt.toggle()
                onOpened: root.turn("bluetooth")
            }
        }
        ControlSlot {
            id: linkAt
            width: parent.width
            full: root.sheetTall
            on: root.list === "wifi" || root.list === "bluetooth"
        }
        // Config.controls lists the switches by name, in order (data/settings.json).
        Repeater {
            id: rows
            readonly property var names: Config.controls.filter(n => root.available[n] ?? true)
            readonly property int each: names.length > 5 ? Math.ceil(names.length / 2) : Math.max(1, names.length)
            model: Math.ceil(names.length / each)
            Row {
                id: line
                required property int index
                readonly property var here: rows.names.slice(index * rows.each, (index + 1) * rows.each)
                width: stack.width
                height: root.tall + 4
                spacing: root.gap
                opacity: root.come(3 + index)
                Repeater {
                    model: line.here
                    Loader {
                        required property string modelData
                        required property int index
                        width: (line.width - (line.here.length - 1) * line.spacing) / line.here.length
                        height: line.height
                        sourceComponent: root.switches[modelData]
                        onLoaded: {
                            item.first = index === 0;
                            item.last = index === line.here.length - 1;
                        }
                    }
                }
            }
        }
    }

    // The one open list, in the place of the row it belongs to.
    Item {
        id: sheet
        parent: root.last === "audio" ? soundAt : linkAt
        anchors.fill: parent
        clip: true
        Piece {
            anchors.fill: parent
            color: Colors.glass
        }
        Flickable {
            id: view
            anchors.fill: parent
            anchors.margins: 6
            contentHeight: loader.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            function reveal(item) {
                if (!item || !targets(view.contentItem).includes(item))
                    return;
                const y = item.mapToItem(contentItem, 0, 0).y;
                contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), Math.max(y + item.height - height, Math.min(contentY, y))));
            }
            function targets(from) {
                return root.targets(from);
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
    }
    // What the sheet shows, also while it closes.
    property string last: ""
    onListChanged: {
        chosen = null;
        view.contentY = 0;
        if (list)
            last = list;
    }
    // Half a row at its end says that there is more. All it may take is the rest of the screen.
    readonly property real sheetTall: Math.min(loader.height + 12, 9.5 * (Math.round(2.6 * letters) + 2), Math.max(3 * tall, most - 3 * (tall + gap) - rows.count * (tall + 4 + gap) - gap - (Recorder.recording ? tall + gap : 0)))
    Component {
        id: networkC
        ListNetwork {
            letters: root.letters
            onDone: root.forceActiveFocus()
        }
    }
    Component {
        id: bluetoothC
        ListBluetooth {
            letters: root.letters
        }
    }
    Component {
        id: soundC
        ListSound {
            letters: root.letters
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
        ControlToggle {
            key: "d"
            icon: Config.doNotDisturb ? "bell-off" : "bell"
            words: "Quiet"
            on: Config.doNotDisturb
            onUsed: Config.doNotDisturb = !Config.doNotDisturb
        }
    }
    Component {
        id: nightC
        ControlToggle {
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
        ControlToggle {
            key: "c"
            icon: "coffee"
            words: "Awake"
            on: ShellState.caffeine
            onUsed: ShellState.caffeine = !ShellState.caffeine
        }
    }
    Component {
        id: modeC
        ControlToggle {
            key: "t"
            icon: Config.mode === "light" ? "sun" : "moon"
            words: Config.mode === "light" ? "Light" : "Dark"
            onUsed: Config.mode = Config.mode === "light" ? "dark" : "light"
        }
    }
    // power-profiles-daemon: saver, balanced, performance in turn.
    Component {
        id: profileC
        ControlToggle {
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
        ControlToggle {
            key: "i"
            icon: "keyboard"
            words: "Keyboard"
            on: Extras.keyboard
            onUsed: Extras.keyboard = !Extras.keyboard
        }
    }
    Component {
        id: lockC
        ControlToggle {
            key: "L"
            icon: "lock"
            words: "Lock"
            onUsed: Session.lock()
        }
    }
    Component {
        id: keysC
        ControlToggle {
            key: "?"
            icon: "command"
            words: "Keys"
            onUsed: ShellState.go("keys")
        }
    }
    Component {
        id: settingsC
        ControlToggle {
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
        ControlToggle {
            key: "p"
            icon: "power"
            words: "Power"
            onUsed: ShellState.go("session")
        }
    }
}
