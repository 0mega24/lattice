import QtQuick
import qs.config
import qs.theme
import qs.components

// One row below an open piece of the controls (ControlPiece): a sign, a name, a value at the end.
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
    property bool drops: false
    readonly property bool focused: panel?.chosen === root
    // Only a row that can be dropped takes the key.
    readonly property var dismiss: drops ? () => dropped() : null
    readonly property int letters: panel?.letters ?? 15
    signal used
    signal dropped
    function activate() {
        if (enabled)
            used();
    }
    width: parent?.width ?? 0
    height: panel?.rowTall ?? 0
    opacity: enabled ? 1 : 0.5

    readonly property real fold: panel?.fold ?? 40

    // What its words need.
    readonly property real wish: fold + 16 + Math.ceil(label.implicitWidth)
    readonly property real from: panel?.from(root) ?? 0
    readonly property real to: panel?.to(root) ?? width
    Piece {
        x: root.from + 6
        width: root.to - x - 6
        height: parent.height
        before: root.panel?.before ?? 0
        after: root.panel?.after ?? 0
        radius: Math.max(0, Theme.radiusPiece - 6)
        color: Colors.glassChosen
        visible: root.focused
    }
    MouseArea {
        x: root.from
        width: root.to - x
        height: parent.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // A real movement, not a row that slides under a resting pointer.
        onPositionChanged: root.panel.choose(root)
        onClicked: root.activate()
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
        id: label
        x: root.from + root.fold + 2
        width: end.x - x - 8
        height: parent.height
        words: root.words
        key: root.key
        font.pixelSize: root.letters
        color: Colors.glassInk
        litColor: Colors.glassBright
    }
    Row {
        id: end
        x: root.to - 14 - width
        height: parent.height
        spacing: 10
        Label {
            visible: text !== ""
            height: parent.height
            text: root.about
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
