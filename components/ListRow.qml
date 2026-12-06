import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services

Rectangle {
    id: root
    property string icon
    property string title
    property string subtitle
    property bool active: false
    property bool highlighted: false
    default property alias trailing: trail.data
    readonly property alias hovered: layer.containsMouse
    signal clicked
    implicitHeight: subtitle ? 54 : 44
    implicitWidth: 300
    radius: height / 2
    color: active ? Colors.selected : highlighted ? Colors.layer3 : "transparent"
    Behavior on color {
        CAnim {}
    }
    StateLayer {
        id: layer
        onClicked: root.clicked()
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 8
        spacing: 12
        Glyph {
            visible: root.icon.length > 0
            text: root.icon
            size: 20
            color: root.active ? Colors.accent : Colors.ink
            Layout.preferredWidth: 24
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Label {
                Layout.fillWidth: true
                text: root.title
                font.weight: root.active ? Font.DemiBold : Font.Normal
            }
            Label {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.subtitle
                color: Colors.dim
                font.pixelSize: Theme.textSmall
            }
        }
        RowLayout {
            id: trail
            spacing: 4
        }
    }
}
