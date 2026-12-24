import QtQuick
import qs.theme

// What is on or off, as a small block that goes from side to side.
Rectangle {
    id: root
    property bool on: false
    signal flipped
    implicitWidth: 42
    implicitHeight: 22
    radius: 7
    opacity: enabled ? 1 : 0.5
    color: on ? Colors.accent : Colors.alpha(Colors.glassInk, 0.22)
    Behavior on color {
        ColorAnimation {
            duration: Motion.moderate1
        }
    }
    Rectangle {
        x: root.on ? parent.width - width - 4 : 4
        anchors.verticalCenter: parent.verticalCenter
        width: 14
        height: 14
        radius: 4
        color: root.on ? Colors.onAccent : Colors.glassInk
        Behavior on x {
            Glide {}
        }
    }
    MouseArea {
        anchors.fill: parent
        anchors.margins: -8
        cursorShape: Qt.PointingHandCursor
        onClicked: root.flipped()
    }
}
