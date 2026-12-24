import QtQuick
import qs.config
import qs.theme
import qs.components

// A level in the dashboard, in the width of its place.
Gauge {
    id: root
    property color tone: Colors.glassChosen
    width: parent?.width ?? 0
    height: Math.round(14 * Config.textScale)
    color: tone
    Behavior on value {
        Glide {}
    }
}
