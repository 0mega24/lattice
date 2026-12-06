import QtQuick
import qs.config
import qs.theme
import qs.services

Rectangle {
    id: root
    property string icon
    property real iconSize: 18
    property bool checked: false
    property bool tonal: false
    property string tooltip: ""
    property color iconColor: checked ? Colors.onAccent : Colors.ink
    readonly property alias hovered: layer.containsMouse
    signal clicked
    signal rightClicked
    implicitWidth: 36
    implicitHeight: 36
    radius: Math.min(width, height) / 2
    color: checked ? Colors.accent : tonal ? Colors.layer3 : "transparent"
    Behavior on color {
        CAnim {}
    }
    Glyph {
        anchors.centerIn: parent
        text: root.icon
        size: root.iconSize
        color: root.enabled ? root.iconColor : Colors.dim
        scale: layer.pressed ? 0.85 : 1
        Behavior on scale {
            Anim {
                duration: Motion.moderate1
                easing.bezierCurve: Motion.expressive
            }
        }
    }
    StateLayer {
        id: layer
        tint: root.checked ? Colors.onAccent : Colors.ink
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => e.button === Qt.RightButton ? root.rightClicked() : root.clicked()
    }
    Tooltip {
        target: layer
        text: root.tooltip
    }
}
