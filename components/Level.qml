import QtQuick
import qs.theme

// How full something is: a thin solid bar.
Rectangle {
    id: root
    property real value: 0
    property color fill: Colors.accent
    implicitHeight: 6
    radius: 2
    color: Colors.layer3
    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, root.value))
        height: parent.height
        radius: 2
        color: root.fill
        Behavior on width {
            Anim {}
        }
    }
}
