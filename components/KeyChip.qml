import QtQuick
import qs.theme

// The key that triggers something. flash() lights it briefly so you can see
// which key fired.
Rectangle {
    id: root
    required property string key
    property bool active: false
    implicitWidth: Math.max(implicitHeight, label.implicitWidth + 10)
    implicitHeight: 18
    radius: Theme.radiusChip
    color: active || lit ? Colors.accent : Colors.layer3
    border.width: active || lit ? 0 : 1
    border.color: Colors.rule
    property bool lit: false

    function flash() {
        lit = true;
        unlit.restart();
    }
    Timer {
        id: unlit
        interval: Motion.fast1 + 60
        onTriggered: root.lit = false
    }
    Behavior on color {
        ColorAnimation {
            duration: Motion.fast1
        }
    }
    Label {
        id: label
        anchors.centerIn: parent
        text: root.key
        mono: true
        font.pixelSize: Theme.textHint
        font.weight: Font.Medium
        color: root.active || root.lit ? Colors.onAccent : Colors.dim
    }
}
