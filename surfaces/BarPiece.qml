import QtQuick
import qs.config
import qs.theme
import qs.components

// One slice of the bar: glass as the island has it. The slant is a cut between two neighbours: a side that faces nothing is straight,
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
    // An end reaches the edge of the screen: what is in it stands in the middle of all that shows.
    readonly property real nudge: inside ? (wideBefore - wideAfter) / 2 : (atRight ? Theme.barInset : 0) / 2 - (atLeft ? Theme.barInset : 0) / 2
    readonly property real past: Theme.barInset + Theme.radiusBar
    property bool over: false
    // It shares the ground of a block with its neighbours (Config.barBlocks): a shape of its own shows only on what is chosen or under the pointer.
    property bool inside: false
    // It is the first or the last one there.
    property bool leads: false
    property bool trails: false
    // One distance between all that stands in a block, and one to its ends. The gap to the edge of the screen counts.
    readonly property real wideBefore: inside && !leads ? Config.barPad - 3 : Config.barPad + 1
    readonly property real wideAfter: inside && !trails ? Config.barPad - 3 : inside && atRight ? Config.barPad + 1 - Theme.barInset : Config.barPad + 1
    property bool chosen: false
    readonly property color ground: chosen ? Colors.glassChosen : band || inside ? Colors.alpha(Colors.glassInk, over ? 0.12 : 0) : over ? Colors.barHover : Colors.bar
    property color fill: ground
    visible: shown
    implicitHeight: Theme.barGroup
    Piece {
        z: -1
        anchors.fill: parent
        anchors.leftMargin: root.atLeft && !root.inside ? -root.past : root.inside && root.leads ? 4 : 0
        anchors.rightMargin: root.atRight && !root.inside ? -root.past : root.inside && root.trails && !root.atRight ? 4 : 0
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
