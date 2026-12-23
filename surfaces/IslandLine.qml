import QtQuick
import qs.theme
import qs.components

// A name and what it is about, in one line. The name keeps its room.
Item {
    id: root
    property string name
    property string about
    property int letters
    property color ink: Colors.glassInk
    property color quiet: Colors.glassDim
    readonly property real need: 34 + first.implicitWidth + (about ? 12 + second.implicitWidth : 0)
    anchors.fill: parent
    Label {
        id: first
        x: 17
        width: Math.min(implicitWidth, root.width - 30)
        height: parent.height
        text: root.name
        textFormat: Text.PlainText
        weight: Font.Bold
        font.pixelSize: root.letters
        color: root.ink
    }
    Label {
        id: second
        x: first.x + first.width + 12
        width: Math.max(0, root.width - 13 - x)
        height: parent.height
        text: root.about
        textFormat: Text.PlainText
        font.pixelSize: root.letters
        color: root.quiet
    }
}
