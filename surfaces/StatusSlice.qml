import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// One icon of the status line, with its figure: a slice of the bar (Switches.all, by name). In the bar all the time, or come out
// beside those with the controls. A switch that is on is filled; one whose section is open has the ground of what is chosen.
BarPiece {
    id: root
    required property string name
    readonly property var what: Switches.all[name]
    readonly property bool filled: !what.sheet && what.on === true
    // The controls are open: the keys work.
    property bool awake: false
    // The keys are on this switch.
    property bool focused: false
    signal pressed
    over: hand.containsMouse || focused
    fill: filled ? what.fill ?? Colors.glassBright : ground
    readonly property color tone: filled ? Colors.raised : chosen ? Colors.glassInk : what.tone ?? Colors.ink
    implicitWidth: Math.max(implicitHeight, line.width + 2 * Config.barPad)
    Row {
        id: line
        anchors.centerIn: parent
        height: parent.height
        spacing: 6
        Item {
            width: 17
            height: parent.height
            Icon {
                anchors.centerIn: parent
                visible: !mark.visible
                name: root.what.icon
                size: 17
                color: root.tone
            }
            // While alt is held each one shows its key in the place of its icon.
            Label {
                id: mark
                anchors.centerIn: parent
                visible: root.awake && ShellState.altHeld
                use: "key"
                text: root.what.key
                font.pixelSize: Theme.textBar
                color: root.filled ? Colors.raised : Colors.glassBright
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
    // On a filled one the ground cannot show the keys.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 5
        width: 12
        height: 2
        color: Colors.raised
        visible: root.focused && root.filled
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
