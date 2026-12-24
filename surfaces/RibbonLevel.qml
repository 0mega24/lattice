import QtQuick
import qs.config
import qs.theme
import qs.components

// A level that stands: one piece, filled up to a bar where the level is. A press or a drag anywhere sets it, in percent;
// the sign at its foot mutes it.
Item {
    id: root
    property var panel
    property real value
    property bool off: false
    property bool main: false
    property string icon
    property string picture
    property string word
    readonly property bool tall: true
    readonly property bool focused: panel?.chosen === root
    signal moved(real percent)
    signal used
    function adjusted(step) {
        moved(Math.max(0, Math.min(100, 100 * value + 5 * step)));
    }
    function activate() {
        used();
    }
    // The foot is always there: it has the sign, and the number where the column is wide enough.
    readonly property bool wide: width >= 48
    readonly property real foot: Math.min(wide ? 74 : 42, height / 2)
    readonly property alias under: hand.containsMouse
    readonly property real round: Math.min(Theme.radiusPiece, width / 4)
    readonly property real low: foot + (height - foot) * Math.max(0, Math.min(1, value))
    readonly property bool lit: focused || main && !panel?.chosen || hand.containsMouse || hand.pressed

    Piece {
        anchors.fill: parent
        radius: root.round
        color: root.panel.glass
    }
    // The filled part is the same piece, seen as far as the level.
    Item {
        y: root.height - height
        width: root.width
        height: root.low
        clip: true
        Piece {
            y: root.low - height
            width: root.width
            height: root.height
            radius: root.round
            color: root.off ? Colors.alpha(Colors.glassInk, 0.1) : root.lit ? Colors.glassChosen : Colors.glassLit
            Behavior on color {
                ColorAnimation {
                    duration: Motion.moderate1
                }
            }
        }
    }
    // The bar to take hold of.
    Rectangle {
        x: (root.width - width) / 2
        y: Math.max(4, root.height - root.low - height / 2)
        width: Math.round(root.width * 0.62)
        height: 3
        radius: 1.5
        color: root.off ? Colors.glassFaint : root.lit ? Colors.glassInk : Colors.glassBright
    }
    Label {
        visible: root.wide
        y: root.height - 66
        width: root.width
        height: 20
        horizontalAlignment: Text.AlignHCenter
        text: Math.round(100 * root.value)
        weight: Font.Bold
        font.pixelSize: root.panel.letters
        color: root.off ? Colors.glassDim : Colors.glassInk
    }
    Item {
        width: 24
        height: 24
        x: (root.width - width) / 2
        y: root.height - (root.wide ? 40 : 33)
        opacity: root.off ? 0.6 : 1
        Icon {
            anchors.centerIn: parent
            visible: root.icon !== ""
            name: root.icon
            size: root.wide ? 21 : 18
            color: Colors.glassInk
        }
        AppIcon {
            visible: root.picture !== ""
            source: root.picture
            size: root.wide ? 24 : 20
        }
        Label {
            visible: root.icon === "" && root.picture === ""
            anchors.centerIn: parent
            text: root.word
            font.pixelSize: root.panel.letters
            color: Colors.glassInk
        }
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        property bool sign: false
        function set(y) {
            root.moved(100 * Math.max(0, Math.min(1, (root.height - root.foot - y) / (root.height - root.foot))));
        }
        onPressed: m => {
            sign = m.y > root.height - Math.min(44, root.foot);
            if (!sign)
                set(m.y);
        }
        onPositionChanged: m => {
            if (root.panel.chosen && root.panel.chosen !== root)
                root.panel.choose(null);
            if (pressed && !sign)
                set(m.y);
        }
        onClicked: if (sign)
            root.used()
        onWheel: w => root.adjusted(w.angleDelta.y > 0 ? 1 : -1)
    }
}
