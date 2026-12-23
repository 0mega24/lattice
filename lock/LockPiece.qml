import QtQuick

// A piece of glass with round corners and slanted sides, as components/Piece.qml: the lock has its own config root.
Item {
    id: root
    // The slant of the left and the right side, as tangents. The middle line is where the item says.
    property real before: 0
    property real after: 0
    ShaderEffect {
        readonly property real lean: Math.ceil(Math.max(Math.abs(root.before), Math.abs(root.after)) * root.height / 2) + 1
        property vector2d full: Qt.vector2d(width, height)
        property vector2d body: Qt.vector2d(root.width, root.height)
        property real before: root.before
        property real after: root.after
        property real radius: LockTheme.settings.pieceRadius ?? 14
        property color fill: LockTheme.glass
        // No outline: the blur and the tone are enough.
        property color edge: "transparent"
        property real thick: 0
        x: -lean
        width: root.width + 2 * lean
        height: root.height
        visible: root.width > 1 && root.height > 1
        fragmentShader: Qt.resolvedUrl("pane.frag.qsb")
    }
}
