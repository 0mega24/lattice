pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services

// How full the battery is, how long it lasts or loads, what is drawn from it, and the power profiles where there are any.
Column {
    id: root
    property var panel
    spacing: panel.gap
    readonly property real wish: Math.max(0, ...[...children].map(c => c.wish ?? 0))
    readonly property var battery: Switches.battery
    readonly property bool charging: Switches.charging
    readonly property real seconds: charging ? battery.timeToFull : battery.timeToEmpty

    ControlPack {
        panel: root.panel
        ControlRow {
            panel: root.panel
            told: true
            icon: "battery"
            tone: Qt.colorEqual(Switches.chargeTone, Colors.ink) ? Colors.glassBright : Switches.chargeTone
            words: Math.round(Switches.charge * 100) + " %"
        }
        ControlRow {
            panel: root.panel
            told: true
            there: root.seconds > 0
            icon: "clock"
            words: Math.floor(root.seconds / 3600) + " h " + Math.floor(root.seconds / 60) % 60 + " min" + (root.charging ? " to full" : " left")
        }
        ControlRow {
            panel: root.panel
            told: true
            there: Math.abs(root.battery.changeRate) > 0.05
            icon: "activity"
            words: Math.abs(root.battery.changeRate).toFixed(1) + " W"
        }
    }
    ControlPack {
        panel: root.panel
        Repeater {
            model: !Extras.hasPowerProfiles ? [] : [[PowerProfile.PowerSaver, "Power saver"], [PowerProfile.Balanced, "Balanced"]].concat(PowerProfiles.hasPerformanceProfile ? [[PowerProfile.Performance, "Performance"]] : [])
            ControlRow {
                required property var modelData
                required property int index
                panel: root.panel
                key: String(index + 1)
                live: PowerProfiles.profile === modelData[0]
                icon: live ? "check" : ""
                words: modelData[1]
                onUsed: PowerProfiles.profile = modelData[0]
            }
        }
    }
}
