pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

// The status group of the bar, spread out where it stands: each icon becomes a piece of glass, cut from its neighbours by the
// slant, and keeps its place. A switch lights up there. A level hangs from its icon as a column; only what needs names
// (networks, devices) grows wide. The right end does not move. It covers the window, so the places are those of the bar.
Item {
    id: root
    // How far it is out of the bar, 0 to 1.
    property real shown: 1
    property Item bar
    property Item island
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int rowTall: Math.round(Config.controlsHeight * Config.textScale)
    readonly property int fold: Math.round(Config.controlsFold * Config.textScale)
    readonly property real high: (bar?.y ?? 0) + (bar?.groupY ?? 0)
    readonly property real most: height - high - Theme.barInset
    // First to the side, then down.
    readonly property real drop: Math.max(0, (shown - 0.25) / 0.75)

    function mix(a, b, t) {
        return a + (b - a) * t;
    }

    // Config.controls lists the pieces by name, in order (data/settings.json).
    readonly property var names: (Recorder.recording ? ["record"] : []).concat(Config.controls.filter(n => pieces[n] && (available[n] ?? true)))
    // One of these is open; the others are switches and acts, which stay an icon.
    readonly property var levels: ["sound", "microphone"].concat(Brightness.available ? ["light"] : [], hasBattery ? ["battery"] : [])
    readonly property var lists: ["network", "bluetooth"]
    function opens(name) {
        return lists.includes(name) || levels.includes(name);
    }
    readonly property string open: names.includes(ShellState.section) && opens(ShellState.section) ? ShellState.section : names.find(n => opens(n)) ?? ""
    // Where the keys are: the open piece, or a switch.
    property string at: ""
    // The outputs, inputs and programs of the open level show too.
    property bool more: false
    readonly property bool grows: open === "sound" ? Audio.sinks.length > 1 || Audio.streams.length > 0 : open === "microphone" && Audio.sources.length > 1
    readonly property bool large: lists.includes(open) || more && grows

    // How open and how wide each piece is, 0 to 1.
    property var from: ({})
    property string goal: ""
    property bool goalLarge: false
    property real turn: 1
    function weight(name) {
        const was = from[name]?.open ?? 0;
        return was + ((name === goal ? 1 : 0) - was) * turn;
    }
    function broad(name) {
        const was = from[name]?.broad ?? 0;
        return was + ((name === goal && goalLarge ? 1 : 0) - was) * turn;
    }
    Component.onCompleted: {
        goalLarge = large;
        goal = at = open;
    }
    function change() {
        if (!goal || goal === open && goalLarge === large)
            return;
        const now = {};
        for (const n of names)
            now[n] = {
                open: weight(n),
                broad: broad(n)
            };
        turning.stop();
        from = now;
        turn = 0;
        goal = open;
        goalLarge = large;
        turning.start();
    }
    onLargeChanged: change()
    onOpenChanged: {
        chosen = null;
        more = false;
        at = open;
        change();
    }
    Glide {
        id: turning
        target: root
        property: "turn"
        to: 1
    }

    // The island keeps its place; on a narrow screen it goes away instead.
    readonly property real end: bar?.statusEnd ?? width - Theme.barInset
    readonly property real folded: (names.length - 1) * (fold + Config.pieceGap)
    readonly property real clear: end - folded - width / 2 - (island?.visible ? island.restWidth / 2 : 0) - Theme.barInset
    readonly property real wanted: Config.controlsWidth * Config.textScale
    readonly property bool tight: clear < Math.min(wanted, 240)
    readonly property real covers: tight ? Math.max(0, ...names.map(broad)) : 0
    readonly property real wide: Math.min(wanted, tight ? end - folded - Theme.barInset : clear)
    property var wishes: ({})
    // Where each piece is, counted from the right end.
    readonly property var places: {
        const found = {};
        let x = end;
        for (let i = names.length - 1; i >= 0; i--) {
            const n = names[i], w = mix(starts[n]?.w ?? 0, n === "record" ? fold + 3.4 * letters : mix(fold, Math.min(wide, wishes[n] ?? wide), broad(n)), shown);
            x -= w;
            found[n] = {
                x,
                w
            };
            x -= Config.pieceGap * shown;
        }
        return found;
    }
    readonly property var starts: bar?.slices ?? ({})
    readonly property real reach: places[names[0]]?.x ?? end

    // The ground of the group as the bar draws it, until the pieces have theirs.
    Rectangle {
        x: root.reach
        y: root.high
        width: root.end - x
        height: Theme.barGroup
        radius: Theme.radiusGroup
        color: root.bar?.band ? "transparent" : Colors.bar
        opacity: root.bar?.statusItem ? Math.max(0, 1 - 4 * root.shown) : 0
    }
    Repeater {
        model: root.names
        Loader {
            required property string modelData
            sourceComponent: root.pieces[modelData]
        }
    }

    // The chosen row of the open list; none, and the keys are for the piece itself.
    property var chosen: null
    property var openPiece: null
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
        if (from)
            walk(from);
        return found;
    }
    function show(name) {
        at = name;
        chosen = null;
        if (opens(name))
            ShellState.section = name;
    }
    function side(d) {
        show(names[(names.indexOf(at) + d + names.length) % names.length]);
    }
    function step(d) {
        const rows = targets(openPiece?.rows).filter(t => t.enabled && !t.tall);
        const to = rows.indexOf(chosen) + d;
        chosen = to < 0 ? null : rows[Math.min(to, rows.length - 1)] ?? null;
        openPiece?.reveal(chosen);
    }
    function grow(on) {
        more = on;
        chosen = null;
    }
    function handleKey(event) {
        const k = event.key, piece = at === open ? openPiece : null;
        const rows = targets(piece?.rows), now = rows.includes(chosen) ? chosen : null;
        const control = event.modifiers & Qt.ControlModifier;
        const up = k === Qt.Key_Up || control && k === Qt.Key_K, down = k === Qt.Key_Down || control && k === Qt.Key_J;
        const less = k === Qt.Key_Left || k === Qt.Key_Backtab, next = k === Qt.Key_Right || k === Qt.Key_Tab;
        const enter = k === Qt.Key_Return || k === Qt.Key_Enter;
        // A column goes up and down with the keys that do.
        const level = now?.tall ? now : !now && piece?.adjusts ? piece : null;
        if (level && (up || down || !control && ["h", "l", "-", "+", "="].includes(event.text)))
            level.adjusted(down || event.text === "h" || event.text === "-" ? -1 : 1);
        else if (up || down)
            piece ? step(up ? -1 : 1) : undefined;
        else if (less || next) {
            // Past the columns of the programs to the next piece.
            const columns = [null].concat(rows.filter(t => t.tall)), to = columns.indexOf(now?.tall ? now : null) + (next ? 1 : -1);
            if (more && !(now && !now.tall) && to >= 0 && to < columns.length)
                chosen = columns[to];
            else
                side(next ? 1 : -1);
        } else if (enter && !now && piece?.adjusts) {
            if (grows && !more) {
                more = true;
                step(1);
            } else
                grow(false);
        } else if (enter || k === Qt.Key_Space)
            now ? now.activate() : !piece ? acts[at]?.() : piece.acts ? piece.used() : step(1);
        else if (now?.dismiss && event.text.toLowerCase() === "x")
            now.dismiss();
        else if (event.text.length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            // The open list first: its letters may stand elsewhere too. Caps Lock turns the letters around.
            const other = event.text === event.text.toLowerCase() ? event.text.toUpperCase() : event.text.toLowerCase();
            const row = rows.find(t => t.key === event.text);
            if (row?.enabled)
                row.activate();
            else if (letterKeys[event.text] ?? letterKeys[other])
                (letterKeys[event.text] ?? letterKeys[other])();
            else
                return false;
        } else
            return false;
        return true;
    }
    // The letters work whether or not their piece is in the row.
    readonly property var letterKeys: ({
            w: () => show("network"),
            b: () => show("bluetooth"),
            a: () => show("sound"),
            g: () => show("light"),
            y: () => show("battery"),
            v: () => (show("sound"), Audio.toggleMute()),
            m: () => (show("microphone"), Audio.toggleMic()),
            d: () => flip("quiet"),
            n: () => flip("night"),
            c: () => flip("awake"),
            t: () => flip("mode"),
            o: () => flip("profile"),
            i: () => flip("keyboard"),
            L: () => flip("lock"),
            p: () => flip("power"),
            e: () => displays(),
            x: () => Recorder.recording ? Recorder.stop() : undefined,
            W: () => radio(),
            B: () => Bt.adapter ? Bt.toggle() : undefined,
            ",": () => flip("settings"),
            "?": () => flip("keys")
        })
    function flip(name) {
        if (available[name] === false)
            return;
        acts[name]();
    }
    function radio() {
        if (Network.status.hasWifi && !Network.busy)
            Network.run({
                action: "radio",
                enabled: !Network.status.wifi
            });
    }
    function displays() {
        ShellState.settingsTab = 2;
        ShellState.go("settings");
    }
    // power-profiles-daemon: saver, balanced, performance in turn.
    readonly property var profiles: [PowerProfile.PowerSaver, PowerProfile.Balanced].concat(PowerProfiles.hasPerformanceProfile ? [PowerProfile.Performance] : [])
    readonly property var acts: ({
            record: () => Recorder.stop(),
            light: () => acts.mode(),
            battery: () => acts.profile(),
            quiet: () => Config.doNotDisturb = !Config.doNotDisturb,
            night: () => Config.nightLight = !Config.nightLight,
            awake: () => ShellState.caffeine = !ShellState.caffeine,
            mode: () => Config.mode = Config.mode === "light" ? "dark" : "light",
            profile: () => PowerProfiles.profile = profiles[(profiles.indexOf(PowerProfiles.profile) + 1) % profiles.length],
            keyboard: () => Extras.keyboard = !Extras.keyboard,
            lock: () => {
                ShellState.close();
                Session.lock();
            },
            keys: () => ShellState.go("keys"),
            settings: () => {
                ShellState.settingsTab = 0;
                ShellState.go("settings");
            },
            power: () => ShellState.go("session")
        })
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging || battery?.state === UPowerDeviceState.FullyCharged
    // One whose tool or service is missing takes no place.
    readonly property var available: ({
            night: NightLight.available,
            profile: Extras.hasPowerProfiles,
            keyboard: Extras.hasWtype,
            battery: hasBattery || Extras.hasPowerProfiles
        })
    function time(seconds) {
        const m = Math.round(seconds / 60);
        return Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0");
    }

    readonly property var pieces: ({
            record: recordC,
            network: networkC,
            bluetooth: bluetoothC,
            sound: soundC,
            microphone: microphoneC,
            light: lightC,
            battery: batteryC,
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
    Component {
        id: recordC
        ControlPiece {
            panel: root
            name: "record"
            key: "x"
            icon: "record"
            tone: Colors.red
            figure: Recorder.format(Recorder.elapsed)
            acts: true
            onUsed: Recorder.stop()
        }
    }
    Component {
        id: networkC
        ControlPiece {
            id: network
            panel: root
            name: "network"
            key: "w"
            icon: Network.wired ? "plug" : Network.status.wifi && Network.primary ? "wifi" : "wifi-off"
            live: Network.primary !== null
            words: Network.label
            figure: Network.vpn ? "VPN" : ""
            barTone: live ? Colors.ink : Colors.faint
            body: ListNetwork {
                panel: network
                onDone: root.parent.forceActiveFocus()
            }
        }
    }
    Component {
        id: bluetoothC
        ControlPiece {
            id: bluetooth
            panel: root
            name: "bluetooth"
            key: "b"
            icon: "bluetooth"
            live: Bt.enabled
            words: Bt.enabled ? (Bt.adapter?.devices.values.filter(d => d.connected).map(d => d.name).join(", ") || "Nothing connected") : Bt.adapter ? "Bluetooth is off" : "No Bluetooth"
            body: ListBluetooth {
                panel: bluetooth
            }
        }
    }
    Component {
        id: soundC
        ControlPiece {
            id: sound
            panel: root
            name: "sound"
            key: "v"
            icon: Audio.muted ? "volume-x" : "volume"
            live: !Audio.muted
            level: Audio.volume / 100
            barTone: live ? Colors.ink : Colors.faint
            barFigure: Audio.volume
            words: root.chosen?.tall ? root.chosen.words : "Volume"
            acts: true
            onUsed: Audio.toggleMute()
            onMoved: v => Audio.setVolume(v)
            body: ControlMixer {
                panel: sound
                value: Audio.volume / 100
                off: Audio.muted
                figure: Audio.volume
                devices: Audio.sinks
                device: Audio.sink
                programs: Audio.streams
                foot: root.grows ? "chevron-down" : ""
                onMoved: v => Audio.setVolume(v)
                onPicked: d => Pipewire.preferredDefaultAudioSink = d
                onFooted: root.grow(true)
            }
        }
    }
    Component {
        id: microphoneC
        ControlPiece {
            id: microphone
            panel: root
            name: "microphone"
            key: "m"
            icon: Audio.micMuted ? "mic-off" : "mic"
            live: !Audio.micMuted
            level: Audio.micVolume / 100
            barTone: Colors.yellow
            words: "Microphone"
            acts: true
            onUsed: Audio.toggleMic()
            onMoved: v => Audio.setMicVolume(v)
            body: ControlMixer {
                panel: microphone
                value: Audio.micVolume / 100
                off: Audio.micMuted
                figure: Audio.micVolume
                devices: Audio.sources
                device: Audio.source
                foot: root.grows ? "chevron-down" : ""
                onMoved: v => Audio.setMicVolume(v)
                onPicked: d => Pipewire.preferredDefaultAudioSource = d
                onFooted: root.grow(true)
            }
        }
    }
    // The brightness, and dark or light below it. Without a brightness it is the switch for dark and light.
    Component {
        id: lightC
        ControlPiece {
            id: light
            panel: root
            name: "light"
            key: Brightness.available ? "g" : "t"
            icon: Brightness.available || Config.mode === "light" ? "sun" : "moon"
            live: Brightness.available
            level: Brightness.available ? Brightness.percent / 100 : -1
            acts: !Brightness.available
            onUsed: root.acts.mode()
            onMoved: v => Brightness.setPercent(v)
            body: Brightness.available ? columnC : null
            Component {
                id: columnC
                ControlMixer {
                    panel: light
                    value: Brightness.percent / 100
                    figure: Brightness.percent
                    foot: Config.mode === "light" ? "sun" : "moon"
                    onMoved: v => Brightness.setPercent(v)
                    onFooted: root.acts.mode()
                }
            }
        }
    }
    // How full it is, how long it lasts or loads, and the power profile. A machine without a battery has only the profile.
    Component {
        id: batteryC
        ControlPiece {
            id: battery
            panel: root
            name: "battery"
            key: root.hasBattery ? "y" : "o"
            readonly property real charge: root.battery?.percentage ?? 0
            readonly property color state: root.charging ? Colors.green : charge * 100 < Config.batteryLow ? Colors.red : Colors.ink
            icon: root.hasBattery ? "battery" : "activity"
            tone: !root.hasBattery || Qt.colorEqual(state, Colors.ink) ? Colors.glassDim : state
            barTone: state
            barFigure: root.hasBattery ? Math.round(charge * 100) : ""
            acts: !root.hasBattery
            onUsed: root.acts.profile()
            body: root.hasBattery ? chargeC : null
            Component {
                id: chargeC
                ControlMixer {
                    panel: battery
                    fixed: true
                    value: battery.charge
                    figure: Math.round(battery.charge * 100)
                    tone: Qt.colorEqual(battery.state, Colors.ink) ? Colors.glassBright : battery.state
                    readonly property real seconds: root.charging ? root.battery.timeToFull : root.battery.timeToEmpty
                    note: seconds > 0 ? root.time(seconds) : ""
                    foot: Extras.hasPowerProfiles ? "activity" : ""
                    footLive: PowerProfiles.profile !== PowerProfile.Balanced
                    onFooted: root.acts.profile()
                }
            }
        }
    }
    Component {
        id: quietC
        ControlToggle {
            panel: root
            name: "quiet"
            key: "d"
            icon: Config.doNotDisturb ? "bell-off" : "bell"
            barTone: Colors.yellow
            on: Config.doNotDisturb
        }
    }
    Component {
        id: nightC
        ControlToggle {
            panel: root
            name: "night"
            key: "n"
            icon: "moon"
            on: Config.nightLight
        }
    }
    Component {
        id: awakeC
        ControlToggle {
            panel: root
            name: "awake"
            key: "c"
            icon: "coffee"
            on: ShellState.caffeine
        }
    }
    Component {
        id: modeC
        ControlToggle {
            panel: root
            name: "mode"
            key: "t"
            icon: Config.mode === "light" ? "sun" : "moon"
        }
    }
    Component {
        id: profileC
        ControlToggle {
            panel: root
            name: "profile"
            key: "o"
            icon: "activity"
            on: PowerProfiles.profile !== PowerProfile.Balanced
        }
    }
    Component {
        id: keyboardC
        ControlToggle {
            panel: root
            name: "keyboard"
            key: "i"
            icon: "keyboard"
            on: Extras.keyboard
        }
    }
    Component {
        id: lockC
        ControlToggle {
            panel: root
            name: "lock"
            key: "L"
            icon: "lock"
        }
    }
    Component {
        id: keysC
        ControlToggle {
            panel: root
            name: "keys"
            key: "?"
            icon: "command"
        }
    }
    Component {
        id: settingsC
        ControlToggle {
            panel: root
            name: "settings"
            key: ","
            icon: "settings"
        }
    }
    Component {
        id: powerC
        ControlToggle {
            panel: root
            name: "power"
            key: "p"
            icon: "power"
        }
    }
}
