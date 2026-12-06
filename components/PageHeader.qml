import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services

RowLayout {
    id: root
    property string title
    property string back: ""
    default property alias actions: extra.data
    readonly property int extraCount: extra.children.length
    spacing: 6
    IconButton {
        visible: root.back.length > 0
        icon: "󰁍"
        onClicked: ShellState.go(root.back)
    }
    Label {
        Layout.fillWidth: true
        Layout.leftMargin: root.back ? 0 : 4
        text: root.title
        font.pixelSize: Theme.textTitle
        font.weight: Font.DemiBold
    }
    RowLayout {
        id: extra
        spacing: 4
    }
}
