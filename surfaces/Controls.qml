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
    GridLayout {
        Layout.fillWidth: true
        columns: 3
        rowSpacing: Theme.mini + 2
        columnSpacing: Theme.mini + 2
        ToggleChip {
            key: "d"
            icon: Config.doNotDisturb ? "bell-off" : "bell"
            label: "Quiet"
            checked: Config.doNotDisturb
            onActivated: Config.doNotDisturb = !Config.doNotDisturb
        }
        ToggleChip {
            key: "n"
            icon: "moon"
            label: Config.nightLight ? Config.nightLightTemp + " K" : "Night"
            checked: Config.nightLight
            enabled: NightLight.available
            onActivated: Config.nightLight = !Config.nightLight
        }
        ToggleChip {
            key: "c"
            icon: "coffee"
            label: "Awake"
            checked: ShellState.caffeine
            onActivated: ShellState.caffeine = !ShellState.caffeine
        }
        ToggleChip {
            key: "t"
            icon: Config.mode === "light" ? "sun" : "moon"
            label: Config.mode === "light" ? "Light" : "Dark"
            checked: false
            onActivated: Config.mode = Config.mode === "light" ? "dark" : "light"
        }
        // power-profiles-daemon: o cycles saver, balanced, performance.
        ToggleChip {
            readonly property var order: [PowerProfile.PowerSaver, PowerProfile.Balanced].concat(PowerProfiles.hasPerformanceProfile ? [PowerProfile.Performance] : [])
            visible: Extras.hasPowerProfiles
            key: "o"
            icon: "battery"
            label: PowerProfiles.profile === PowerProfile.PowerSaver ? "Saver" : PowerProfiles.profile === PowerProfile.Performance ? "Fast" : "Balanced"
            checked: PowerProfiles.profile !== PowerProfile.Balanced
            onActivated: PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length]
        }
        ToggleChip {
            visible: Extras.hasWtype
            key: "i"
            icon: "keyboard"
            label: "Keyboard"
            checked: Extras.keyboard
            onActivated: Extras.keyboard = !Extras.keyboard
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 2
        spacing: 6
        Button {
            text: "lock"
            icon: "lock"
            key: "L"
            onClicked: Session.lock()
        }
        Button {
            text: "keys"
            icon: "keyboard"
            key: "?"
            onClicked: ShellState.go("keys")
        }
        Button {
            text: "settings"
            icon: "settings"
            key: ","
            onClicked: {
                ShellState.settingsTab = 0;
                ShellState.go("settings");
            }
        }
        Item {
            Layout.fillWidth: true
        }
        Button {
            icon: "power"
            key: "p"
            onClicked: ShellState.go("session")
        }
    }
}
