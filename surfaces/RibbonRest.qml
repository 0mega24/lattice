import QtQuick
import qs.config
import qs.theme
import qs.components

// Beside a piece that is open alone: a slim slice for the others. Under the pointer its icon grows a little; a press, or `.`,
// makes the whole ribbon.
Item {
    id: root
    property var panel
    readonly property var goal: panel.goals[0]
    x: panel.start - (width + panel.gap) * panel.shown
    y: goal.y
    width: panel.slim
    height: Math.max(1, goal.h * panel.shown)
    opacity: Math.max(0, 2 * panel.shown - 1)
    Behavior on height {
        enabled: root.panel.shown === 1
        Unfold {}
    }
    Piece {
        anchors.fill: parent
        before: root.panel.side
        color: hand.containsMouse ? Colors.blend(root.panel.glass, Colors.accent, 0.18) : root.panel.glass
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
    Icon {
        anchors.centerIn: parent
        visible: !ShellState.altHeld
        name: "maximize"
        size: hand.containsMouse ? 22 : 18
        Behavior on size {
            NumberAnimation {
                duration: Motion.moderate1
            }
        }
        color: Colors.glassBright
    }
    Label {
        width: root.panel.slim
        height: parent.height
        visible: ShellState.altHeld
        horizontalAlignment: Text.AlignHCenter
        use: "key"
        text: "."
        font.pixelSize: root.panel.letters
        color: Colors.glassBright
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.alone = false
    }
}
