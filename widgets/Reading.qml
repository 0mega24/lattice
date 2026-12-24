import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services
import qs.theme

// One reading on the wallpaper: its name, what `mark` draws, its figure and one more. The readings of all widgets share
// their columns, so two widgets above each other are one table.
RowLayout {
    id: root

    property string name
    property string figure
    property string extra: ""
    property color tone: Colors.wallInk
    property color extraTone: Colors.wallDim
    property var values: [] // the last readings, as a line
    default property alias mark: mark.data

    spacing: 16

    Words {
        Layout.preferredWidth: 128 * Config.textScale
        text: root.name
    }

    Item {
        id: mark

        implicitWidth: 150
        implicitHeight: 22

        Sparkline {
            anchors.fill: parent
            visible: root.values.length > 0
            values: root.values
            capacity: SystemStats.points
            color: Colors.wallBright
            filled: false
            // No glide: it would redraw this surface every frame, all day.
            interval: 0
        }

    }

    Words {
        Layout.preferredWidth: 60 * Config.textScale
        horizontalAlignment: Text.AlignRight
        bold: true
        text: root.figure
        color: root.tone
    }

    Words {
        Layout.preferredWidth: 32 * Config.textScale
        horizontalAlignment: Text.AlignRight
        text: root.extra
        color: root.extraTone
    }

}
