import QtQuick
import qs.config
import qs.theme
import qs.components

// One line of an open list: a sign, a name, how it stands. `x`, or the cross under the pointer, drops it (`drops`).
Item {
    id: root
    property string key: ""
    property string icon: ""
    property string words: ""
    property string about: ""
    property bool on: false
    property bool focused: false
    property int letters
    property bool drops: false
    // Only a row that can be dropped takes the key.
    readonly property var dismiss: drops ? () => dropped() : null
    signal used
    signal dropped
    function activate() {
        if (!enabled)
            return;
        mark.flash();
        used();
    }
    width: parent?.width ?? 0
    height: Math.round(letters * 2.6)
    opacity: enabled ? 1 : 0.45
    Rectangle {
        anchors.fill: parent
        radius: Math.max(0, Theme.radiusPiece - 6)
        color: root.on ? Colors.glassChosen : Colors.accent
        opacity: root.on ? 1 : root.focused ? 0.3 : over.containsMouse ? 0.14 : 0
    }
    Rectangle {
        anchors.fill: parent
        radius: Math.max(0, Theme.radiusPiece - 6)
        color: Colors.accent
        opacity: 0.3
        visible: root.on && root.focused
    }
    MouseArea {
        id: over
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
    }
    HoverHandler {
        id: near
    }
    Icon {
        id: sign
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: 16
        color: Colors.glassBright
    }
    KeyText {
        id: name
        anchors.left: sign.right
        anchors.leftMargin: 12
        anchors.right: state.left
        anchors.rightMargin: 10
        height: parent.height
        words: root.words
        key: root.key
        font.pixelSize: root.letters
        color: Colors.glassInk
        litColor: Colors.glassBright
    }
    Label {
        id: state
        anchors.right: root.drops && (near.hovered || root.focused) ? cross.left : mark.visible ? mark.left : parent.right
        anchors.rightMargin: root.drops && (near.hovered || root.focused) ? 2 : mark.visible ? 6 : 12
        height: parent.height
        text: root.about
        textFormat: Text.PlainText
        font.pixelSize: root.letters
        color: Colors.glassDim
    }
    Item {
        id: cross
        visible: root.drops && (near.hovered || root.focused)
        anchors.right: mark.visible ? mark.left : parent.right
        width: 32
        height: parent.height
        Icon {
            anchors.centerIn: parent
            name: "x"
            size: 15
            color: crossed.containsMouse ? Colors.glassInk : Colors.glassBright
        }
        MouseArea {
            id: crossed
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dropped()
        }
    }
    KeyChip {
        id: mark
        visible: root.key !== "" && !name.has
        key: root.key
        tone: Colors.glassFaint
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
    }
}
