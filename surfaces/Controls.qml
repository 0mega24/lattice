import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

Panel {
    title: "controls"
    shortcut: "super ."
    implicitWidth: Theme.panelRegular
    keys: [["↑↓", "move"], ["space", "toggle"], ["h l", "adjust"], ["esc", "close"]]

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
        key: "d"
        icon: Config.doNotDisturb ? "bell-off" : "bell"
        label: "Do not disturb"
        chip: Config.doNotDisturb ? 1 : 0
        onActivated: Config.doNotDisturb = !Config.doNotDisturb
    }
    Entry {
        key: "n"
        icon: "moon"
        label: "Night light"
        value: NightLight.available ? Config.nightLightTemp + " K" : "install wlsunset"
        chip: Config.nightLight ? 1 : 0
        enabled: NightLight.available
        onActivated: Config.nightLight = !Config.nightLight
    }
    Entry {
        key: "c"
        icon: "coffee"
        label: "Keep awake"
        chip: ShellState.caffeine ? 1 : 0
        onActivated: ShellState.caffeine = !ShellState.caffeine
    }
    Entry {
        key: "t"
        icon: Config.mode === "light" ? "sun" : "moon"
        label: "Theme"
        value: Config.mode + " · from wallpaper"
        onActivated: Config.mode = Config.mode === "light" ? "dark" : "light"
    }
    // power-profiles-daemon: o cycles saver, balanced, performance.
    Entry {
        readonly property var order: [PowerProfile.PowerSaver, PowerProfile.Balanced].concat(PowerProfiles.hasPerformanceProfile ? [PowerProfile.Performance] : [])
        key: "o"
        icon: "battery"
        label: "Power"
        enabled: Extras.hasPowerProfiles
        value: !Extras.hasPowerProfiles ? "install power-profiles-daemon" : PowerProfiles.profile === PowerProfile.PowerSaver ? "saver" : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
        onActivated: PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length]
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
