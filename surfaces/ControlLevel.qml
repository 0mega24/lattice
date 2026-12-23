import QtQuick
import qs.config
import qs.theme
import qs.components

// A level that stands: the whole column is the slider, filled from below. A press or a drag sets it, in percent; the icon at
// its foot mutes it.
Item {
    id: root
    // The sheet it stands on.
    property var panel
    property real value
    property bool off: false
    property string figure
    property string icon
    property string picture
    property string word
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
    height: panel?.levelTall ?? 0

    // The slider is as wide as an icon, in the middle of its place.
    readonly property real thick: Math.min(width, panel?.fold ?? width) - 8
    readonly property real edge: (width - thick) / 2
    readonly property real radius: Math.max(0, Theme.radiusPiece - 6)
    readonly property real level: height * Math.max(0, Math.min(1, value))
    readonly property bool footed: icon !== "" || picture !== "" || word !== ""

    Piece {
        x: root.edge
        width: root.thick
        height: root.height
        radius: root.radius
        color: Colors.alpha(Colors.glassInk, root.focused ? 0.22 : 0.1)
    }
    Item {
        y: root.height - height
        width: root.width
        height: root.level
        clip: true
        Piece {
            x: root.edge
            y: parent.height - height
            width: root.thick
            height: root.height
            radius: root.radius
            color: root.off ? Colors.alpha(Colors.glassInk, 0.16) : Colors.glassChosen
        }
        Rectangle {
            x: root.edge
            width: root.thick
            height: 3
            color: root.tone
        }
    }
    Label {
        y: root.height - height - (root.footed ? 30 : 6)
        width: root.width
        horizontalAlignment: Text.AlignHCenter
        text: root.figure
        font.pixelSize: root.panel?.letters ?? 15
        color: root.off ? Colors.glassDim : Colors.glassInk
    }
    Item {
        width: 18
        height: 18
        x: (root.width - width) / 2
        y: root.height - height - 8
        opacity: root.off ? 0.6 : 1
        Icon {
            anchors.fill: parent
            visible: root.icon !== ""
            name: root.icon
            size: 17
            color: root.off ? Colors.glassDim : Colors.glassInk
        }
        AppIcon {
            visible: root.picture !== ""
            source: root.picture
            size: 18
        }
        Label {
            visible: root.icon === "" && root.picture === ""
            anchors.centerIn: parent
            text: root.word
            font.pixelSize: root.panel?.letters ?? 15
            color: Colors.glassInk
        }
    }
    MouseArea {
        width: root.width
        height: root.height
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        property bool foot: false
        function set(y) {
            root.moved(100 * Math.max(0, Math.min(1, 1 - y / root.height)));
        }
        onPressed: m => {
            foot = root.footed && m.y > root.height - 30;
            if (!foot)
                set(m.y);
        }
        onPositionChanged: m => {
            root.panel.choose(root);
            if (pressed && !foot)
                set(m.y);
        }
        onClicked: if (foot)
            root.used()
        onWheel: w => root.adjusted(w.angleDelta.y > 0 ? 1 : -1)
    }
}
