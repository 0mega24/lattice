import QtQuick
import qs.config
import qs.theme

// The line of keys at the foot of a panel: [[key, what it does], ...].
Item {
    id: root
    property var keys: []
    // What a click on a hint does, by key.
    property var run: ({})
    property alias spacing: flow.spacing
    implicitHeight: flow.implicitHeight
    // The keys are hidden: say how to see them.
    Label {
        text: "hold alt for the keys"
        height: 18
        font.pixelSize: Theme.textHint
        color: Colors.faint
        visible: Config.keyLabels === "alt" && !ShellState.altHeld
    }
    Flow {
        id: flow
        width: parent.width
        spacing: 14
        Repeater {
            model: root.keys
            KeyHint {
                required property var modelData
                key: modelData[0]
                text: modelData[1]
                run: root.run[key] ?? null
            }
        }
    }
}
