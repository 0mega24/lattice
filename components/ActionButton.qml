import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services

Rectangle {
    id: root
    property string text
    property string icon
    property string style: "tonal"
    property bool selected: false
    property string tooltip: ""
    property real fontSize: Theme.textBody
    property alias horizontalAlignment: row.alignment
    readonly property bool filled: style === "filled" || selected
    readonly property color contentColor: !enabled ? Colors.dim : filled ? Colors.onAccent : style === "text" ? Colors.accent : Colors.ink
    readonly property alias hovered: layer.containsMouse
    signal clicked
    implicitHeight: 36
    implicitWidth: row.implicitWidth + 32
    opacity: enabled ? 1 : 0.6
    radius: height / 2
    color: filled ? Colors.accent : style === "text" ? "transparent" : Colors.layer3
    Behavior on color {
        CAnim {}
    }
    RowLayout {
        id: row
        property int alignment: Qt.AlignHCenter
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 8
        Item {
            Layout.fillWidth: row.alignment !== Qt.AlignLeft
            visible: Layout.fillWidth
        }
        Glyph {
            visible: root.icon.length > 0
            text: root.icon
            size: root.fontSize + 3
            color: root.contentColor
        }
        Label {
            visible: root.text.length > 0
            text: root.text
            color: root.contentColor
            font.pixelSize: root.fontSize
            font.weight: Font.Medium
            Layout.fillWidth: row.alignment === Qt.AlignLeft
            Layout.maximumWidth: root.width - 32
        }
        Item {
            Layout.fillWidth: true
            visible: true
        }
    }
    StateLayer {
        id: layer
        tint: root.filled ? Colors.onAccent : Colors.ink
        onClicked: root.clicked()
    }
    Tooltip {
        target: layer
        text: root.tooltip
    }
}
