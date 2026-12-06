import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services

Rectangle {
    id: root
    property string icon
    property string label
    property string sublabel
    property bool active: false
    property bool hasPage: false
    signal toggled
    signal openPage
    implicitHeight: 58
    implicitWidth: 170
    radius: height / 2
    color: active ? Colors.accent : Colors.layer3
    Behavior on color {
        CAnim {}
    }
    readonly property color fg: active ? Colors.onAccent : Colors.ink
    // Tiles with a page open it when clicked; the page has the on/off switch.
    StateLayer {
        tint: root.fg
        onClicked: root.hasPage ? root.openPage() : root.toggled()
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 10
        Glyph {
            text: root.icon
            size: 20
            color: root.fg
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label {
                Layout.fillWidth: true
                text: root.label
                color: root.fg
                font.weight: Font.DemiBold
            }
            Label {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.sublabel
                color: root.fg
                opacity: 0.75
                font.pixelSize: Theme.textSmall
            }
        }
        Glyph {
            visible: root.hasPage
            text: "󰅂"
            size: 16
            color: root.fg
        }
    }
}
