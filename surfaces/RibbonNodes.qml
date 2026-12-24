pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// The devices sound can go to, or come from: a box with its name on top.
RibbonSheet {
    id: root
    property string title
    property var nodes: []
    property var used: null
    property bool input: false
    signal picked(var node)
    visible: nodes.length > 0
    RibbonRow {
        panel: root.panel
        told: true
        strong: true
        icon: root.input ? "mic" : "volume"
        words: root.title
    }
    Repeater {
        model: root.nodes
        RibbonRow {
            required property var modelData
            required property int index
            panel: root.panel
            key: index > 8 ? "" : root.input ? "!@#$%^&*(".charAt(index) : String(index + 1)
            live: modelData === root.used
            icon: root.input ? "mic" : /head|ear|bud|bluez/i.test(modelData.name + modelData.description) ? "headphones" : "speaker"
            words: Audio.nameOf(modelData)
            onUsed: root.picked(modelData)
        }
    }
}
