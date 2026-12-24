import QtQuick
import qs.config
import qs.theme
import qs.components

// A level: a piece cut in two at its value. The cut follows the sides of the dashboard.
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
    Rectangle {
        id: used
        width: Math.max(height / 3, (root.width - 4) * root.at)
        height: parent.height
        radius: Theme.radiusChip
        color: root.tone
    }
    Rectangle {
        x: used.width + 4
        width: Math.max(0, root.width - x)
        height: parent.height
        visible: width > 2
        radius: Theme.radiusChip
        color: Colors.alpha(Colors.glassInk, 0.14)
    }
}
