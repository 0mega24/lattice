pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Pipewire
import qs.config
import qs.services

// Where the sound goes and where it comes from. Outputs have the numbers, inputs the numbers with shift.
Column {
    id: root
    property var panel
    spacing: panel.gap
    Repeater {
        model: Audio.sinks.concat(Audio.sources)
        ControlRow {
            required property var modelData
            required property int index
            readonly property int nth: modelData.isSink ? index : index - Audio.sinks.length
            panel: root.panel
            key: nth > 8 ? "" : modelData.isSink ? String(nth + 1) : "!@#$%^&*(".charAt(nth)
            icon: live ? "check" : ""
            live: modelData === (modelData.isSink ? Audio.sink : Audio.source)
            words: modelData.description || modelData.name
            about: modelData.isSink ? "output" : "input"
            onUsed: {
                if (modelData.isSink)
                    Pipewire.preferredDefaultAudioSink = modelData;
                else
                    Pipewire.preferredDefaultAudioSource = modelData;
            }
        }
    }
}
