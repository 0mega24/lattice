import QtQuick
import qs.theme

// A thin mark with slanted sides; its middle line is where the item says.
Rectangle {
    id: root
    property real tan: Theme.tanChosen
    antialiasing: true
    transform: Matrix4x4 {
        matrix: Qt.matrix4x4(1, -root.tan, 0, root.tan * root.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    }
}
