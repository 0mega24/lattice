import QtQuick
import qs.config
import qs.theme
import qs.components

// A level that stands: filled up to a bar where the level is. A press or a drag anywhere sets it, in percent;
// the sign at its foot mutes it.
Item {
    id: root
    property var panel
    property real value
    property bool off: false
    property bool main: false
    property real slant: 0
    // How far the foot stands to the left.
    readonly property real back: slant * (height / 2 - 24)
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
    readonly property bool wide: width >= 44 * Config.textScale
    readonly property real foot: Math.min(wide ? 74 : 42, height / 2)
    readonly property alias under: hand.containsMouse
    readonly property real round: Math.min(Theme.radiusPiece, width / 4)
    readonly property real low: foot + (height - foot) * Math.max(0, Math.min(1, value))
    readonly property bool lit: focused || main && !panel?.chosen || hand.containsMouse || hand.pressed

    Gauge {
        anchors.fill: parent
        tall: true
        radius: root.round
        gap: 4
        slant: root.slant
        part: 0.62
        value: root.low / Math.max(1, root.height)
        rest: root.panel.glass
        color: root.off ? Colors.blend(root.panel.glass, Colors.glassInk, 0.1) : root.lit ? Colors.glassChosen : Colors.glassLit
        // It lies on the wallpaper: light with light pieces.
        mark: Colors.light ? Colors.alpha(root.panel.glass, 1) : root.off ? Colors.glassFaint : root.lit ? Colors.glassInk : Colors.glassBright
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
    Label {
        visible: root.wide
        x: -root.back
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
        x: (root.width - width) / 2 - root.back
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
