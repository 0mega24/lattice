pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs.config
import qs.theme
import qs.services
import qs.components

Panel {
    crumb: "controls"
    title: "sound"
    implicitWidth: Theme.panelRegular
    keys: (Audio.sinks.length ? [["1-9", "output"]] : []).concat(Audio.sources.length ? [["⇧1-9", "input"]] : []).concat([["⌫", "back"]])

    PwObjectTracker {
        objects: Audio.sinks.concat(Audio.sources)
    }
    Label {
        text: "OUTPUT"
        Layout.leftMargin: 10
        Layout.topMargin: 4
        mono: true
        font.pixelSize: Theme.textHint
        font.letterSpacing: 1
        color: Colors.faint
    }
    Repeater {
        model: Audio.sinks.slice(0, 9)
        Entry {
            required property var modelData
            required property int index
            key: String(index + 1)
            icon: "volume"
            label: modelData.description || modelData.name
            selected: modelData === Audio.sink
            onActivated: Pipewire.preferredDefaultAudioSink = modelData
        }
    }
    Label {
        text: "INPUT"
        Layout.leftMargin: 10
        Layout.topMargin: 8
        mono: true
        font.pixelSize: Theme.textHint
        font.letterSpacing: 1
        color: Colors.faint
    }
    Repeater {
        model: Audio.sources.slice(0, 9)
        Entry {
            required property var modelData
            required property int index
            key: "!@#$%^&*(".charAt(index)
            icon: "mic"
            label: modelData.description || modelData.name
            selected: modelData === Audio.source
            onActivated: Pipewire.preferredDefaultAudioSource = modelData
        }
    }
}
