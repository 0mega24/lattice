import QtQuick
import qs.config
import qs.theme
import qs.components

// One row below an open piece of the controls (ControlPiece): a sign, a name, a value at the end. Its sides follow the slant
// of the piece; the words stand upright. A row with a level has its line below the name.
Item {
    id: root
    // The piece it hangs from.
    property var panel
    property string key: ""
    property string icon: ""
    property string words: ""
    property string about: ""
    // It is in use: its sign has the accent.
    property bool live: false
    // A level: 0 to 1, or less than 0 without one.
    property real level: -1
    property bool off: false
    property bool drops: false
    readonly property bool adjusts: level >= 0
    readonly property bool focused: panel?.chosen === root
    // Only a row that can be dropped takes the key.
    readonly property var dismiss: drops ? () => dropped() : null
    readonly property int letters: panel?.letters ?? 15
    signal used
    signal moved(real percent)
    signal dropped
    function adjusted(step) {
        moved(100 * level + 5 * step);
    }
    function activate() {
        if (enabled)
            used();
    }
    width: parent?.width ?? 0
    height: panel?.rowTall ?? 0
    opacity: enabled ? 1 : 0.5

    readonly property real from: panel?.from(root) ?? 0
    readonly property real to: panel?.to(root) ?? width
    readonly property real fold: panel?.fold ?? 40

    Piece {
        x: root.from + 6
        width: root.to - root.from - 12
        height: parent.height
        before: root.panel?.before ?? 0
        after: root.panel?.after ?? 0
        radius: Math.max(0, Theme.radiusPiece - 6)
        color: Colors.glassChosen
        visible: root.focused
    }
    MouseArea {
        x: root.from
        width: root.to - root.from
        height: parent.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // A real movement, not a row that slides under a resting pointer.
        onPositionChanged: root.panel.choose(root)
        onClicked: root.activate()
        onWheel: w => {
            if (root.adjusts)
                root.adjusted(w.angleDelta.y > 0 ? 1 : -1);
            else
                w.accepted = false;
        }
    }
    Icon {
        x: root.from + (root.fold - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        visible: !mark.visible
        name: root.icon
        size: 16
        color: root.live ? Colors.glassBright : Colors.glassDim
    }
    // While alt is held each row shows its key in the place of its sign.
    Label {
        id: mark
        visible: ShellState.altHeld && root.key !== ""
        x: root.from
        width: root.fold
        height: parent.height
        horizontalAlignment: Text.AlignHCenter
        use: "key"
        text: root.key
        font.pixelSize: root.letters
        color: Colors.glassBright
    }
    KeyText {
        x: root.from + root.fold + 2
        width: end.x - x - 8
        height: parent.height
        words: root.words
        key: root.key
        font.pixelSize: root.letters
        color: Colors.glassInk
        litColor: Colors.glassBright
    }
    ControlLine {
        visible: root.adjusts
        x: root.from + root.fold + 2
        y: parent.height - 6
        width: Math.max(0, root.to - 14 - x)
        value: root.level
        tone: root.off ? Colors.glassFaint : Colors.glassBright
        onMoved: v => root.moved(v)
        onHeld: root.panel.choose(root)
    }
    Row {
        id: end
        x: root.to - 14 - width
        height: parent.height
        spacing: 10
        Label {
            visible: text !== ""
            height: parent.height
            text: root.adjusts ? (root.off ? "off" : Math.round(100 * root.level)) : root.about
            textFormat: Text.PlainText
            font.pixelSize: root.letters
            color: Colors.glassDim
        }
        Item {
            visible: root.drops && root.focused
            width: 22
            height: parent.height
            Icon {
                anchors.centerIn: parent
                name: "x"
                size: 15
                color: Colors.glassBright
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.dropped()
            }
        }
    }
}
