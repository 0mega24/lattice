import QtQuick
import qs.theme

// A scroll bar: a quiet upright bar along the edge of its list. `share` is how much of the list shows,
// `at` where that is (0 first, 1 last). A press or a drag asks for a place.
Item {
    id: root
    property real share: 1
    property real at: 0
    signal asked(real at)
    width: 4
    Rectangle {
        anchors.fill: parent
        radius: 2
        color: Colors.glassInk
        opacity: 0.12
    }
    Rectangle {
        width: parent.width
        height: Math.min(parent.height, Math.max(24, parent.height * root.share))
        y: (parent.height - height) * Math.max(0, Math.min(1, root.at))
        radius: 2
        color: Colors.glassInk
        opacity: press.pressed ? 0.95 : press.containsMouse ? 0.8 : 0.55
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.fast2
            }
        }
    }
    MouseArea {
        id: press
        // Wider than the bar, so it is easy to take.
        anchors.fill: parent
        anchors.leftMargin: -10
        anchors.rightMargin: -10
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
