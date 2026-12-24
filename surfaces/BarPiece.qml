import QtQuick
import qs.config
import qs.theme
import qs.components

// One slice of the bar: glass as the island has it, cut on both sides by the one slant. On the solid bar of monocle it is a part of
// that and shows only what is chosen or under the pointer.
Item {
    id: root
    property bool band: false
    // Whether the module shows; the Loader follows it, so a hidden module leaves no gap.
    property bool shown: true
    property bool over: false
    property bool chosen: false
    readonly property color ground: chosen ? Colors.glassChosen : band ? Colors.alpha(Colors.glassInk, over ? 0.12 : 0) : over ? Colors.barHover : Colors.bar
    property color fill: ground
    visible: shown
    implicitHeight: Theme.barGroup
    Piece {
        z: -1
        anchors.fill: parent
        before: Theme.tanChosen
        radius: Theme.radiusBar
        color: root.fill
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
}
