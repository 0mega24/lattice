import QtQuick
import qs.config
import qs.theme
import qs.components

// A level that stands: a piece cut in two where the level is, the lower part filled. A press or a drag anywhere sets it, in percent;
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
    // The foot is always there: it has the number and the sign.
    readonly property real foot: Math.min(74, height / 2)
    readonly property bool full: value > 0.97
    readonly property real low: full ? height : foot + (height - foot) * Math.max(0, Math.min(1, value))
    readonly property bool lit: focused || main && !panel?.chosen || hand.containsMouse || hand.pressed

    Piece {
        width: root.width
        height: root.height - root.low - root.panel.gap
        visible: !root.full && height > 4
        radius: Math.min(Theme.radiusPiece, height / 2)
        color: root.panel.glass
    }
    Piece {
        y: root.height - height
        width: root.width
        height: root.low
        color: root.off ? Colors.blend(root.panel.glass, Colors.glassInk, 0.1) : root.lit ? Colors.glassChosen : Colors.glassLit
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
    Label {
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
        y: root.height - 40
        opacity: root.off ? 0.6 : 1
        Icon {
            anchors.centerIn: parent
            visible: root.icon !== ""
            name: root.icon
            size: 21
            color: Colors.glassInk
        }
        AppIcon {
            visible: root.picture !== ""
            source: root.picture
            size: 24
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
            sign = m.y > root.height - 44;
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
