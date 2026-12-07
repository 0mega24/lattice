import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

// The hub for what you change often: levels, then connections (pages that
// open in this frame), then toggles as key chips.
Panel {
    id: root
    title: "controls"
    shortcut: "super ."
    implicitWidth: Theme.panelRegular
    keys: [["↑↓", "move"], ["space", "toggle"], ["h l", "adjust"], ["esc", "close"]]

    Entry {
        key: "v"
        icon: Audio.muted ? "volume-x" : "volume"
        label: "Volume"
        onActivated: Audio.toggleMute()
        onAdjusted: d => Audio.setVolume(Audio.volume + d * 10)
        Meter {
            width: 150
            value: Audio.volume / 100
            fill: Audio.muted ? Colors.faint : Colors.accent
            onMoved: v => Audio.setVolume(v * 100)
        }
        Label {
            x: 158
            text: Audio.muted ? "off" : Audio.volume
            mono: true
            height: 12
            reserve: "100"
        }
    }
    Entry {
        key: "s"
        icon: "sun"
        label: "Display"
        visible: Brightness.available
        onAdjusted: d => Brightness.setPercent(Brightness.percent + d * 10)
        Meter {
            width: 150
            value: Brightness.percent / 100
            fill: Brightness.percent < 30 ? Colors.yellow : Colors.accent
            onMoved: v => Brightness.setPercent(v * 100)
        }
        Label {
            x: 158
            text: Brightness.percent
            mono: true
            height: 12
            reserve: "100"
        }
    }
    Entry {
        key: "m"
        icon: Audio.micMuted ? "mic-off" : "mic"
        label: "Microphone"
        onActivated: Audio.toggleMic()
        onAdjusted: d => Audio.setMicVolume(Audio.micVolume + d * 10)
        Meter {
            width: 150
            value: Audio.micVolume / 100
            fill: Audio.micMuted ? Colors.faint : Colors.accent
            onMoved: v => Audio.setMicVolume(v * 100)
        }
        Label {
            x: 158
            text: Audio.micMuted ? "off" : Audio.micVolume
            mono: true
            height: 12
            reserve: "100"
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitHeight: 1
        color: Colors.rule
    }
    Entry {
        key: "w"
        icon: Network.wired ? "plug" : Network.status.wifi ? "wifi" : "wifi-off"
        label: "Network"
        value: Network.label
        valueColor: Network.primary ? Colors.green : Colors.dim
        chevron: true
        onActivated: ShellState.go("wifi")
    }
    Entry {
        key: "b"
        icon: "bluetooth"
        label: "Bluetooth"
        value: Bt.enabled ? (Bt.adapter?.devices.values.filter(d => d.connected).map(d => d.name).join(", ") || "on") : "off"
        valueColor: Bt.enabled ? Colors.ink : Colors.dim
        chevron: true
        onActivated: ShellState.go("bluetooth")
    }
    Entry {
        key: "a"
        icon: "volume"
        label: "Sound"
        value: Audio.sink?.description ?? ""
        chevron: true
        onActivated: ShellState.go("audio")
    }
    Entry {
        key: "e"
        icon: "monitor"
        label: "Displays"
        value: Displays.outputs.filter(o => o.enabled).map(o => o.connector).join(", ")
        chevron: true
        onActivated: {
            ShellState.settingsTab = 2;
            ShellState.go("settings");
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitHeight: 1
        color: Colors.rule
    }
    // Config.controls lists the chips by name, in order (data/settings.json).
    readonly property var chips: ({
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
    // A chip whose tool or service is missing takes no cell.
    readonly property var available: ({
            profile: Extras.hasPowerProfiles,
            keyboard: Extras.hasWtype
        })
    GridLayout {
        Layout.fillWidth: true
        columns: 3
        rowSpacing: Theme.mini + 2
        columnSpacing: Theme.mini + 2
        Repeater {
            model: Config.controls.filter(n => root.available[n] ?? true)
            Loader {
                required property string modelData
                Layout.fillWidth: true
                sourceComponent: root.chips[modelData]
            }
        }
    }

    Component {
        id: quietC
        ToggleChip {
            key: "d"
            icon: Config.doNotDisturb ? "bell-off" : "bell"
            label: "Quiet"
            checked: Config.doNotDisturb
            onActivated: Config.doNotDisturb = !Config.doNotDisturb
        }
    }
    Component {
        id: nightC
        ToggleChip {
            key: "n"
            icon: "moon"
            label: Config.nightLight ? Config.nightLightTemp + " K" : "Night"
            checked: Config.nightLight
            enabled: NightLight.available
            onActivated: Config.nightLight = !Config.nightLight
        }
    }
    Component {
        id: awakeC
        ToggleChip {
            key: "c"
            icon: "coffee"
            label: "Awake"
            checked: ShellState.caffeine
            onActivated: ShellState.caffeine = !ShellState.caffeine
        }
    }
    Component {
        id: modeC
        ToggleChip {
            key: "t"
            icon: Config.mode === "light" ? "sun" : "moon"
            label: Config.mode === "light" ? "Light" : "Dark"
            checked: false
            onActivated: Config.mode = Config.mode === "light" ? "dark" : "light"
        }
    }
    // power-profiles-daemon: o cycles saver, balanced, performance.
    Component {
        id: profileC
        ToggleChip {
            readonly property var order: [PowerProfile.PowerSaver, PowerProfile.Balanced].concat(PowerProfiles.hasPerformanceProfile ? [PowerProfile.Performance] : [])
            key: "o"
            icon: "battery"
            label: PowerProfiles.profile === PowerProfile.PowerSaver ? "Saver" : PowerProfiles.profile === PowerProfile.Performance ? "Fast" : "Balanced"
            checked: PowerProfiles.profile !== PowerProfile.Balanced
            onActivated: PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length]
        }
    }
    Component {
        id: keyboardC
        ToggleChip {
            key: "i"
            icon: "keyboard"
            label: "Keyboard"
            checked: Extras.keyboard
            onActivated: Extras.keyboard = !Extras.keyboard
        }
    }
    Component {
        id: lockC
        ToggleChip {
            key: "L"
            icon: "lock"
            label: "Lock"
            onActivated: Session.lock()
        }
    }
    Component {
        id: keysC
        ToggleChip {
            key: "?"
            icon: "command"
            label: "Keys"
            onActivated: ShellState.go("keys")
        }
    }
    Component {
        id: settingsC
        ToggleChip {
            key: ","
            icon: "settings"
            label: "Settings"
            onActivated: {
                ShellState.settingsTab = 0;
                ShellState.go("settings");
            }
        }
    }
    Component {
        id: powerC
        ToggleChip {
            key: "p"
            icon: "power"
            label: "Power"
            onActivated: ShellState.go("session")
        }
    }
}
