import QtQuick
import QtQuick.Layouts
import qs.config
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
