import QtQuick
import qs.config
import qs.theme
import qs.components

// A level that stands: a slice cut in two where the level is, the lower part filled. A press or a drag anywhere sets it, in percent; the
// icon at its foot mutes it.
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
    signal moved(real percent)
    signal used
    function adjusted(step) {
        moved(Math.max(0, Math.min(100, 100 * value + 5 * step)));
    }
    function activate() {
        used();
    }
    height: panel?.levelTall ?? 0

    // How far it goes on past the edge of the screen.
    property real past: 0
    readonly property real gap: Theme.barInset
    readonly property real level: height * Math.max(0, Math.min(1, value))
    readonly property bool footed: icon !== "" || picture !== "" || word !== ""

    Block {
        visible: height > 6
        width: root.width + root.past
        height: root.height - root.level - (lower.visible ? root.gap / 2 : 0)
        below: lower.visible ? Theme.tan : 0
        radius: Theme.radiusBar
        color: root.focused ? Colors.barHover : Colors.glass
    }
    Block {
        id: lower
        visible: root.level > 6
        y: root.height - height
        width: root.width + root.past
        height: root.level - (root.level < root.height - 6 ? root.gap / 2 : 0)
        above: root.level < root.height - 6 ? Theme.tan : 0
        radius: Theme.radiusBar
        color: root.off ? Colors.barHover : Colors.glassChosen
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
