import QtQuick
import qs.theme
import qs.components

// Example plugin: a group with a greeting. Enable it with "plugin:hello" in config bar.right.
Rectangle {
    property bool shown: true
    implicitWidth: text.implicitWidth + 20
    implicitHeight: Theme.barGroup
    radius: Theme.radiusGroup
    color: Colors.bar
    Label {
        id: text
        anchors.centerIn: parent
        text: "hello"
        mono: true
        font.pixelSize: Theme.textSmall
    }
}
