import QtQuick
import qs.config
import qs.theme
import qs.components

// One line below the controls (ControlSheet): a slice with a sign and a name, and one with its value, cut from it. Beside others on one line
// (ControlPack) it is one slice.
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
    readonly property bool first: !pack || pack.used[0] === root
    readonly property bool last: !pack || pack.used[pack.used.length - 1] === root
    readonly property bool valued: !pack && about !== ""
    // The room of the value, the same in the whole list (`cut`).
    readonly property real ends: valued ? Math.ceil(value.implicitWidth) + 28 : 0
    property real cut: 0
    readonly property real tail: valued ? Math.max(cut, ends) : 0
    readonly property real gap: panel?.gap ?? 0
    readonly property real past: panel?.past ?? 0
    // What its words need.
    readonly property real wish: fold + 18 + Math.ceil(label.implicitWidth) + (valued ? gap + tail : about ? 16 + Math.ceil(value.implicitWidth) : 0)
    width: pack ? wish + pack.spare : parent?.width ?? 0
    height: panel?.rowTall ?? 0
    enabled: !told
    opacity: enabled || told ? 1 : 0.5

    readonly property real fold: panel?.fold ?? 40

    Piece {
        id: ground
        width: root.valued ? root.width - root.tail - root.gap : root.width + (root.last ? root.past : 0)
        height: parent.height
        before: root.first ? 0 : Theme.tanChosen
        after: root.last && !root.valued ? 0 : Theme.tanChosen
        radius: Theme.radiusBar
        color: root.focused ? Colors.glassChosen : Colors.glass
    }
    Piece {
        id: back
        visible: root.valued
        x: root.width - root.tail
        width: root.tail + root.past
        height: parent.height
        before: Theme.tanChosen
        after: 0
        radius: Theme.radiusBar
        color: ground.color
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
        width: (root.valued ? ground.width : root.width) - x - (root.about && !root.valued ? value.implicitWidth + 24 : 8)
        height: parent.height
        words: root.words
        key: root.key
        font.pixelSize: root.letters
        color: Colors.glassInk
        litColor: Colors.glassBright
    }
    Label {
        id: value
        readonly property bool goes: root.drops && root.focused
        visible: text !== "" && !goes
        x: root.valued ? back.x + (root.tail - width) / 2 : root.width - width - 12
        height: parent.height
        text: root.about
        textFormat: Text.PlainText
        font.pixelSize: root.letters
        color: Colors.glassDim
    }
    // What is in use can be left: under the hand the value makes room for that.
    Icon {
        visible: value.goes
        x: back.x + (root.tail - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        name: "x"
        size: 16
        color: Colors.glassBright
        MouseArea {
            anchors.centerIn: parent
            width: root.tail
            height: root.height
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dropped()
        }
    }
}
