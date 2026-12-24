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
    readonly property var battery: panel.panel.battery
    readonly property bool charging: panel.panel.charging
    readonly property real seconds: charging ? battery.timeToFull : battery.timeToEmpty

    ControlRow {
        panel: root.panel
        told: true
        icon: "battery"
        tone: Qt.colorEqual(root.panel.panel.chargeTone, Colors.ink) ? Colors.glassBright : root.panel.panel.chargeTone
        words: root.charging ? "Charging" : "Battery"
        about: Math.round(root.panel.panel.charge * 100) + " %"
    }
    ControlRow {
        panel: root.panel
        told: true
        visible: root.seconds > 0
        icon: "clock"
        words: root.charging ? "Full in" : "Lasts"
        about: Math.floor(root.seconds / 3600) + " h " + Math.floor(root.seconds / 60) % 60 + " min"
    }
    ControlRow {
        panel: root.panel
        told: true
        visible: Math.abs(root.battery.changeRate) > 0.05
        icon: "activity"
        words: root.charging ? "Loads with" : "Uses"
        about: Math.abs(root.battery.changeRate).toFixed(1) + " W"
    }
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
