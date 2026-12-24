pragma ComponentBehavior: Bound
import QtQuick
import qs.theme
import qs.services

// Bars that move with what plays. The newest level is in the middle and ripples outwards; each bar has its own share of it, so the
// shape varies. While nothing plays they lie flat.
Row {
    id: root
    property bool live: false
    property int count: 5
    property int thick: 3
    property color color: Colors.accent
    readonly property bool moves: live && Media.playing && Audio.audible && Audio.rate > 0
    spacing: 2
    Uses {
        on: root.live
        count: by => Audio.meterUsers += by
    }
    Repeater {
        model: root.count
        // A box of one size around each, so a step lays nothing out again.
        Item {
            id: box
            required property int index
            readonly property real middle: (root.count - 1) / 2
            // 0 in the middle, 4 at both ends: Audio.levels has five.
            readonly property real far: middle > 0 ? Math.abs(index - middle) / middle * 4 : 0
            readonly property real inner: Audio.levels[Math.floor(far)] ?? 0
            readonly property real outer: Audio.levels[Math.ceil(far)] ?? 0
            readonly property real share: 0.55 + 0.45 * Math.abs(Math.sin(index * 2.3 + 1))
            readonly property real level: (inner + (outer - inner) * (far % 1)) * share * (1 - far * 0.1)
            width: root.thick
            height: root.height
            Rectangle {
                width: parent.width
                // Still while hidden: an unseen change of size also draws a frame.
                height: root.thick + (root.height - root.thick) * (root.moves ? box.level : 0)
                anchors.bottom: parent.bottom
                radius: Math.min(1.5, width / 3)
                color: root.color
            }
        }
    }
}
