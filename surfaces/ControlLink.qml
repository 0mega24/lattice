import QtQuick
import qs.config
import qs.theme
import qs.components

// A connection: its icon switches it, its words open its list. As narrow as the icon it has no words.
Row {
    id: root
    property string icon
    property string words
    property string about
    property string key
    property string switchKey: ""
    property bool switches: true
    // It works now.
    property bool live: true
    property bool open: false
    property int letters
    readonly property bool folded: width < 2 * sign.width
    signal switched
    signal opened
    spacing: Config.pieceGap
    clip: true
    ControlPiece {
        id: sign
        width: Math.round(root.height * 0.9)
        last: root.folded
        // Folded, it is only the way to its list.
        key: root.folded ? root.key : root.switchKey
        enabled: root.folded || root.switches
        onUsed: root.folded ? root.opened() : root.switched()
        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: 18
            color: root.live ? Colors.glassBright : Colors.glassFaint
        }
    }
    ControlPiece {
        visible: !root.folded
        width: Math.max(0, root.width - sign.width - root.spacing)
        first: false
        key: root.key
        told: name.has
        on: root.open
        onUsed: root.opened()
        ControlWords {
            id: name
            x: 16
            width: parent.width - 30
            anchors.verticalCenter: parent.verticalCenter
            letters: root.letters
            words: root.words
            about: root.about
            key: root.key
        }
    }
}
