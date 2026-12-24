import QtQuick
import qs.config
import qs.theme
import qs.components

// Words in the dashboard: one size, on the glass.
Label {
    textFormat: Text.PlainText
    maximumLineCount: 1
    font.pixelSize: Math.round(Config.controlsText * Config.textScale)
    color: Colors.glassInk
}
