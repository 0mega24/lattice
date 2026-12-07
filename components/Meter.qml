import QtQuick
import qs.theme

// A segmented level: ten segments, filled from the start; the last one fills
// in part, so the value moves smoothly. Click, drag (1 % steps) or scroll (5 %)
// to set it; moved() reports the new value (0 to 1).
Item {
    id: root
    property real value: 0
    property int steps: 10
    property color fill: Colors.accent
    property bool vertical: false
    property bool interactive: true
    property real thickness: vertical ? 28 : 12
    signal moved(real value)

    // How many segments are full, with a fraction for the one in progress.
    readonly property real filled: Math.max(0, Math.min(1, value)) * steps
    implicitWidth: vertical ? thickness : 160
    implicitHeight: vertical ? 150 : thickness

    Grid {
        anchors.fill: parent
        columns: root.vertical ? 1 : root.steps
        rows: root.vertical ? root.steps : 1
        spacing: Theme.mini
        Repeater {
            model: root.steps
            Rectangle {
                required property int index
                // Vertical meters fill from the bottom.
                readonly property int step: root.vertical ? root.steps - 1 - index : index
                width: root.vertical ? root.width : (root.width - (root.steps - 1) * Theme.mini) / root.steps
                height: root.vertical ? (root.height - (root.steps - 1) * Theme.mini) / root.steps : root.height
                readonly property real part: Math.max(0, Math.min(1, root.filled - step))
                radius: 2
                color: Colors.layer3
                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    width: root.vertical ? parent.width : parent.width * parent.part
                    height: root.vertical ? parent.height * parent.part : parent.height
                    radius: 2
                    color: root.fill
                }
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        function valueAt(m) {
            const t = root.vertical ? 1 - m.y / height : m.x / width;
            return Math.max(0, Math.min(1, Math.round(t * 100) / 100));
        }
        onPressed: m => root.moved(valueAt(m))
        onPositionChanged: m => {
            if (pressed)
                root.moved(valueAt(m));
        }
        onWheel: w => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
