pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// The weather now and in the next hours, when a place is set (settings, general).
ColumnLayout {
    readonly property bool ready: Weather.ready
    spacing: 6
    RowLayout {
        spacing: 12
        Glyph {
            text: Weather.glyph
            size: 28
            color: Colors.wallBright
        }
        Words {
            text: Weather.ready ? Math.round(Weather.temperature) + "°" : ""
            bold: true
            font.pixelSize: 28 * Config.textScale
        }
        Words {
            text: Weather.summary + (Weather.place ? ", " + Weather.place : "")
        }
    }
    RowLayout {
        spacing: 16
        visible: Weather.next.length > 0
        Repeater {
            model: Weather.next
            RowLayout {
                id: hour
                required property real modelData
                required property int index
                spacing: 6
                Words {
                    text: "+" + (hour.index + 1) + "h"
                    color: Colors.wallDim
                }
                Words {
                    bold: true
                    text: Math.round(hour.modelData) + "°"
                }
            }
        }
    }
}
