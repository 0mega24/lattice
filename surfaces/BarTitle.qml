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
    // Where the title has no room there is none kept for it either.
    readonly property real alone: wideBefore + wideAfter + Math.ceil(whoWide.advanceWidth) + 1
    readonly property real needs: Math.ceil(whatWide.advanceWidth) + 1
    readonly property bool both: rest !== "" && most - alone - 2 * Theme.barSpace >= Math.min(24, needs)
    implicitWidth: Math.min(alone + (both ? 2 * Theme.barSpace + needs : 0), most)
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
        x: root.wideBefore
        height: parent.height
        width: Math.min(Math.ceil(whoWide.advanceWidth) + 1, root.width - root.wideBefore - root.wideAfter)
        verticalAlignment: Text.AlignVCenter
        text: root.name
        weight: Font.Bold
        color: Colors.glassInk
        font.pixelSize: Theme.textBar
    }
    Label {
        id: what
        visible: root.both
        x: who.x + who.width + 2 * Theme.barSpace
        height: parent.height
        width: root.width - x - root.wideAfter
        verticalAlignment: Text.AlignVCenter
        text: root.rest
        color: Colors.glassDim
        font.pixelSize: Theme.textBar
    }
}
