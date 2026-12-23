import QtQuick
import qs.theme

// The line of a level: click or drag sets it, in percent.
Rectangle {
    id: root
    property real value
    property color tone: Colors.glassBright
    signal moved(real percent)
    // A hand is on it.
    signal held
    height: 3
    color: Colors.alpha(Colors.glassInk, 0.3)
    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, root.value))
        height: parent.height
        color: root.tone
    }
    MouseArea {
        anchors.fill: parent
        anchors.margins: -10
        cursorShape: Qt.PointingHandCursor
        // A list below it must not take the drag.
        preventStealing: true
        function set(x) {
            root.moved(100 * Math.max(0, Math.min(1, (x - 10) / root.width)));
        }
        onPressed: m => {
            root.held();
            set(m.x);
        }
        onPositionChanged: m => set(m.x)
    }
}
