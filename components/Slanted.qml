import QtQuick
import qs.theme

// What is in it follows the cut of a piece that stands beside others: its lines stay level, each a little further left the lower it is.
// The middle stays where the item says. Words in it stand upright in an `Upright`.
Item {
    id: root
    property real cut: Theme.tanChosen
    transform: Matrix4x4 {
        matrix: Qt.matrix4x4(1, -root.cut, 0, root.cut * root.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    }
}
