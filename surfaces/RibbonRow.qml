import QtQuick
import qs.config
import qs.theme
import qs.components

// A row in a piece of the ribbon: a sign, a name, and what there is to say about it. What is in use has the chosen ground.
Item {
    id: root
    property var panel
    property string key: ""
    property string icon: ""
    property string picture: ""
    property color tone: Colors.glassBright
    property string words: ""
    property string about: ""
    property bool live: false
    // Only told: no press.
    property bool told: false
    // A switch: its sign is a square that lights, not the row.
    property bool lamp: false
    // In a menu where no row has a sign, and in a heading, the words start at the edge.
    property bool flush: panel?.signs === false || told && icon === "" && picture === ""
    property bool strong: live
    // As wide as its words want it.
    readonly property real natural: name.x + Math.ceil(name.implicitWidth) + (about ? 14 + 60 : 0) + spare
    // It can be left or forgotten.
    property bool drops: false
    // What the end of the row keeps free of words.
    property real spare: drops ? 44 : 14
    // How far it has been held, 0 to 1.
    property real held: 0
    readonly property bool focused: panel?.chosen === root
    signal used
    signal dropped
    signal pressed
    signal released
    function activate() {
        if (!told)
            used();
    }
    function dismiss() {
        dropped();
    }
    width: parent?.width ?? 0
    height: panel?.rowTall ?? 42
    opacity: enabled || told ? 1 : 0.55

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusBar
        readonly property bool under: hand.containsMouse && !root.told || root.focused
        color: root.live && !root.lamp ? under ? Colors.blend(Colors.glassChosen, Colors.accent, 0.16) : Colors.glassChosen : Colors.alpha(Colors.accent, under ? 0.16 : 0)
        Behavior on color {
            ColorAnimation {
                duration: Motion.fast2
            }
        }
        Rectangle {
            width: parent.width * root.held
            height: parent.height
            radius: parent.radius
            visible: root.held > 0
            color: Colors.blend(Colors.glassChosen, Colors.accent, 0.5)
        }
    }
    Rectangle {
        id: sign
        x: root.lamp ? 24 - width / 2 : 14
        anchors.verticalCenter: parent.verticalCenter
        width: root.lamp ? Math.min(36, root.height - 6) : 20
        height: width
        radius: Theme.radiusBar
        color: !root.lamp ? "transparent" : root.live ? Colors.accent : Colors.alpha(Colors.glassInk, 0.12)
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
        readonly property bool keyed: ShellState.altHeld && root.key !== ""
        Icon {
            anchors.centerIn: parent
            visible: !sign.keyed && root.picture === "" && root.icon !== ""
            name: root.icon
            size: root.lamp ? Math.min(20, sign.width - 10) : 20
            color: root.lamp ? root.live ? Colors.onAccent : Colors.glassInk : root.tone
        }
        AppIcon {
            anchors.centerIn: parent
            visible: !sign.keyed && root.picture !== ""
            source: root.picture
            size: 22
        }
        Label {
            anchors.centerIn: parent
            visible: sign.keyed
            use: "key"
            text: root.key
            font.pixelSize: root.panel?.letters ?? 15
            color: root.lamp && root.live ? Colors.onAccent : Colors.glassBright
        }
    }
    Label {
        id: name
        x: root.flush ? 14 : 24 + (root.lamp ? 32 : 24)
        height: parent.height
        width: Math.min(implicitWidth, parent.width - x - root.spare)
        text: root.words
        textFormat: Text.PlainText
        maximumLineCount: 1
        weight: root.strong ? Font.Bold : Font.Normal
        font.pixelSize: root.panel?.letters ?? 15
        color: Colors.glassInk
    }
    Label {
        x: name.x + name.width + 14
        height: parent.height
        width: Math.max(0, parent.width - x - root.spare)
        visible: width > 24
        text: root.about
        textFormat: Text.PlainText
        maximumLineCount: 1
        font.pixelSize: root.panel?.letters ?? 15
        color: root.live ? Colors.glassDim : Colors.glassFaint
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: root.enabled && !root.told
        enabled: !root.told
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: if (root.panel.chosen && root.panel.chosen !== root)
            root.panel.choose(null)
        onPressed: root.pressed()
        onReleased: root.released()
        onCanceled: root.released()
        onClicked: root.activate()
    }
    Item {
        visible: root.drops && (hand.containsMouse || off.containsMouse || root.live || root.focused)
        anchors.right: parent.right
        width: 42
        height: parent.height
        Icon {
            anchors.centerIn: parent
            name: "x"
            size: 16
            color: off.containsMouse ? Colors.glassInk : Colors.glassDim
        }
        MouseArea {
            id: off
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dismiss()
        }
    }
}
