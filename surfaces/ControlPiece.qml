import QtQuick
import qs.config
import qs.theme
import qs.components

// One piece of the controls: glass with a slanted cut to its neighbours, a key and a click. The keyboard finds it by
// `key` and `activate()`, as the rows of a Panel.
Item {
    id: root
    property string key: ""
    // The key is lit in the words of the piece.
    property bool told: false
    property bool on: false
    property bool focused: false
    property bool first: true
    property bool last: true
    // Left and right change its value.
    property bool adjusts: false
    default property alias content: body.data
    signal used
    signal adjusted(int step)
    function activate() {
        if (!enabled)
            return;
        mark.flash();
        used();
    }
    height: parent?.height ?? 0
    opacity: enabled ? 1 : 0.45

    Piece {
        id: ground
        anchors.fill: parent
        before: root.first ? 0 : Theme.tanChosen
        after: root.last ? 0 : Theme.tanChosen
        color: root.on ? Colors.glassChosen : Colors.glass
    }
    MouseArea {
        id: over
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
        onWheel: w => {
            if (root.adjusts)
                root.adjusted(w.angleDelta.y > 0 ? 1 : -1);
            else
                w.accepted = false;
        }
    }
    Piece {
        anchors.fill: parent
        before: ground.before
        after: ground.after
        color: Colors.accent
        opacity: root.focused ? 0.3 : 0.14
        visible: root.focused || over.containsMouse
    }
    Item {
        id: body
        anchors.fill: parent
        clip: true
    }
    KeyChip {
        id: mark
        visible: root.key !== "" && !root.told
        key: root.key
        tone: Colors.glassFaint
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 5
    }
}
