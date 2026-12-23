import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme

// Where something on the wallpaper lies: its name, the choices, and what the picture allows.
RowLayout {
    id: root
    property string words
    property string key
    property var choices: []
    property string current
    property var pick
    property string note
    Layout.leftMargin: 4
    spacing: 4
    KeyText {
        Layout.preferredWidth: 136 * Config.textScale
        words: root.words
        key: root.key
        color: Colors.dim
    }
    Repeater {
        model: root.choices
        Rectangle {
            id: layer
            required property var modelData
            readonly property bool on: root.current === modelData[0]
            implicitWidth: layerText.implicitWidth + 20
            implicitHeight: 28
            radius: Theme.radiusRow
            color: on ? Colors.selected : layerMouse.containsMouse ? Colors.layer2 : "transparent"
            Label {
                id: layerText
                anchors.centerIn: parent
                text: layer.modelData[1]
                color: layer.on ? Colors.ink : Colors.dim
            }
            MouseArea {
                id: layerMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pick(layer.modelData[0])
            }
        }
    }
    Label {
        Layout.leftMargin: 8
        Layout.fillWidth: true
        text: root.note
        font.pixelSize: Theme.textSmall
        color: Colors.faint
    }
}
