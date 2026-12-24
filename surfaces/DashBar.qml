import QtQuick
import qs.config
import qs.theme
import qs.components

// A level: one bar, filled up to a line at its value.
Item {
    id: root
    property real value: 0
    property color tone: Colors.glassChosen
    width: parent?.width ?? 0
    height: Math.round(14 * Config.textScale)
    readonly property real part: Math.max(0, Math.min(1, value))
    property real at: part
    Behavior on at {
        Glide {}
    }
    readonly property real round: Math.min(Theme.radiusChip, height / 2)
    Rectangle {
        anchors.fill: parent
        radius: root.round
        color: Colors.alpha(Colors.glassInk, 0.14)
    }
    // The same bar, seen as far as the value.
    Item {
        width: root.width * root.at
        height: parent.height
        clip: true
        Rectangle {
            width: root.width
            height: parent.height
            radius: root.round
            color: root.tone
        }
    }
    Rectangle {
        x: Math.max(0, Math.min(root.width - width, root.width * root.at - width / 2))
        width: 3
        height: parent.height
        radius: 1.5
        color: Colors.glassBright
    }
}
