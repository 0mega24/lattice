import QtQuick
import qs.config
import qs.theme
import qs.components

// One slice of the bar: glass as the island has it. The slant is a cut between two neighbors: a side that faces nothing is straight,
// and the last one of the line runs off the screen, as the launcher does. On the solid bar of monocle it is a part of
// that and shows only what is chosen or under the pointer.
Item {
    id: root
    property bool band: false
    // Whether the module shows; the Loader follows it, so a hidden module leaves no gap.
    property bool shown: true
    // There is nothing before it, after it; or the edge of the screen is there.
    property bool opens: false
    property bool closes: false
    property bool atLeft: false
    property bool atRight: false
    // How wide what is in it is, and how far from the middle that stands when its two sides differ.
    property real content: 0
    readonly property real nudge: (wideBefore - wideAfter) / 2
    readonly property real past: Theme.barInset + Theme.radiusBar
    property bool over: false
    // It shares the ground of a block with its neighbors (Config.barBlocks): a shape of its own shows only on what is chosen or under the pointer.
    property bool inside: false
    // It is the first or the last one there.
    property bool leads: false
    property bool trails: false
    // The one rule for the room in the bar (Theme.barPad). A piece at the edge of the screen runs on to it, so that gap counts.
    readonly property real wideBefore: inside && !leads ? Theme.barSpace : Math.max(0, Theme.barPad - (atLeft ? Theme.barInset : 0))
    readonly property real wideAfter: inside && !trails ? Theme.barSpace : Math.max(0, Theme.barPad - (atRight ? Theme.barInset : 0))
    property bool chosen: false
    readonly property color ground: chosen ? Colors.glassChosen : band || inside ? Colors.alpha(Colors.glassInk, over ? 0.12 : 0) : over ? Colors.barHover : Colors.bar
    property color fill: ground
    visible: shown
    implicitHeight: Theme.barGroup
    implicitWidth: content + wideBefore + wideAfter
    Piece {
        z: -1
        anchors.fill: parent
        anchors.leftMargin: root.atLeft && !root.inside ? -root.past : root.inside ? Math.max(0, root.wideBefore - Theme.barSpace) : 0
        anchors.rightMargin: root.atRight && !root.inside ? -root.past : root.inside ? Math.max(0, root.wideAfter - Theme.barSpace) : 0
        anchors.topMargin: root.inside ? 3 : 0
        anchors.bottomMargin: root.inside ? 3 : 0
        before: !root.inside && (root.opens || root.atLeft) ? 0 : Theme.tanChosen
        after: !root.inside && (root.closes || root.atRight) ? 0 : Theme.tanChosen
        Behavior on before {
            Glide {}
        }
        Behavior on after {
            Glide {}
        }
        radiusBefore: root.opens || root.atLeft ? Theme.radiusBar : Theme.radiusCut
        radiusAfter: root.closes || root.atRight ? Theme.radiusBar : Theme.radiusCut
        color: root.fill
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
}
