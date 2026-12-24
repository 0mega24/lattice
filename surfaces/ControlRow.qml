import QtQuick
import qs.config
import qs.theme
import qs.components

// One slice below the controls (ControlSheet): a sign, a name, a value at the end.
Item {
    id: root
    property var panel
    property string key: ""
    property string icon: ""
    property string words: ""
    property string about: ""
    // It is in use: its sign has the accent.
    property bool live: false
    property bool drops: false
    // It only tells something: neither the keys nor a click go there.
    property bool told: false
    property color tone: live ? Colors.glassBright : Colors.glassDim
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
    // Whether it is in the list at all.
    property bool there: true
    visible: there
    // Beside others on one line (ControlPack).
    readonly property Item pack: parent?.parent?.packs ? parent.parent : null
    // What its words need.
    readonly property real wish: fold + 26 + Math.ceil(label.implicitWidth) + (about ? 18 + Math.ceil(value.implicitWidth) : 0) + (drops ? 32 : 0)
    width: pack ? wish + pack.spare : parent?.width ?? 0
    height: panel?.rowTall ?? 0
    enabled: !told
    transform: Translate {
        x: root.panel?.lean(root) ?? 0
    }
    opacity: enabled || told ? 1 : 0.5

    readonly property real fold: panel?.fold ?? 40

    Piece {
        anchors.fill: parent
        before: root.panel?.tan ?? 0
        // Rounder, and a slice this low has no slant left to see.
        radius: Math.min(Theme.radiusGroup, height / 4)
        color: root.focused ? Colors.glassChosen : Colors.glass
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        // A real movement, not a row that slides under a resting pointer.
        onPositionChanged: root.panel.choose(root)
        onClicked: root.activate()
    }
    Icon {
        x: (root.fold - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        visible: !mark.visible
        name: root.icon
        size: 16
        color: root.tone
    }
    // While alt is held each row shows its key in the place of its sign.
    Label {
        id: mark
        visible: ShellState.altHeld && root.key !== ""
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
        x: root.fold + 2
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
        x: root.width - 14 - width
        height: parent.height
        spacing: 10
        Label {
            id: value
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
