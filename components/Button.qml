import QtQuick
import QtQuick.Layouts
import qs.theme

// A real button. kind: primary, secondary, danger. `key` shows the shortcut.
Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property string key: ""
    property string kind: "secondary"
    signal clicked

    function activate() {
        if (!enabled)
            return;
        chip.flash();
        words.flash();
        clicked();
    }

    readonly property color tint: kind === "primary" ? Colors.onAccent : kind === "danger" ? Colors.red : Colors.ink
    implicitHeight: 32
    implicitWidth: row.implicitWidth + 28
    radius: Theme.radiusRow
    color: kind === "primary" ? (mouse.containsMouse ? Qt.lighter(Colors.accent, 1.08) : Colors.accent) : kind === "danger" ? Colors.alpha(Colors.red, mouse.containsMouse ? 0.22 : 0.12) : mouse.containsMouse ? Colors.layer3 : Colors.layer2
    opacity: enabled ? 1 : 0.45
    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Icon {
            visible: root.icon !== ""
            name: root.icon
            size: 14
            color: root.tint
        }
        KeyText {
            id: words
            words: root.text
            key: root.key
            // A filled button has no second colour for the letter.
            litColor: root.kind === "secondary" ? Colors.accent : root.tint
            visible: text !== ""
            mono: true
            font.pixelSize: Theme.textSmall
            font.weight: root.kind === "primary" ? Font.DemiBold : Font.Normal
            color: root.tint
        }
        KeyChip {
            id: chip
            key: root.key
            tone: Colors.alpha(root.tint, 0.65)
            visible: root.key !== "" && !words.has
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
    }
}
