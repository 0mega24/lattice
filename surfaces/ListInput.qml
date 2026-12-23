import QtQuick
import Quickshell.Services.Pipewire
import qs.services

// Where the sound comes from.
Column {
    id: root
    property var panel
    Repeater {
        model: Audio.sources
        ControlRow {
            required property var modelData
            required property int index
            panel: root.panel
            key: index < 9 ? String(index + 1) : ""
            icon: live ? "check" : ""
            live: modelData === Audio.source
            words: modelData.description || modelData.name
            onUsed: Pipewire.preferredDefaultAudioSource = modelData
        }
    }
}
