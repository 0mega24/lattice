import QtQuick
import qs.theme

// A segmented level: ten steps, filled from the start. Click, drag or scroll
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

    readonly property int filled: Math.round(Math.max(0, Math.min(1, value)) * steps)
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
                radius: 2
                color: step < root.filled ? root.fill : Colors.layer3
                Behavior on color {
                    ColorAnimation {
                        duration: Motion.fast1
                    }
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
            return Math.max(0, Math.min(1, Math.ceil(t * root.steps) / root.steps));
        }
        onPressed: m => root.moved(valueAt(m))
        onPositionChanged: m => {
            if (pressed)
                root.moved(valueAt(m));
        }
        onWheel: w => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 1 : -1) / root.steps)))
    }
}
