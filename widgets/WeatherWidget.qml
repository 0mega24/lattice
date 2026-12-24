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
    readonly property real k: Config.textScale
    spacing: Math.round(16 * k)
    RowLayout {
        spacing: Math.round(14 * root.k)
        Words {
            text: Weather.ready ? Weather.degrees(Weather.temperature) : ""
            bold: true
            font.pixelSize: Math.round(64 * root.k)
        }
        ColumnLayout {
            spacing: 2
            Icon {
                name: Weather.icon
                size: Math.round(26 * root.k)
                color: Colors.wallBright
            }
            Words {
                text: Weather.summary
                bold: true
            }
            Words {
                text: Weather.place
                color: Colors.wallDim
            }
        }
    }
    RowLayout {
        spacing: Math.round(22 * root.k)
        visible: Weather.hours.length > 1
        Repeater {
            // Every second hour, as in the dashboard.
            model: Math.min(6, Math.floor((Weather.hours.length - 1) / 2))
            ColumnLayout {
                id: hour
                required property int index
                readonly property var info: Weather.hours[1 + index * 2]
                spacing: Math.round(4 * root.k)
                Words {
                    Layout.alignment: Qt.AlignHCenter
                    text: Weather.hour(hour.info?.at ?? 0)
                    color: Colors.wallDim
                }
                Icon {
                    Layout.alignment: Qt.AlignHCenter
                    name: hour.info?.icon ?? "cloud"
                    size: Math.round(18 * root.k)
                    color: Colors.wallInk
                }
                Words {
                    Layout.alignment: Qt.AlignHCenter
                    text: Weather.degrees(hour.info?.temperature ?? 0)
                    bold: true
                }
            }
        }
    }
}
