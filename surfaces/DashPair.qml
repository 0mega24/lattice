import QtQuick
import qs.config
import qs.theme
import qs.components

// A name on the left, what it is now on the right.
Upright {
    id: root
    property string name
    property string value
    property color tone: Colors.glassInk
    height: Math.round(30 * Config.textScale)
    DashText {
        width: parent.width - fact.width - 8
        height: parent.height
        text: root.name
    }
    DashText {
        id: fact
        x: parent.width - width
        height: parent.height
        text: root.value
        weight: Font.Bold
        color: root.tone
    }
}
