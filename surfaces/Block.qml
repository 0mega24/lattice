import QtQuick
import qs.components

// A Piece whose top and foot have the slant in place of its sides: up to the right for a positive one, as the pictures of the picker.
Item {
    id: root
    property real above: 0
    property real below: 0
    property real radius
    property color color
    Piece {
        anchors.centerIn: parent
        width: root.height
        height: root.width
        rotation: 90
        before: -root.above
        after: -root.below
        radius: root.radius
        color: root.color
    }
}
