import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.components

// The small line at the top of a card: what it is, and one value at the end.
RowLayout {
    id: root
    property string text
    property string value: ""
    Layout.fillWidth: true
    Label {
        Layout.fillWidth: true
        text: root.text
        font.pixelSize: Theme.textSmall
        color: Colors.dim
    }
    Label {
        visible: text !== ""
        text: root.value
        font.pixelSize: Theme.textSmall
        color: Colors.dim
    }
}
