import QtQuick
import qs.config
import qs.theme
import qs.components

// One sheet of glass that holds rows. What stands on it has no ground of its own: only the chosen one has.
Item {
    id: root
    default property alias rows: column.data
    readonly property real edge: 6
    implicitHeight: column.height + 2 * edge
    height: implicitHeight
    Piece {
        anchors.fill: parent
        color: Colors.glass
    }
    Column {
        id: column
        x: root.edge
        y: root.edge
        width: parent.width - 2 * root.edge
    }
}
