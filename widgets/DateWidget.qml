import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services

// The day in full, and the weather when a place is set.
ColumnLayout {
    readonly property bool ready: true
    spacing: 2
    Words {
        text: Qt.formatDate(Clock.date, "dddd, d MMMM")
        bold: true
        font.pixelSize: 24 * Config.textScale
    }
    Words {
        visible: Weather.ready
        text: Math.round(Weather.temperature) + "°, " + Weather.summary
        font.pixelSize: 17 * Config.textScale
        color: Colors.wallDim
    }
}
