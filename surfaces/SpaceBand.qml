pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import "../components/band.js" as Band

// Leaning pictures beside each other from one side of the screen to the other, one open, with a line of their names below.
Item {
    id: root
    // [{id, name, use, icons, title, short, note, box, windows, front}], see SpacePiece.qml.
    property var items: []
    property int at: 0
    property real shown: 1
    // Where a piece comes from: {x, y, w, h, radius, solid}; solid means that it is a picture there too.
    property var slot
    property Item wall
    property Item soft
    property real upper
    property real high
    property real low
    // The slices of the bar have no ground of their own.
    property bool barBand: false
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property real gap: Config.pieceGap
    readonly property real lean: Theme.tanChosen * (high / 2 + gap + low)
    readonly property real past: lean + 2 * Theme.radiusPiece
    // The open one shows its picture whole, but for what the slant cuts off at both sides.
    readonly property real wide: {
        const box = items[at]?.box;
        return box ? box.width * high / box.height - Theme.tanChosen * high : width;
    }
    readonly property var goals: items.length && at >= 0 ? Band.lay(items.map(i => i.windows.length > 0), Math.min(at, items.length - 1), width, wide, Math.round(64 * Config.textScale), gap, past) : []
    // How much of the open one is on the screen.
    readonly property real openWidth: goals.length ? Math.min(width, goals[at].x + goals[at].w) - Math.max(0, goals[at].x) : wide
    property int over: -1
    // The new pieces of another list are at their places at once.
    property bool ready: false
    Timer {
        running: root.items.length > 0
        interval: 50
        onTriggered: root.ready = true
    }

    // The piece at a point of the band, or -1.
    function hit(x, y) {
        return y < upper || y > upper + high + gap + low ? -1 : Band.hit(goals, x + (y - upper - high / 2) * Theme.tanChosen);
    }
    // The window at a point of the open picture.
    function windowAt(x, y) {
        const p = pieces.itemAt(at);
        if (!p || y > upper + high)
            return null;
        const k = p.k * p.zoom, px = (x - p.x - p.pictureX) / k, py = (y - upper) / k;
        return [...items[at].windows].reverse().find(w => px >= w.x && px <= w.x + w.w && py >= w.y && py <= w.y + w.h) ?? null;
    }
    Repeater {
        id: pieces
        model: ScriptModel {
            values: root.items.map(i => i.id)
        }
        SpacePiece {
            band: root
        }
    }
}
