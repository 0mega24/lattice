import QtQuick
import qs.theme

// A flat piece with round corners whose left and right side each have their own slant (a tangent, as Theme.tan);
// 0 is upright. The middle line is where the item says.
Item {
    id: root
    property real before: 0
    property real after: before
    property real radius: Theme.radiusPiece
    property color color
    ShaderEffect {
        readonly property real lean: Math.ceil(Math.max(Math.abs(root.before), Math.abs(root.after)) * root.height / 2) + 1
        property vector2d full: Qt.vector2d(width, height)
        property vector2d body: Qt.vector2d(root.width, root.height)
        property real before: root.before
        property real after: root.after
        property real radius: root.radius
        property color fill: root.color
        x: -lean
        width: root.width + 2 * lean
        height: root.height
        visible: root.width > 1 && root.height > 1
        fragmentShader: Qt.resolvedUrl("shaders/piece.frag.qsb")
    }
}
