import QtQuick
import qs.theme

// A state as text: [on] / [off]. Morphs wider and fills when switched on.
Rectangle {
    id: root
    property bool checked: false
    property string onText: "on"
    property string offText: "off"
    implicitHeight: 20
    implicitWidth: label.implicitWidth + (checked ? 20 : 14)
    radius: Theme.radiusChip
    color: checked ? Colors.accent : Colors.layer3
    Behavior on implicitWidth {
        NumberAnimation {
            duration: Motion.fast2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.standard
        }
    }
    Behavior on color {
        ColorAnimation {
            duration: Motion.fast2
        }
    }
    Label {
        id: label
        anchors.centerIn: parent
        text: root.checked ? root.onText : root.offText
        mono: true
        font.pixelSize: Theme.textSmall
        font.weight: root.checked ? Font.DemiBold : Font.Normal
        color: root.checked ? Colors.onAccent : Colors.dim
    }
}
