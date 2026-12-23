import QtQuick
import Quickshell.Services.UPower

// The power profiles.
Column {
    id: root
    property var panel
    Repeater {
        model: root.panel?.panel.profiles ?? []
        ControlRow {
            required property var modelData
            required property int index
            panel: root.panel
            key: String(index + 1)
            icon: live ? "check" : ""
            live: PowerProfiles.profile === modelData
            words: modelData === PowerProfile.PowerSaver ? "Saver" : modelData === PowerProfile.Performance ? "Fast" : "Balanced"
            onUsed: PowerProfiles.profile = modelData
        }
    }
}
