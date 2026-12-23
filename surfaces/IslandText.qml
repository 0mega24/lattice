import QtQuick
import qs.config
import qs.theme
import qs.components

// Words in the island: one size, on the glass.
Label {
    height: parent.height
    textFormat: Text.PlainText
    font.pixelSize: Math.round(Config.islandText * Config.textScale)
    color: Colors.glassInk
}
