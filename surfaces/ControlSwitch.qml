import QtQuick
import qs.config
import qs.theme
import qs.components

// A switch or an action on the last sheet: its icon above its word. On, both are lit; it has no ground unless chosen.
Item {
    id: root
    property var panel
    property string key
    property string icon
    property string words
    property bool on: false
    readonly property bool focused: panel?.chosen === root
    readonly property int letters: panel?.letters ?? 15
    signal used
    function activate() {
        if (enabled)
            used();
    }
    opacity: enabled ? 1 : 0.5
    Rectangle {
        anchors.fill: parent
        radius: Math.max(0, Theme.radiusPiece - 6)
        color: Colors.glassChosen
        visible: root.focused
    }
    Label {
        id: mark
        visible: ShellState.altHeld
        width: parent.width
        y: sign.y
        height: sign.height
        horizontalAlignment: Text.AlignHCenter
        use: "key"
        text: root.key
        font.pixelSize: root.letters
        color: Colors.glassBright
    }
    Icon {
        id: sign
        visible: !mark.visible
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.17)
        name: root.icon
        size: 18
        color: root.on ? Colors.glassBright : Colors.glassDim
    }
    KeyText {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(implicitWidth, parent.width - 6)
        height: Math.round(root.letters * 1.4)
        y: Math.round(parent.height * 0.9) - height
        words: root.words
        key: root.key
        weight: root.on ? Font.DemiBold : Font.Normal
        font.pixelSize: root.letters
        color: root.on ? Colors.glassInk : Colors.glassDim
        litColor: Colors.glassBright
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: root.panel.chosen = root
        onClicked: root.activate()
    }
}
