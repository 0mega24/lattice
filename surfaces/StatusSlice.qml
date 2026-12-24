import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// One icon of the bar with its figure: a slice (Switches.all, by name), which opens into its piece of the ribbon.
BarPiece {
    id: root
    required property string name
    readonly property var what: Switches.all[name]
    signal pressed
    over: hand.containsMouse
    readonly property color tone: what.tone ?? Colors.ink
    implicitWidth: Math.max(implicitHeight, line.width + 2 * Config.barPad)
    Row {
        id: line
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: root.nudge
        height: parent.height
        spacing: 6
        Item {
            width: 17
            height: parent.height
            Icon {
                anchors.centerIn: parent
                name: root.what.icon
                size: 17
                color: root.tone
            }
        }
        Label {
            visible: text !== ""
            height: parent.height
            text: root.what.figure ?? ""
            font.pixelSize: Theme.textBar
            color: root.tone
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!root.what.more
            name: root.what.more?.[0] ?? ""
            color: root.what.more?.[1] ?? Colors.ink
        }
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.pressed()
        onWheel: w => {
            if (root.name === "levels")
                Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 5 : -5));
        }
    }
}
