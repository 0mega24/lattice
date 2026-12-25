import QtQuick
import qs.theme
import qs.components
import "../services/labels.js" as Labels

// The window that has the keys, on one slice of the bar: its program and its title, in the words of the clock and the date.
BarPiece {
    id: root
    property string name
    property string title
    property real most: 400
    readonly property string rest: Labels.bare(title, name)
    implicitWidth: Math.min(16 + Math.ceil(whoWide.advanceWidth) + 1 + (rest ? 9 + Math.ceil(whatWide.advanceWidth) : 0), most)
    // Measured apart: the labels are cut at the width that comes from this.
    TextMetrics {
        id: whoWide
        font: who.font
        text: root.name
    }
    TextMetrics {
        id: whatWide
        font: what.font
        text: root.rest
    }
    Label {
        id: who
        x: 8 + root.nudge
        height: parent.height
        width: Math.min(Math.ceil(whoWide.advanceWidth) + 1, root.width - 16)
        verticalAlignment: Text.AlignVCenter
        text: root.name
        weight: Font.Bold
        color: Colors.glassInk
        font.pixelSize: Theme.textBar
    }
    Label {
        id: what
        visible: root.rest !== "" && width > 24
        x: who.x + who.width + 8
        height: parent.height
        width: root.width - x - 8
        verticalAlignment: Text.AlignVCenter
        text: root.rest
        color: Colors.glassDim
        font.pixelSize: Theme.textBar
    }
}
