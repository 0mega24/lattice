import QtQuick
import qs.theme

// A flat piece with slanted sides (Theme.tan); its middle line is where the item says.
Rectangle {
    id: root
    property real tan: Theme.tan
    antialiasing: true
    transform: Matrix4x4 {
        matrix: Qt.matrix4x4(1, -root.tan, 0, root.tan * root.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    }
}
