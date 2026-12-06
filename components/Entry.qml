import QtQuick
import QtQuick.Layouts
import qs.theme

// One line (entry) of a panel: key, icon, label, then a value, a chip or a chevron.
// The key and a click do the same thing. Panel finds rows by `key` and moves
// keyboard focus over them, see Panel.qml.
Item {
    id: root
    property string key: ""
    property string icon: ""
    // A themed or file icon (apps); shown instead of `icon`.
    property string image: ""
    property string label: ""
    property string value: ""
    property color valueColor: Colors.dim
    // -1 shows no chip, 0 shows [off], 1 shows [on].
    property int chip: -1
    property bool chevron: false
    property bool selected: false
    property bool focused: false
    property bool dimmed: false
    default property alias trailing: trailingSlot.data
    signal activated
    // h / l on a focused row; rows with a meter override this.
    signal adjusted(int delta)

    function activate() {
        if (!enabled)
            return;
        keyChip.flash();
        activated();
    }

    implicitHeight: Theme.rowHeight
    implicitWidth: layout.implicitWidth + 2 * Theme.gap
    Layout.fillWidth: true
    opacity: enabled ? 1 : 0.45

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusRow
        color: root.selected ? Colors.selected : mouse.containsMouse ? Colors.layer2 : "transparent"
        border.width: root.focused ? Theme.focusWidth : 0
        border.color: Colors.accent
        Behavior on color {
            ColorAnimation {
                duration: Motion.fast1
            }
        }
    }
    // Carbon's selected edge.
    Rectangle {
        visible: root.selected
        width: 2
        height: parent.height - 12
        anchors.verticalCenter: parent.verticalCenter
        radius: 1
        color: Colors.accent
    }
    RowLayout {
        id: layout
        anchors.fill: parent
        anchors.leftMargin: Theme.gap + 2
        anchors.rightMargin: Theme.gap + 2
        spacing: 10
        KeyChip {
            id: keyChip
            key: root.key
            visible: root.key !== ""
        }
        Image {
            visible: root.image !== ""
            source: root.image
            sourceSize: Qt.size(40, 40)
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
        }
        Icon {
            visible: root.icon !== "" && root.image === ""
            name: root.icon
            color: root.dimmed ? Colors.dim : Colors.ink
        }
        Label {
            Layout.fillWidth: true
            text: root.label
            color: root.dimmed ? Colors.dim : Colors.ink
        }
        Item {
            id: trailingSlot
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
            visible: children.length > 0
        }
        Label {
            visible: root.value !== ""
            text: root.value
            mono: true
            font.pixelSize: Theme.textSmall + 1
            color: root.valueColor
            Layout.maximumWidth: 200
        }
        Chip {
            visible: root.chip >= 0
            checked: root.chip === 1
        }
        Icon {
            visible: root.chevron
            name: "chevron-right"
            size: 14
            color: Colors.faint
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.activate()
    }
}
