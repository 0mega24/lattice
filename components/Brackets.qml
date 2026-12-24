import QtQuick
import qs.theme

// What is chosen on the desktop: a bracket at each corner, as around an area of a screenshot. No box.
Item {
    id: root
    property color color: Colors.accent
    readonly property real arm: Math.min(22, width / 3, height / 3)
    Repeater {
        model: 4
        Item {
            id: corner
            required property int index
            readonly property bool far: index % 2 === 1
            readonly property bool low: index > 1
            x: far ? root.width - width : 0
            y: low ? root.height - height : 0
            width: root.arm
            height: root.arm
            clip: true
            Rectangle {
                x: -corner.x
                y: -corner.y
                width: root.width
                height: root.height
                radius: Theme.radiusRow
                color: "transparent"
                border.width: 3
                border.color: root.color
            }
        }
    }
}
