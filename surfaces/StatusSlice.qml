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
    content: line.width
    Row {
        id: line
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: root.nudge
        height: parent.height
        spacing: Theme.barSpace
        opacity: root.told ? 0 : 1
        Behavior on opacity {
            Anim {
                duration: Motion.fast2
            }
        }
        Item {
            width: Theme.barIcon
            height: parent.height
            Icon {
                anchors.centerIn: parent
                name: root.what.icon
                size: Theme.barIcon
                color: root.tone
            }
        }
        Label {
            visible: text !== ""
            // The names beside the open columns have the number.
            opacity: root.chosen && root.name === "levels" ? 0 : 1
            height: parent.height
            textFormat: Text.StyledText
            text: Theme.digits(root.what.figure ?? "")
            font.pixelSize: Theme.textBar
            color: root.tone
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!root.what.more
            opacity: root.bar.island.sign === root.what.more?.[0] ? 0 : 1
            name: root.what.more?.[0] ?? ""
            size: Theme.barIcon
            color: root.what.more?.[1] ?? Colors.ink
        }
    }
    BarHand {
        id: hand
        onClicked: root.pressed()
        onDoubleClicked: root.pressedTwice()
        onWheel: w => {
            if (root.name === "levels")
                Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 5 : -5));
        }
    }
}
