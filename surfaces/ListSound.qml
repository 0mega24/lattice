pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Pipewire
import qs.config
import qs.services

// Where the sound goes, and how loud each program is.
Column {
    id: root
    property var panel
    Repeater {
        model: Audio.sinks
        ControlRow {
            required property var modelData
            required property int index
            panel: root.panel
            key: index < 9 ? String(index + 1) : ""
            icon: live ? "check" : ""
            live: modelData === Audio.sink
            words: modelData.description || modelData.name
            onUsed: Pipewire.preferredDefaultAudioSink = modelData
        }
    }
    // A program: a click mutes it; the line, the wheel and the arrows set it.
    Repeater {
        model: Audio.streams
        ControlRow {
            required property var modelData
            panel: root.panel
            icon: off ? "volume-x" : "volume"
            live: !off
            off: modelData.audio?.muted ?? false
            level: modelData.audio?.volume ?? 0
            words: modelData.properties["application.name"] || modelData.description || modelData.name
            onMoved: v => {
                if (modelData.audio)
                    modelData.audio.volume = Math.max(0, Math.min(1, v / 100));
            }
            onUsed: if (modelData.audio)
                modelData.audio.muted = !off
        }
    }
}
