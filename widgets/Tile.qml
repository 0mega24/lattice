import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.components

// One reading on the wallpaper: a leaning gauge, its figure as large as the date, and what it is.
RowLayout {
    id: root
    property real level: 0
    property string figure
    property string words
    // What is said after the words, in a tone of its own.
    property string extra
    property color extraTone: Colors.wallDim
    property color tone: Colors.wallBright
    readonly property real k: Config.textScale
    spacing: Math.round(12 * k)
    Gauge {
        Layout.preferredWidth: Math.round(12 * root.k)
        Layout.preferredHeight: Math.round(58 * root.k)
        tall: true
        slant: Theme.tanChosen
        radius: Theme.radiusChip
        // No bar between the two: at this size a low level would look like a letter.
        thick: 0
        gap: 1.5
        value: root.level
        color: root.tone
        rest: Colors.alpha(Colors.wallInk, 0.28)
        mark: Colors.wallInk
    }
    ColumnLayout {
        spacing: 0
        Words {
            text: root.figure
            // Room for two digits: nothing beside it moves when it changes.
            reserve: /^\d$/.test(text) ? "00" : text
            horizontalAlignment: Text.AlignLeft
            bold: true
            font.pixelSize: Math.round(32 * root.k)
        }
        RowLayout {
            spacing: Math.round(6 * root.k)
            Words {
                text: root.words
                color: Colors.wallDim
            }
            Words {
                visible: text !== ""
                text: root.extra
                reserve: text.replace(/^\d(?=\D|$)/, "00")
                horizontalAlignment: Text.AlignLeft
                color: root.extraTone
            }
        }
    }
}
