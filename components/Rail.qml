import QtQuick
import qs.theme

// A scroll bar as a slim piece of its own, with the slant of the pieces beside it. `share` is how much of the
// list shows, `at` where that is (0 first, 1 last). A press or a drag asks for a place. Turn it for a level one.
Item {
    id: root
    property real slant: Theme.tanChosen
    property real share: 1
    property real at: 0
    // How far the bar goes on past both ends of the way.
    property real past: 0
    signal asked(real at)
    width: 10
    Piece {
        anchors.fill: parent
        anchors.topMargin: -root.past
        anchors.bottomMargin: -root.past
        before: root.slant
        radius: Math.min(Theme.radiusPiece, root.width / 2)
        color: Colors.glass
        edge: Colors.glassEdge
    }
    Piece {
        readonly property int inset: 3
        readonly property real room: root.height - 2 * inset
        width: root.width - 2 * inset
        height: Math.min(room, Math.max(24, room * root.share))
        y: inset + (room - height) * Math.max(0, Math.min(1, root.at))
        x: inset + (root.height / 2 - y - height / 2) * root.slant
        before: root.slant
        radius: Math.min(Theme.radiusPiece, width / 2)
        color: Colors.glassBright
        opacity: press.pressed || press.containsMouse ? 1 : 0.8
    }
    MouseArea {
        id: press
        // Wider than the bar, so it is easy to take.
        anchors.fill: parent
        anchors.leftMargin: -8
        anchors.rightMargin: -8
        // It lies along the slant, as what is drawn.
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(1, -root.slant, 0, root.slant * root.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        }
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function go(y) {
            root.asked(Math.max(0, Math.min(1, y / height)));
        }
        onPressed: m => go(m.y)
        onPositionChanged: m => {
            if (pressed)
                go(m.y);
        }
    }
}
