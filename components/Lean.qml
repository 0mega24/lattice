import QtQuick

// What is in it leans as a piece between two others does that stand above each other: its sides stay upright, its lines rise to the
// right by `rise` (a tangent, as Theme.tanChosen). The middle stays where the item says.
Item {
    id: root
    property real rise: 0
    transform: Matrix4x4 {
        matrix: Qt.matrix4x4(1, 0, 0, 0, -root.rise, 1, 0, root.rise * root.width / 2, 0, 0, 1, 0, 0, 0, 0, 1)
    }
}
