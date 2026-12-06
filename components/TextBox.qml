import QtQuick
import QtQuick.Controls
import qs.config
import qs.theme
import qs.services

TextField {
    id: root
    property string icon
    implicitHeight: 44
    color: Colors.ink
    placeholderTextColor: Colors.dim
    selectionColor: Colors.accent
    selectedTextColor: Colors.onAccent
    font.family: Theme.sans
    font.pixelSize: 14
    leftPadding: icon ? 44 : 16
    rightPadding: 16
    verticalAlignment: TextInput.AlignVCenter
    background: Rectangle {
        color: Colors.layer3
        radius: height / 2
        border.width: root.activeFocus ? 2 : 0
        border.color: Colors.accent
        Glyph {
            visible: root.icon.length > 0
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            size: 18
            color: root.activeFocus ? Colors.accent : Colors.dim
        }
    }
}
