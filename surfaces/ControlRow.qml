import QtQuick
import qs.config
import qs.theme
import qs.components

// One row of the controls. All rows have the same columns, so they read as one list: a sign, a name, a value or the
// line of a level, and the end. A part of an open list has its name in the column of the values' names, without a sign.
Item {
    id: root
    // The panel that knows which row is chosen.
    property var panel
    property string key: ""
    property string icon: ""
    property string words: ""
    // In the column of values, and at the end of the row.
    property string value: ""
    property string about: ""
    // It works, or it is in use: its sign has the accent.
    property bool live: false
    // A part of a list: the name takes the column of the values too.
    property bool part: false
    property bool opens: false
    property bool open: false
    // A level: 0 to 1, or less than 0 without one.
    property real level: -1
    property bool off: false
    property color tone: Colors.glassBright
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
    height: panel ? Math.round(panel.rowTall * (part ? 0.86 : 1)) : 0
    opacity: enabled ? 1 : 0.5

    readonly property real nameAt: 46
    readonly property real valueAt: nameAt + Math.round(letters * 7)
    readonly property real endAt: width - 14

    Rectangle {
        anchors.fill: parent
        radius: Math.max(0, Theme.radiusPiece - 6)
        color: Colors.glassChosen
        visible: root.focused
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // A real movement, not a row that slides under a resting pointer.
        onPositionChanged: root.panel.chosen = root
        onClicked: root.activate()
        onWheel: w => {
            if (root.adjusts)
                root.adjusted(w.angleDelta.y > 0 ? 1 : -1);
            else
                w.accepted = false;
        }
    }
    Icon {
        x: 15
        anchors.verticalCenter: parent.verticalCenter
        visible: !mark.visible
        name: root.icon
        size: 17
        color: root.live ? Colors.glassBright : Colors.glassFaint
        opacity: root.live ? 1 : 0.7
    }
    // While alt is held each row shows its key in the place of its sign.
    Label {
        id: mark
        visible: ShellState.altHeld && root.key !== ""
        width: root.nameAt
        height: parent.height
        horizontalAlignment: Text.AlignHCenter
        use: "key"
        text: root.key
        font.pixelSize: root.letters
        color: Colors.glassBright
    }
    KeyText {
        x: root.nameAt
        width: (root.part ? end.x : root.valueAt) - x - 8
        height: parent.height
        words: root.words
        key: root.key
        font.pixelSize: root.letters
        color: Colors.glassInk
        litColor: Colors.glassBright
    }
    Label {
        visible: !root.part && !root.adjusts
        x: root.valueAt
        width: end.x - x - 8
        height: parent.height
        text: root.value
        textFormat: Text.PlainText
        font.pixelSize: root.letters
        color: Colors.glassDim
    }
    ControlLine {
        visible: root.adjusts
        x: root.part ? root.nameAt : root.valueAt
        y: root.part ? parent.height - 6 : (parent.height - height) / 2
        width: (root.part ? root.endAt : end.x - 16) - x
        value: root.level
        tone: root.off ? Colors.glassFaint : root.tone
        onMoved: v => root.moved(v)
        onHeld: root.panel.chosen = root
    }
    Row {
        id: end
        x: root.endAt - width
        height: parent.height
        spacing: 10
        Label {
            visible: text !== ""
            height: parent.height
            reserve: root.adjusts ? "100" : ""
            text: root.adjusts ? (root.off ? "off" : Math.round(100 * root.level)) : root.about
            textFormat: Text.PlainText
            font.pixelSize: root.letters
            color: root.adjusts ? Colors.glassInk : Colors.glassDim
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
        Icon {
            visible: root.opens
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron-down"
            size: 15
            color: Colors.glassDim
            rotation: root.open ? 180 : 0
            Behavior on rotation {
                Glide {}
            }
        }
    }
}
