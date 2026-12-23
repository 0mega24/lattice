import QtQuick
import qs.theme

// A small flat piece with slanted sides (Theme.tan); its middle line is where the item says.
Rectangle {
    id: root
    property real tan: Theme.tan
    antialiasing: true
    radius: Math.min(Theme.radiusPiece, 4, width / 2, height / 2)
    transform: Matrix4x4 {
        matrix: Qt.matrix4x4(1, -root.tan, 0, root.tan * root.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    }
}
