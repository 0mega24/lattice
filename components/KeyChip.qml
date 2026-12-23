import QtQuick
import qs.config
import qs.theme

// The key that triggers something, in the look of Config.keyLabels: a bare letter (quiet), a chip,
// or a chip that shows only while alt is held. It keeps its place when it does not show, so
// nothing moves. flash() lights it briefly so you can see which key fired.
Rectangle {
    id: root
    required property string key
    property bool active: false
    // The bare letter's colour.
    property color tone: Colors.faint
    readonly property bool quiet: Config.keyLabels === "quiet"
    readonly property bool shown: enabled && (Config.keyLabels !== "alt" || ShellState.altHeld)
    implicitWidth: Math.max(quiet ? 12 : implicitHeight, label.implicitWidth + (quiet ? 0 : 10))
    implicitHeight: 18
    radius: Theme.radiusChip
    color: quiet || !shown ? "transparent" : active || lit ? Colors.accent : Colors.layer3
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
        opacity: root.shown ? 1 : 0
        color: root.quiet ? (root.active || root.lit ? Colors.accent : root.tone) : root.active || root.lit ? Colors.onAccent : Colors.dim
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.fast1
            }
        }
    }
}
