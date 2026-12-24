pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme

// Modules of the bar in its middle: all of them on a display without the island, else those on one side of it.
Row {
    id: root
    property var bar
    property var names: []
    y: bar.groupY
    spacing: Theme.barInset
    opacity: Math.max(0, 1 - 3 * bar.out)
    enabled: bar.out === 0
    Repeater {
        id: ones
        model: root.names
        Loader {
            id: slot
            required property string modelData
            required property int index
            Binding {
                target: slot.item
                property: "opens"
                value: root.bar.last(ones, slot.index, -1)
                when: slot.item?.opens !== undefined
            }
            Binding {
                target: slot.item
                property: "closes"
                value: root.bar.last(ones, slot.index, 1)
                when: slot.item?.closes !== undefined
            }
            sourceComponent: root.bar.modules[modelData] ?? null
            // "plugin:<name>" loads plugins/<name>/Bar.qml (see plugins/README.md).
            source: modelData.startsWith("plugin:") ? Qt.resolvedUrl("../plugins/" + modelData.slice(7) + "/Bar.qml") : ""
            // A hidden module must not leave a gap in the row.
            visible: item?.shown ?? item?.visible ?? false
        }
    }
}
