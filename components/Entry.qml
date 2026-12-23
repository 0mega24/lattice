import QtQuick
import QtQuick.Layouts
import qs.config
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
    // The icon's column; a list that mixes `icon` and `image` rows sets one width for both.
    property int iconRoom: 16
    property string label: ""
    property string value: ""
    property color valueColor: Colors.dim
    // The widest value, for values that change next to a meter (see Label.reserve).
    property string valueReserve: ""
    // -1 shows no chip, 0 shows [off], 1 shows [on].
    property int chip: -1
    property bool chevron: false
    property bool selected: false
    property bool focused: false
    property bool dimmed: false
    // Keeps the key column when there is no key, so the row lines up with keyed rows.
    property bool keySpace: false
    default property alias trailing: trailingSlot.data
    signal activated
    // h / l on a focused row; rows with a meter override this.
    signal adjusted(int delta)

    function activate() {
        if (!enabled)
            return;
        words.flash();
        leading.flash();
        ending.flash();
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
    RowLayout {
        id: layout
        anchors.fill: parent
        anchors.leftMargin: Theme.gap + 2
        anchors.rightMargin: Theme.gap + 2
        spacing: 10
        KeyChip {
            id: leading
            key: root.key
            visible: Config.keyLabels === "chips" && (root.key !== "" || root.keySpace)
            opacity: root.key !== "" ? 1 : 0
        }
        AppIcon {
            visible: root.image !== ""
            source: root.image
        }
        Icon {
            Layout.preferredWidth: root.iconRoom
            visible: root.icon !== "" && root.image === ""
            name: root.icon
            color: root.dimmed ? Colors.dim : Colors.ink
        }
        KeyText {
            id: words
            Layout.fillWidth: true
            words: root.label
            key: root.key
            light: root.chip < 0 && !root.chevron && root.value === ""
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
            reserve: root.valueReserve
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
        // Without chips the key goes last, unless its letter is lit in the label.
        KeyChip {
            id: ending
            key: root.key
            visible: Config.keyLabels !== "chips" && (root.key !== "" || root.keySpace) && !words.has
            opacity: root.key !== "" ? 1 : 0
        }
    }
    // Under the row's contents, so a meter or field in the trailing slot gets its own clicks.
    MouseArea {
        id: mouse
        z: -1
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.activate()
    }
}
