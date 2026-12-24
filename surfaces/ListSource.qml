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
    // The values stand below each other, cut at one place.
    readonly property real cut: Math.max(0, ...[...children].map(c => c.ends ?? 0))
    readonly property real wish: Math.max(0, ...[...children].map(c => c.wish ?? 0))
    Repeater {
        model: Audio.sinks.concat(Audio.sources)
        ControlRow {
            cut: root.cut
            required property var modelData
            required property int index
            readonly property int nth: modelData.isSink ? index : index - Audio.sinks.length
            panel: root.panel
            key: nth > 8 ? "" : modelData.isSink ? String(nth + 1) : "!@#$%^&*(".charAt(nth)
            icon: !modelData.isSink ? "mic" : /head|ear|bud|bluez/i.test(modelData.name + modelData.description) ? "headphones" : "speaker"
            live: modelData === (modelData.isSink ? Audio.sink : Audio.source)
            words: modelData.description || modelData.name
            about: live ? "in use" : ""
            onUsed: {
                if (modelData.isSink)
                    Pipewire.preferredDefaultAudioSink = modelData;
                else
                    Pipewire.preferredDefaultAudioSource = modelData;
            }
        }
    }
}
