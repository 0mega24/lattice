import QtQuick
import qs.config
import qs.theme
import qs.components

// Beside a piece that is open alone: a slim slice for the others. Under the pointer it says what it is; a press, or `.`, makes the
// whole ribbon.
Item {
    id: root
    property var panel
    readonly property var goal: panel.goals[0]
    property real said: hand.containsMouse ? 1 : 0
    Behavior on said {
        Unfold {}
    }
    x: panel.start - (width + panel.gap) * panel.shown
    y: goal.y
    width: panel.slim + (words.implicitWidth + 14) * said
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
        x: (root.panel.slim - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        visible: !ShellState.altHeld
        name: "maximize"
        size: 18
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
    Label {
        id: words
        x: root.panel.slim
        height: parent.height
        opacity: Math.max(0, 2 * root.said - 1)
        text: Tr.t("ribbon.rest")
        font.pixelSize: root.panel.letters
        color: Colors.glassInk
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.alone = false
    }
}
