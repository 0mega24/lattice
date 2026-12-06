import QtQuick
import qs.config
import qs.theme
import qs.services

Rectangle {
    id: root
    property bool checked
    // Colours when on; tiles that are already accent-filled invert them.
    property color checkedColor: Colors.accent
    property color knobOnColor: Colors.onAccent
    signal toggled
    implicitWidth: 48
    implicitHeight: 28
    radius: height / 2
    color: checked ? checkedColor : Colors.layer3
    border.width: checked ? 0 : 2
    border.color: Colors.dim
    Behavior on color {
        CAnim {}
    }
    Rectangle {
        property real knob: root.checked ? 20 : area.pressed ? 22 : 14
        width: knob
        height: knob
        radius: knob / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? root.width - width - 4 : (root.height - height) / 2 + 1
        color: root.checked ? root.knobOnColor : Colors.dim
        Behavior on x {
            Anim {
                duration: Motion.moderate2
                easing.bezierCurve: Motion.expressive
            }
        }
        Behavior on knob {
            Anim {
                duration: Motion.moderate1
            }
        }
        Behavior on color {
            CAnim {}
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
