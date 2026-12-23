import QtQuick
import qs.config
import qs.theme
import qs.components

// A level that stands: the whole column is the slider, filled from below, with its figure at the foot. A press or a drag
// sets it, in percent.
Item {
    id: root
    property var panel
    property real value
    property bool off: false
    // It only shows something, as the battery.
    property bool fixed: false
    property string figure
    // The name of a program, told by the piece while this is the chosen one.
    property string words
    property string source
    readonly property bool tall: true
    readonly property bool focused: panel?.chosen === root
    property color tone: off ? Colors.glassFaint : Colors.glassBright
    signal moved(real percent)
    signal used
    function adjusted(step) {
        moved(Math.max(0, Math.min(100, 100 * value + 5 * step)));
    }
    function activate() {
        used();
    }
    readonly property real edge: 5

    // The slant of the piece it is in, from its own middle.
    readonly property real tan: panel ? (panel.before + panel.after) / 2 : 0
    function lean(y) {
        return -tan * (y - height / 2);
    }
    readonly property real radius: Math.max(0, Theme.radiusPiece - edge)
    readonly property real tallest: height - edge
    readonly property real level: tallest * Math.max(0, Math.min(1, value))

    Piece {
        x: root.edge
        width: root.width - 2 * root.edge
        height: root.tallest
        before: root.tan
        radius: root.radius
        color: Colors.alpha(Colors.glassInk, root.focused ? 0.2 : 0.1)
    }
    Item {
        readonly property real out: Math.ceil(root.tan * root.height)
        x: -out
        y: root.tallest - height
        width: root.width + 2 * out
        height: root.level
        clip: true
        Piece {
            x: parent.out + root.edge
            y: parent.height - height
            width: root.width - 2 * root.edge
            height: root.tallest
            before: root.tan
            radius: root.radius
            color: root.off ? Colors.alpha(Colors.glassInk, 0.16) : Colors.glassChosen
        }
        Rectangle {
            x: parent.out + root.edge + root.lean(root.tallest - root.level)
            width: root.width - 2 * root.edge
            height: 3
            color: root.tone
        }
    }
    Label {
        x: root.lean(y + height / 2)
        y: root.tallest - height - (icon.visible ? icon.height + 12 : 6)
        width: root.width
        horizontalAlignment: Text.AlignHCenter
        text: root.figure
        font.pixelSize: root.panel?.letters ?? 15
        color: root.off ? Colors.glassDim : Colors.glassInk
    }
    AppIcon {
        id: icon
        visible: root.source !== ""
        x: (root.width - width) / 2 + root.lean(y + height / 2)
        y: root.tallest - height - 7
        size: 18
        source: root.source
        opacity: root.off ? 0.4 : 1
    }
    MouseArea {
        anchors.fill: parent
        enabled: !root.fixed
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        property bool foot: false
        function set(y) {
            root.moved(100 * Math.max(0, Math.min(1, 1 - y / root.tallest)));
        }
        // The icon of a program mutes it.
        onPressed: m => {
            foot = icon.visible && m.y > root.tallest - 30;
            if (!foot)
                set(m.y);
        }
        onPositionChanged: m => {
            if (root.source || root.words)
                root.panel.choose(root);
            if (pressed && !foot)
                set(m.y);
        }
        onClicked: if (foot)
            root.used()
        onWheel: w => root.adjusted(w.angleDelta.y > 0 ? 1 : -1)
    }
}
