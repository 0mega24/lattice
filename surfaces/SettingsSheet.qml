pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.components

// The rows above the line, in columns from edge to edge, each as wide as what is in it. They follow the cut, and the sheet scrolls
// sideways. When it changes to other rows the pieces glide to their new widths, and the words come after.
Item {
    id: root
    property int letters: 15
    property color glass: Colors.glass
    // The columns: {w, cells: [{head, tone} | {row} | null], map, helps}, and which rows they are.
    property var columns: []
    property string kind: ""
    property Component map
    property string at: ""
    readonly property real cell: Theme.rowHeight + 2
    readonly property int rows: 8
    readonly property real gap: Config.pieceGap
    readonly property real lean: height / 2 * Theme.tanChosen
    implicitHeight: rows * cell + 20
    // A text is being typed.
    property bool editing: false
    signal used(var row)
    signal undone(var row)
    signal hovered(var row)
    signal done
    // A row was let go on another one, `below` its middle or above.
    signal dropped(var row, var on, bool below)

    // The first runs out of the screen, so do the last ones.
    readonly property real start: -30
    readonly property var places: {
        const found = [];
        let x = start;
        for (const c of columns) {
            found.push(x);
            x += c.w;
        }
        found.push(x);
        return found;
    }
    readonly property real most: Math.max(0, places[places.length - 1] - width - 30)

    property real goal: 0
    readonly property real pos: chase.value
    Follow {
        id: chase
        goal: root.goal
        near: 0.3
    }
    function home() {
        chase.slide = false;
        goal = 0;
        chase.slide = true;
    }
    onMostChanged: goal = Math.min(goal, most)
    function scroll(by) {
        goal = Math.max(0, Math.min(most, goal + by));
    }
    // Where column i stands first: the end of the one before it still shows.
    function rest(i) {
        return i <= 0 ? 0 : Math.min(most, places[i] - 22);
    }
    function settle() {
        let best = 0;
        for (let i = 0; i < columns.length; i++)
            if (Math.abs(rest(i) - goal) < Math.abs(best - goal))
                best = rest(i);
        goal = best;
    }
    function reveal(i) {
        if (i < 0)
            return;
        if (places[i] - goal < 0)
            goal = rest(i);
        else if (places[i + 1] - goal > width) {
            let j = i;
            while (j > 0 && places[i + 1] - rest(j - 1) <= width)
                j--;
            goal = rest(j);
        }
    }

    // 1: the pieces are where they belong; from `was` on the way there.
    property real there: 1
    property var was: []
    // How far the words are in.
    property real said: 1
    function pieces() {
        const found = [];
        for (let i = 0; i < pool.count; i++) {
            const p = pool.itemAt(i);
            if (p.visible)
                found.push({
                    x: p.x,
                    w: p.width
                });
        }
        return found.sort((a, b) => a.x - b.x);
    }
    // Shows other rows: `swap` puts them in once the words are gone.
    property var swap: null
    function change(to) {
        swap = to;
        turn.restart();
    }
    SequentialAnimation {
        id: turn
        NumberAnimation {
            target: root
            property: "said"
            to: 0
            duration: Motion.fast2
        }
        ScriptAction {
            script: {
                const before = root.pieces();
                root.swap();
                root.home();
                root.was = before;
                root.there = 0;
            }
        }
        ParallelAnimation {
            Unfold {
                target: root
                property: "there"
                to: 1
            }
            SequentialAnimation {
                PauseAnimation {
                    duration: Motion.moderate1
                }
                NumberAnimation {
                    target: root
                    property: "said"
                    to: 1
                    duration: Motion.moderate2
                }
            }
        }
    }

    readonly property int first: {
        let i = 0;
        while (i < columns.length - 1 && places[i + 1] < pos - 40)
            i++;
        return i;
    }
    Repeater {
        id: pool
        // Those in view and one more at each side; the narrowest is about that wide.
        model: Math.ceil(root.width / Math.round(220 * Config.textScale)) + 3
        Item {
            id: column
            required property int index
            readonly property int nth: root.first + ((index - root.first) % pool.count + pool.count) % pool.count
            readonly property var what: root.columns[nth] ?? null
            readonly property real goalX: (what ? root.places[nth] - root.pos : root.width + 80) + root.gap / 2
            readonly property real goalW: (what?.w ?? 240) - root.gap
            readonly property var old: root.was[nth - root.first] ?? {
                x: root.width + 80,
                w: goalW
            }
            x: root.there < 1 ? old.x + (goalX - old.x) * root.there : goalX
            width: root.there < 1 ? old.w + (goalW - old.w) * root.there : goalW
            height: root.height
            visible: x < root.width + root.lean && x + width > -root.lean
            Piece {
                anchors.fill: parent
                before: Theme.tanChosen
                color: root.glass
            }
            Loader {
                active: column.what?.map === true
                sourceComponent: root.map
                anchors.fill: parent
                anchors.leftMargin: 30 + root.lean
                anchors.rightMargin: 4 + root.lean
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                opacity: root.said
            }
            Item {
                id: words
                readonly property real before: column.nth === 0 ? 38 : 10
                x: before
                width: column.goalW - before - (column.nth === root.columns.length - 1 ? 44 : 10)
                height: parent.height
                opacity: root.said
                visible: opacity > 0
                Repeater {
                    model: root.rows
                    SettingsRow {
                        id: one
                        required property int index
                        readonly property var has: column.what?.cells?.[index] ?? null
                        visible: has !== null
                        y: 10 + index * root.cell
                        x: (root.height / 2 - y - height / 2) * Theme.tanChosen
                        width: words.width
                        height: root.cell - 2
                        letters: root.letters
                        row: has?.row ?? null
                        head: has?.head ?? ""
                        tone: has?.tone ?? has?.row?.colour
                        helps: column.what?.helps ?? false
                        chosen: row !== null && row.id === root.at
                        onUsed: root.used(row)
                        onUndone: root.undone(row)
                        onEntered: root.hovered(row)
                        onDone: root.done()
                        onEditedChanged: root.editing = edited
                        onDragged: (x, y) => root.drag(one, x, y)
                        onDropped: (x, y) => root.drop(one, x, y)
                        Connections {
                            target: root
                            function onEdits(id) {
                                if (one.row?.id === id && one.visible)
                                    one.edit();
                            }
                        }
                    }
                }
            }
        }
    }
    signal edits(string id)

    // The row under a point of the sheet.
    function rowAt(x, y) {
        for (let i = 0; i < pool.count; i++) {
            const c = pool.itemAt(i), lean = (height / 2 - y) * Theme.tanChosen;
            if (!c.what || x < c.x + lean || x > c.x + c.width + lean)
                continue;
            const cells = (c.what.cells ?? []).filter(o => o?.row);
            if (!cells.length)
                return null;
            const n = (y - 10) / cell, i0 = c.what.cells.indexOf(cells[0]), i1 = c.what.cells.lastIndexOf(cells[cells.length - 1]);
            const at = Math.max(i0, Math.min(i1, Math.floor(n)));
            return {
                row: c.what.cells[at].row,
                below: n - at > 0.5,
                x: c.x + lean,
                w: c.width,
                y: 10 + (at + (n - at > 0.5 ? 1 : 0)) * cell - 2
            };
        }
        return null;
    }
    // What is carried, and where it would land.
    property var carried: null
    function drag(item, x, y) {
        const p = item.mapToItem(root, x, y);
        carried = {
            name: item.row.name(),
            x: p.x,
            y: p.y,
            to: rowAt(p.x, p.y)
        };
    }
    function drop(item, x, y) {
        const p = item.mapToItem(root, x, y), to = rowAt(p.x, p.y);
        carried = null;
        if (to && to.row.id !== item.row.id)
            dropped(item.row, to.row, to.below);
    }
    Rectangle {
        visible: !!root.carried?.to
        x: (root.carried?.to?.x ?? 0) + 24
        y: root.carried?.to?.y ?? 0
        width: (root.carried?.to?.w ?? 60) - 48
        height: 3
        radius: 1
        color: Colors.accent
    }
    Piece {
        visible: root.carried !== null
        x: (root.carried?.x ?? 0) + 14
        y: (root.carried?.y ?? 0) - height / 2
        width: carriedName.implicitWidth + 32
        height: root.cell - 2
        radius: Theme.radiusBar
        before: Theme.tanChosen
        color: Colors.glassChosen
        Label {
            id: carriedName
            x: 16
            height: parent.height
            text: root.carried?.name ?? ""
            weight: Font.Bold
            font.pixelSize: root.letters
            color: Colors.glassInk
        }
    }
}
