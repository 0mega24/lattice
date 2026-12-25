import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// One icon of the bar with its figure: a slice (Switches.all, by name), which opens into its piece of the ribbon.
BarPiece {
    id: root
    required property string name
    required property var bar
    readonly property var what: Switches.all[name]
    signal pressed
    signal pressedTwice
    over: hand.containsMouse
    // Its piece is open alone, below it.
    chosen: ShellState.panel === "controls" && ShellState.alone && ShellState.section === name && ShellState.sameScreen(ShellState.screen, QsWindow.window?.screen)
    // The island says it now, larger.
    readonly property bool told: bar.island.sign === what.icon
    readonly property color tone: what.tone ?? Colors.ink
    implicitWidth: line.width + wideBefore + wideAfter
    Row {
        id: line
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: root.nudge
        height: parent.height
        spacing: 6
        opacity: root.told ? 0 : 1
        Behavior on opacity {
            Anim {
                duration: Motion.fast2
            }
        }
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
            // The names beside the open columns have the number.
            opacity: root.chosen && root.name === "levels" ? 0 : 1
            height: parent.height
            text: root.what.figure ?? ""
            // Two digits at least: the others do not move when it changes.
            reserve: /^\d$/.test(text) ? "00" : text
            horizontalAlignment: Text.AlignLeft
            font.pixelSize: Theme.textBar
            color: root.tone
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!root.what.more
            opacity: root.bar.island.sign === root.what.more?.[0] ? 0 : 1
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
        onDoubleClicked: root.pressedTwice()
        onWheel: w => {
            if (root.name === "levels")
                Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 5 : -5));
        }
    }
}
