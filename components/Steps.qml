pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

// The rows of a column in a leaning piece follow its sides: each stands a little further left the lower it is, and stays upright.
Repeater {
    id: root
    // The slant (a tangent), and where in the column the middle of the piece is.
    property real slant: 0
    property real middle: 0
    property Item column
    // Only for the rows that come or go: an array makes all of them again for each one.
    model: ScriptModel {
        values: root.slant ? [...(root.column?.children ?? [])] : []
    }
    Item {
        id: one
        required property Item modelData
        // Its own place, before it is moved.
        property real own
        property bool ready: false
        Component.onCompleted: {
            own = modelData.x;
            ready = true;
        }
        Binding {
            target: one.modelData
            when: one.ready
            property: "x"
            value: one.own + root.slant * (root.middle - one.modelData?.y - one.modelData?.height / 2)
        }
    }
}
