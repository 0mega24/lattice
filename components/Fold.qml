import QtQuick
import QtQuick.Layouts
import qs.theme

// The line under a folded list: how many parts it leaves out. A click does what the key does.
RowLayout {
    id: root
    property int hidden: 0
    property string what
    property string note
    property bool open: false
    signal toggled
    visible: hidden > 0 || open
    spacing: 8
    Label {
        text: root.open ? "Show less" : root.hidden + " more " + root.what + (root.hidden === 1 ? "" : "s") + ", " + root.note
        color: mouse.containsMouse ? Colors.ink : Colors.dim
        font.pixelSize: Theme.textSmall + 1
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggled()
        }
    }
    KeyChip {
        key: "o"
    }
}
