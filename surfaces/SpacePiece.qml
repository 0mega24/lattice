import QtQuick
import qs.config
import qs.theme
import qs.components

// One piece of the overview: a leaning picture of a workspace (or of a window), and below it its name on the same slant. It grows out
// of `slot`, for a workspace its slice of the bar: the glass of the slice goes down to be the name, the picture opens from it.
Item {
    id: root
    required property string modelData
    required property int index
    property var band
    readonly property var item: band.items[index] ?? ({})
    readonly property bool open: index === band.at
    readonly property bool first: index === 0
    readonly property bool last: index === band.items.length - 1
    readonly property real t: band.shown
    readonly property var goal: band.goals[index] ?? ({
            x: 0,
            w: 0
        })
    readonly property var slot: band.slot(item)
    property real goalX: goal.x
    property real goalW: goal.w
    readonly property bool settled: band.shown === 1 && band.ready
    Behavior on goalX {
        enabled: root.settled
        Unfold {}
    }
    Behavior on goalW {
        enabled: root.settled
        Unfold {}
    }
    // What is a picture where it comes from has its name below it already.
    readonly property real u: slot.solid ? 1 : t
    function mix(a, b) {
        return a + (b - a) * u;
    }
    // 0 folded, 1 open.
    property real wideOpen: open ? 1 : 0
    Behavior on wideOpen {
        enabled: root.settled
        Unfold {}
    }
    readonly property real tan: Theme.tanChosen
    x: slot.x + (goalX - slot.x) * t
    y: mix(slot.y, band.upper)
    width: Math.max(1, slot.w + (goalW - slot.w) * t)
    height: mix(slot.h, band.high)
    z: open ? 1 : 0

    // The picture is as high as the band. Where the open piece is wider, there is more wallpaper beside it.
    readonly property size box: item.box ?? Qt.size(1, 1)
    readonly property real k: band.high / Math.max(1, box.height)
    // Folded, it shows the window the keys are in from its left side.
    readonly property var front: item.front ?? null
    readonly property real lean: tan * band.high / 2
    // The picture goes on below both slanted sides, so the cut is through it: beside a window no wedge of wallpaper shows, which
    // would make the gap look uneven. Only what is on the screen counts; the open one gets a little larger for it where it must.
    readonly property real from: (first ? band.past : 0) - lean
    readonly property real till: goalW - (last ? band.past : 0) + lean
    readonly property real zoom: 1 + (Math.max(1, Math.min(1.3, (till - from) / (box.width * k))) - 1) * wideOpen
    readonly property real wide: box.width * k * zoom
    readonly property real folded: Math.max(Math.min(till - wide, from), from - (front?.x ?? box.width * 0.3) * k)
    readonly property real opened: (from + till - wide) / 2
    readonly property real pictureX: folded + (opened - folded) * wideOpen
    SpacePicture {
        id: picture
        box: root.box
        k: root.k
        margin: Math.max(2 * root.lean, (root.band.openWidth - root.box.width * root.k) / 2 + root.lean) + 2
        windows: root.item.windows ?? []
        wall: root.band.wall
        soft: root.band.soft
    }
    ShaderEffect {
        readonly property real lean: Math.ceil(root.tan * root.height / 2) + 1
        property vector2d full: Qt.vector2d(width, height)
        property vector2d body: Qt.vector2d(root.width, root.height)
        property vector2d at: Qt.vector2d(root.pictureX - picture.margin * root.zoom, 0)
        property vector2d size: Qt.vector2d(picture.width * root.zoom, picture.height * root.zoom)
        property real before: root.tan
        property real after: root.tan
        property real radius: root.mix(root.slot.radius, Theme.radiusPiece)
        property Item source: picture
        x: -lean
        width: root.width + 2 * lean
        height: root.height
        opacity: Math.min(1, 1.6 * root.u)
        fragmentShader: Qt.resolvedUrl("../components/shaders/space.frag.qsb")
    }

    // Its middle is on the line that the sides of the picture go on in.
    readonly property real shift: -(band.high / 2 + band.gap + band.low / 2) * tan
    Item {
        x: root.shift * root.u
        y: (root.band.high + root.band.gap) * root.u
        width: root.width
        height: root.mix(root.slot.h, root.band.low)
        Piece {
            anchors.fill: parent
            before: root.tan
            radius: root.mix(root.slot.radius, Theme.radiusPiece)
            readonly property color ground: Colors.blend(root.band.barBand ? Colors.alpha(Colors.bar, 0) : Colors.bar, Colors.glassBand, root.u)
            readonly property color calm: Colors.blend(ground, Colors.glassChosen, root.wideOpen)
            color: root.band.over === root.index && !root.open ? Colors.blend(calm, Colors.accent, 0.18) : calm
        }
        SpaceWords {
            anchors.fill: parent
            name: root.item.name ?? ""
            ink: root.item.use === "urgent" ? Colors.red : root.item.use === "free" && !root.open ? Colors.faint : Colors.glassInk
            icons: root.item.icons ?? []
            title: root.open ? root.item.title ?? "" : root.item.short ?? ""
            note: root.open && root.u > 0.6 ? root.item.note ?? "" : ""
            pad: root.mix(12, root.first ? root.band.past - root.shift + 12 : 20)
            tail: root.mix(12, root.last ? root.band.past + root.shift + 24 : 20)
            size: root.mix(17, 24)
            gap: root.mix(7, 12)
            letters: root.mix(Theme.textBar, root.band.letters)
        }
    }
}
