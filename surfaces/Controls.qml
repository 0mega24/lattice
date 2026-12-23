pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

// The status group of the bar, spread out where it stands: each icon becomes a piece of glass, cut from its neighbours by the
// slant. One piece is open and shows its level or its choices, the others stay folded to their icon. The right end does not
// move; the row grows to the left and the open piece down. It covers the window, so the places are those of the bar.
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
    readonly property string open: names.includes(ShellState.section) ? ShellState.section : names.includes("sound") ? "sound" : names[0] ?? ""
    // How open each piece is, 0 to 1. Together they are always one, so the row does not breathe.
    property var from: ({})
    property string goal: ""
    Component.onCompleted: goal = open
    property real turn: 1
    function weight(name) {
        const was = from[name] ?? 0;
        return was + ((name === goal ? 1 : 0) - was) * turn;
    }
    onOpenChanged: {
        if (!goal)
            return;
        const now = {};
        for (const n of names)
            now[n] = weight(n);
        chosen = null;
        turning.stop();
        from = now;
        turn = 0;
        goal = open;
        turning.start();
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
    readonly property bool covers: clear < Math.min(wanted, 240)
    readonly property real wide: Math.min(wanted, covers ? end - folded - Theme.barInset : clear)
    // Where each piece is, counted from the right end.
    readonly property var places: {
        const found = {};
        let x = end;
        for (let i = names.length - 1; i >= 0; i--) {
            const n = names[i], w = mix(starts[n]?.w ?? 0, mix(fold, wide, weight(n)), shown);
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
        ShellState.section = name;
    }
    function side(d) {
        show(names[(names.indexOf(open) + d + names.length) % names.length]);
    }
    function step(d) {
        const rows = targets(openPiece?.rows).filter(t => t.enabled);
        const at = rows.indexOf(chosen) + d;
        chosen = at < 0 ? null : rows[Math.min(at, rows.length - 1)] ?? null;
        openPiece?.reveal(chosen);
    }
    function handleKey(event) {
        const k = event.key, piece = openPiece;
        const rows = targets(piece?.rows), now = rows.includes(chosen) ? chosen : null;
        const control = event.modifiers & Qt.ControlModifier, shift = event.modifiers & Qt.ShiftModifier;
        const level = now?.adjusts ? now : piece?.adjusts ? piece : null;
        if (k === Qt.Key_Down || control && k === Qt.Key_J)
            step(1);
        else if (k === Qt.Key_Up || control && k === Qt.Key_K)
            step(-1);
        else if (level && (shift && (k === Qt.Key_Left || k === Qt.Key_Right) || !control && ["h", "l", "-", "+", "="].includes(event.text)))
            level.adjusted(k === Qt.Key_Left || event.text === "h" || event.text === "-" ? -1 : 1);
        else if (k === Qt.Key_Left || k === Qt.Key_Backtab)
            side(-1);
        else if (k === Qt.Key_Right || k === Qt.Key_Tab)
            side(1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
            now ? now.activate() : piece?.acts ? piece.used() : step(1);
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
    // The letters work whether or not their piece is in the row; one that is there opens too.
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
        if (names.includes(name))
            show(name);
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
        return m < 60 ? m + " min" : Math.floor(m / 60) + " h " + m % 60 + " min";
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
            words: "Stop the recording"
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
            list: ListNetwork {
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
            list: ListBluetooth {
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
            barred: true
            barTone: live ? Colors.ink : Colors.faint
            figure: Audio.volume
            acts: true
            onUsed: Audio.toggleMute()
            onMoved: v => Audio.setVolume(v)
            list: ListSound {
                panel: sound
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
            figure: Audio.micVolume
            barTone: Colors.yellow
            acts: true
            onUsed: Audio.toggleMic()
            onMoved: v => Audio.setMicVolume(v)
            list: ListInput {
                panel: microphone
            }
        }
    }
    // The brightness where there is one, and dark or light.
    Component {
        id: lightC
        ControlPiece {
            id: light
            panel: root
            name: "light"
            key: "g"
            icon: "sun"
            live: Brightness.available
            level: Brightness.available ? Brightness.percent / 100 : -1
            words: Config.mode === "light" ? "Light" : "Dark"
            figure: Brightness.available ? Brightness.percent : ""
            onMoved: v => Brightness.setPercent(v)
            list: ListLight {
                panel: light
            }
        }
    }
    Component {
        id: batteryC
        ControlPiece {
            id: battery
            panel: root
            name: "battery"
            key: "y"
            readonly property real charge: root.battery?.percentage ?? 0
            icon: root.hasBattery ? "battery" : "activity"
            tone: !root.hasBattery ? Colors.glassBright : root.charging ? Colors.green : charge * 100 < Config.batteryLow ? Colors.red : Colors.glassDim
            barTone: root.charging ? Colors.green : charge * 100 < Config.batteryLow ? Colors.red : Colors.ink
            words: !root.hasBattery ? "Power profile" : root.battery.state === UPowerDeviceState.FullyCharged ? "Full" : root.charging ? (root.battery.timeToFull > 0 ? "Full in " + root.time(root.battery.timeToFull) : "Charging") : root.battery.timeToEmpty > 0 ? root.time(root.battery.timeToEmpty) + " left" : "On battery"
            barred: root.hasBattery
            figure: root.hasBattery ? Math.round(charge * 100) : ""
            list: Extras.hasPowerProfiles ? profilesC : null
            Component {
                id: profilesC
                ListPower {
                    panel: battery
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
            words: "Do not disturb"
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
            words: "Night light"
            on: Config.nightLight
            figure: on ? Config.nightLightTemp + " K" : "off"
        }
    }
    Component {
        id: awakeC
        ControlToggle {
            panel: root
            name: "awake"
            key: "c"
            icon: "coffee"
            words: "Caffeine"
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
            words: "Theme"
            figure: Config.mode
        }
    }
    Component {
        id: profileC
        ControlToggle {
            panel: root
            name: "profile"
            key: "o"
            icon: "activity"
            words: "Power profile"
            figure: PowerProfiles.profile === PowerProfile.PowerSaver ? "saver" : PowerProfiles.profile === PowerProfile.Performance ? "fast" : "balanced"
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
            words: "Keyboard on screen"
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
            words: "Lock the screen"
            figure: ""
        }
    }
    Component {
        id: keysC
        ControlToggle {
            panel: root
            name: "keys"
            key: "?"
            icon: "command"
            words: "All keys"
            figure: ""
        }
    }
    Component {
        id: settingsC
        ControlToggle {
            panel: root
            name: "settings"
            key: ","
            icon: "settings"
            words: "Settings"
            figure: ""
        }
    }
    Component {
        id: powerC
        ControlToggle {
            panel: root
            name: "power"
            key: "p"
            icon: "power"
            words: "Power menu"
            figure: ""
        }
    }
}
