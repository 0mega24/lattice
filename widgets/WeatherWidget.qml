pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// The weather now and in the next hours, when a place is set (settings, general).
ColumnLayout {
    id: root
    readonly property bool ready: Weather.ready
    spacing: 8
    Heading {
        Layout.preferredWidth: 208 * Config.textScale
        text: Weather.place || "Weather"
    }
    RowLayout {
        spacing: 12
        Label {
            text: Weather.ready ? Math.round(Weather.temperature) + "°" : "–"
            font.pixelSize: 34
            font.weight: Font.DemiBold
        }
        Label {
            Layout.fillWidth: true
            text: Weather.ready ? Weather.summary : "no place is set"
            color: Colors.dim
        }
        Glyph {
            text: Weather.glyph
            size: 26
            color: Colors.accent
        }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: Weather.next.length > 0
        Repeater {
            model: Weather.next
            ColumnLayout {
                id: hour
                required property real modelData
                required property int index
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: "+" + (hour.index + 1) + "h"
                    font.pixelSize: Theme.textHint
                    color: Colors.faint
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: Math.round(hour.modelData) + "°"
                    font.pixelSize: Theme.textSmall
                }
            }
        }
    }
}
