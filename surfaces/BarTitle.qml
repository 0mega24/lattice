import QtQuick
import qs.config
import qs.theme
import qs.components

// The window that has the keys, on one slice of the bar: its program and its title, in the words of the clock and the date.
BarPiece {
    id: root
    property string name
    property string title
    property real most: 400
    // Programs put a sign of what they do before their title, and their own name into it: neither says anything here.
    readonly property string rest: {
        const words = title.replace(/^[^\p{L}\p{N}(\[/~"']+/u, "").trim();
        return words.toLowerCase() === name.toLowerCase() ? "" : words;
    }
    implicitWidth: Math.min(16 + who.implicitWidth + (rest ? 8 + Math.ceil(what.implicitWidth) : 0), most)
    Label {
        id: who
        x: 8 + root.nudge
        height: parent.height
        width: Math.min(implicitWidth, root.width - 16)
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
