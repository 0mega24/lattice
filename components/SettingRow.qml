import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services

RowLayout {
    id: root
    property string icon
    property string label
    property string sublabel
    property bool checked
    signal toggled
    spacing: 12
    Glyph {
        visible: root.icon.length > 0
        text: root.icon
        size: 18
        color: Colors.dim
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0
        Label {
            Layout.fillWidth: true
            text: root.label
        }
        Label {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.sublabel
            color: Colors.dim
            font.pixelSize: Theme.textSmall
            wrapMode: Text.WordWrap
        }
    }
    Toggle {
        checked: root.checked
        onToggled: root.toggled()
    }
}
