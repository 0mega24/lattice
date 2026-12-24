pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.components

// The end of a line of the widget editor: what there is to say, and the keys that work. It runs off the screen.
Item {
    id: root
    property int letters: 15
    property real past: 0
    property real before: 0
    property string note: ""
    // [key, words, what a click does], ...
    property var keys: []
    readonly property real room: width - before - past - 44
    Piece {
        x: Config.pieceGap / 2
        width: parent.width
        height: parent.height
        before: Theme.tanChosen
        color: Colors.glass
    }
    Label {
        x: root.before + 24
        width: Math.min(implicitWidth, root.room)
        height: parent.height
        text: root.note
        font.pixelSize: root.letters
        color: Colors.glassDim
    }
    Row {
        id: hints
        x: parent.width - root.past - 20 - width
        height: parent.height
        spacing: 20
        // No room for both: the note says why something looks as it does.
        visible: width + (root.note ? 40 + noted.advanceWidth : 0) <= root.room
        Repeater {
            model: root.keys
            WordKey {
                required property var modelData
                height: hints.height
                verticalAlignment: Text.AlignVCenter
                key: modelData[0]
                words: modelData[1]
                run: modelData[2] ?? null
                font.pixelSize: root.letters
            }
        }
    }
    TextMetrics {
        id: noted
        font.pixelSize: root.letters
        text: root.note
    }
}
