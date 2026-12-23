import QtQuick
import qs.config
import qs.theme
import qs.components

// A level as in the island: the icon turns it off, the line sets it, and a last piece opens what belongs to it.
Row {
    id: root
    property string icon
    property string words
    property string about
    property real value
    property bool off: false
    property color tone: Colors.glassBright
    property int letters
    // What the icon does; without it the icon only stands there.
    property string key
    property bool mutes: true
    // The last piece.
    property string moreKey: ""
    property string moreIcon: "chevron-down"
    property bool open: false
    property bool more: false
    signal muted
    signal moved(real percent)
    signal opened
    spacing: Config.pieceGap

    ControlPiece {
        width: Math.round(root.height * 0.9)
        last: false
        key: root.mutes ? root.key : ""
        told: words.has
        adjusts: true
        onUsed: root.muted()
        onAdjusted: d => root.moved(100 * root.value + 5 * d)
        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: 18
            color: root.off ? Colors.glassFaint : Colors.glassBright
        }
    }
    ControlPiece {
        id: core
        width: root.width - x - (last ? 0 : end.width + root.spacing)
        first: false
        last: !root.more
        // The line has its key on the icon; here only the arrows.
        key: root.mutes ? "" : root.key
        told: true
        adjusts: true
        onAdjusted: d => root.moved(100 * root.value + 5 * d)
        readonly property real side: 16
        KeyText {
            id: words
            x: core.side
            y: Math.round(root.height * 0.13)
            height: Math.round(root.letters * 1.4)
            words: root.words
            key: root.key
            weight: Font.DemiBold
            font.pixelSize: root.letters
            color: Colors.glassInk
            litColor: Colors.glassBright
        }
        Label {
            anchors.left: words.right
            anchors.leftMargin: 10
            anchors.right: number.left
            anchors.rightMargin: 10
            y: words.y
            height: words.height
            text: root.about
            textFormat: Text.PlainText
            font.pixelSize: root.letters
            color: Colors.glassDim
        }
        Label {
            id: number
            anchors.right: parent.right
            anchors.rightMargin: core.side
            y: words.y
            height: words.height
            reserve: "100"
            text: root.off ? "off" : Math.round(100 * root.value)
            weight: Font.Bold
            font.pixelSize: root.letters
            color: Colors.glassInk
        }
        ControlLine {
            x: core.side
            width: parent.width - 2 * core.side
            y: Math.round(root.height * 0.74)
            value: root.value
            tone: root.off ? Colors.glassFaint : root.tone
            onMoved: v => root.moved(v)
        }
    }
    ControlPiece {
        id: end
        visible: root.more
        width: Math.round(root.height * 0.75)
        first: false
        key: root.moreKey
        on: root.open
        onUsed: root.opened()
        Icon {
            anchors.centerIn: parent
            name: root.moreIcon
            size: 18
            color: Colors.glassBright
            rotation: root.open ? 180 : 0
            Behavior on rotation {
                Glide {}
            }
        }
    }
}
