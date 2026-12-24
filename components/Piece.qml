import QtQuick
import qs.theme

// A flat piece with round corners whose left and right side each have their own slant (a tangent, as Theme.tan);
// 0 is upright. The middle line is where the item says.
Item {
    id: root
    property real before: 0
    property real after: before
    property real radius: Theme.radiusPiece
    // The corners of the left and of the right side, where they differ: small ones make a cut of an even width.
    property real radiusBefore: radius
    property real radiusAfter: radius
    property color color
    // A quiet line along the outline, as windows have; none on what lies inside another piece.
    property color edge: "transparent"
    ShaderEffect {
        readonly property real lean: Math.ceil(Math.max(Math.abs(root.before), Math.abs(root.after)) * root.height / 2) + 1
        property vector2d full: Qt.vector2d(width, height)
        property vector2d body: Qt.vector2d(root.width, root.height)
        property real before: root.before
        property real after: root.after
        property real radius: root.radiusBefore
        property real radiusAfter: root.radiusAfter
        property color fill: root.color
        property color edge: root.edge
        property real thick: 1
        // One px of room around it, so an edge that leans is as smooth as the others.
        x: -lean
        y: -1
        width: root.width + 2 * lean
        height: root.height + 2
        visible: root.width > 1 && root.height > 1
        fragmentShader: Qt.resolvedUrl("shaders/sides.frag.qsb")
    }
}
