import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.components

// The window that has the keys, on one slice of the bar: its icon and its title. Bar.qml gives it both.
BarPiece {
    id: root
    property string title
    property string icon
    property real most: 400
    implicitWidth: Math.min(line.implicitWidth + 2 * Theme.gap + 4, most)
    RowLayout {
        id: line
        anchors.fill: parent
        anchors.leftMargin: Theme.gap + 2
        anchors.rightMargin: Theme.gap + 2
        spacing: Theme.gap
        AppIcon {
            size: 16
            source: root.icon
        }
        Label {
            Layout.fillWidth: true
            text: Theme.clip(root.title)
            color: Colors.glassDim
            font.pixelSize: Theme.textBar
        }
    }
}
