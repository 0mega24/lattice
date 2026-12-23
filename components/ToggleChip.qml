import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme

// A toggle as a chip: its key, an icon and a short label; tonal when on.
Rectangle {
    id: chip
    property string key
    property string icon
    property string label
    property bool checked
    property bool focused: false
    signal activated
    function activate() {
        if (!enabled)
            return;
        words.flash();
        leading.flash();
        ending.flash();
        activated();
    }
    Layout.fillWidth: true
    implicitHeight: Theme.rowHeight + 4
    radius: Theme.radiusRow
    color: checked ? Colors.selected : chipMouse.containsMouse ? Colors.layer2 : "transparent"
    border.width: focused ? Theme.focusWidth : 0
    border.color: Colors.accent
    opacity: enabled ? 1 : 0.45
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.gap + 2
        anchors.rightMargin: Theme.gap + 2
        spacing: 8
        KeyChip {
            id: leading
            visible: Config.keyLabels === "chips"
            key: chip.key
            active: chip.checked
        }
        Icon {
            name: chip.icon
            color: chip.checked ? Colors.accent : Colors.dim
        }
        KeyText {
            id: words
            Layout.fillWidth: true
            words: chip.label
            key: chip.key
            color: chip.checked ? Colors.ink : Colors.dim
        }
        KeyChip {
            id: ending
            visible: Config.keyLabels !== "chips" && !words.has
            key: chip.key
            active: chip.checked
        }
    }
    MouseArea {
        id: chipMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.activate()
    }
}
