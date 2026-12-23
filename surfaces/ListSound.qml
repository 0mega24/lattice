pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Pipewire
import qs.config
import qs.theme
import qs.services
import qs.components

// Where the sound goes, where it comes from, and how loud each program is.
Column {
    id: root
    spacing: 2
    property int letters
    Repeater {
        model: Audio.sinks
        ControlRow {
            required property var modelData
            required property int index
            key: index < 9 ? String(index + 1) : ""
            letters: root.letters
            icon: "volume"
            words: modelData.description || modelData.name
            on: modelData === Audio.sink
            onUsed: Pipewire.preferredDefaultAudioSink = modelData
        }
    }
    Repeater {
        model: Audio.sources
        ControlRow {
            required property var modelData
            required property int index
            key: "!@#$%^&*(".charAt(index)
            letters: root.letters
            icon: "mic"
            words: modelData.description || modelData.name
            on: modelData === Audio.source
            onUsed: Pipewire.preferredDefaultAudioSource = modelData
        }
    }
    Repeater {
        model: Audio.streams
        // A program: a click mutes it, the line, the wheel and the arrows set it.
        ControlRow {
            id: program
            required property var modelData
            readonly property bool adjusts: true
            readonly property bool off: modelData.audio?.muted ?? false
            readonly property real loud: modelData.audio?.volume ?? 0
            function adjusted(step) {
                set(100 * loud + 5 * step);
            }
            function set(percent) {
                if (modelData.audio)
                    modelData.audio.volume = Math.max(0, Math.min(1, percent / 100));
            }
            letters: root.letters
            icon: off ? "volume-x" : "app-window"
            words: modelData.properties["application.name"] || modelData.description || modelData.name
            about: off ? "off" : Math.round(100 * loud)
            onUsed: if (modelData.audio)
                modelData.audio.muted = !off
            ControlLine {
                x: 40
                width: parent.width - 52
                y: parent.height - 5
                value: program.loud
                tone: program.off ? Colors.glassFaint : Colors.glassBright
                onMoved: v => program.set(v)
            }
        }
    }
}
