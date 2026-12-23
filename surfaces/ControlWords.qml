import QtQuick
import qs.config
import qs.theme
import qs.components

// What a control is, and below it how it stands now.
Item {
    id: root
    property string words
    property string about
    property string key
    property int letters
    readonly property bool has: name.has
    height: 2 * line
    readonly property int line: Math.round(letters * 1.4)
    KeyText {
        id: name
        width: parent.width
        height: root.about ? root.line : parent.height
        words: root.words
        key: root.key
        weight: Font.DemiBold
        font.pixelSize: root.letters
        color: Colors.glassInk
        litColor: Colors.glassBright
    }
    Label {
        y: root.line
        width: parent.width
        height: root.line
        text: root.about
        textFormat: Text.PlainText
        font.pixelSize: root.letters
        color: Colors.glassDim
    }
}
