pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The island, open: one band below the bar from edge to edge. Each part of Config.dashboardTabs is a piece of it. One is open
// (ShellState.dash), the others are folded with a short summary. The cover, the clock and the weather of the island become their pieces.
Item {
    id: root
    // How far it is out of the island, 0 to 1.
    property real shown: 1
    property bool solid: false
    property Item island
    readonly property real k: Config.textScale
    readonly property int letters: Math.round(Config.controlsText * k)
    readonly property int rowTall: Math.round(Config.controlsHeight * k)
    readonly property real gap: Config.pieceGap
    readonly property real above: Theme.barHeight + Theme.barInset + gap
    readonly property real high: Math.min(Math.round(Config.dashboardHeight * k), height - above - Theme.barInset)
    readonly property rect covers: Qt.rect(0, 0, width, above + high)
    readonly property color glass: solid ? Colors.glassFull : Colors.glassBand
    // How far the first and the last piece go on past the screen: their slant and their corners do not show there.
    readonly property real past: Theme.tanChosen * high / 2 + 1.5 * Theme.radiusPiece

    readonly property var names: Config.dashboardTabs
    readonly property var here: names.filter(n => n === "music" ? Media.active !== null : n === "weather" ? Weather.enabled : n.startsWith("plugin:") ? Plugins.url(n, "Dash") !== "" : n === "work" ? Work.there || Config.notesFile !== "" : true)
    readonly property string open: here.includes(ShellState.dash) ? ShellState.dash : here.includes("today") ? "today" : here[0] ?? ""
    onOpenChanged: chosen = null

    // Folded, a piece is between these two wide: [the least, as it likes].
    readonly property var sizes: ({
            system: [158, 204],
            music: [110, 212],
            today: [224, 262],
            weather: [150, 190],
            storage: [156, 206],
            work: [168, 214]
        })
    function sizeOf(name) {
        return sizes[name] ?? [156, 206];
    }
    // Where each piece is: {x, w}, and how wide it is folded and open. On a narrow screen the folded ones make room, on a wide one they
    // take a part of what the open one has too much.
    readonly property var goals: {
        const folded = here.filter(n => n !== open), first = here[0], last = here[here.length - 1];
        const sum = i => folded.reduce((a, n) => a + sizeOf(n)[i] * k, 0);
        // The ends of the band are past the screen, and not a part of what is shared.
        const room = width - (here.length - 1) * gap, least = 600 * k, most = 1060 * k;
        const tight = Math.max(0, Math.min(1, (room - least - sum(0)) / Math.max(1, sum(1) - sum(0))));
        const more = Math.max(0, Math.min(0.35, (room - most - sum(1)) / Math.max(1, sum(1))));
        const size = n => (sizeOf(n)[0] + (sizeOf(n)[1] - sizeOf(n)[0]) * tight) * k * (1 + more);
        const wide = room - folded.reduce((a, n) => a + size(n), 0);
        const found = {};
        let x = -past;
        for (const n of names) {
            const there = here.includes(n), ends = (first === n ? past : 0) + (last === n ? past : 0);
            const w = !there ? 0 : (n === open ? wide : size(n)) + ends;
            found[n] = {
                x,
                w,
                fold: size(n) + ends,
                open: wide + ends
            };
            x += there ? w + gap : 0;
        }
        return found;
    }
    // Where a piece comes from: its own piece of the island, the ends of the island, or, where the bar has none, a line below the bar.
    readonly property var middle: island?.placeOf("today") ?? null
    function slot(name) {
        const own = island?.placeOf(name);
        if (own)
            return own;
        const goal = goals[name], line = {
            x: goal.x,
            y: above,
            w: goal.w,
            h: 1,
            before: Theme.tanChosen,
            after: Theme.tanChosen,
            radius: 0,
            tone: glass,
            late: true
        };
        if (!middle)
            return line;
        const start = island.placeOf("music") ?? middle, end = island.placeOf("weather") ?? middle;
        return Object.assign(line, {
            x: names.indexOf(name) < names.indexOf("today") ? start.x : end.x + end.w - 20,
            y: middle.y,
            w: 20,
            h: middle.h,
            radius: middle.radius
        });
    }

    Uses {
        on: true
        count: by => SystemStats.users += by
    }
    Uses {
        on: true
        count: by => Work.users += by
    }

    // Shale blurs only below what is drawn: without this the windows show sharp in the gaps between the pieces.
    Rectangle {
        x: Math.max(0, root.start?.x ?? 0)
        y: root.start?.y ?? 0
        width: Math.min(root.width, (root.end?.x ?? 0) + (root.end?.width ?? 0)) - x
        height: root.start?.height ?? 0
        color: Colors.veil
        opacity: 0.02 * root.shown
    }
    Repeater {
        id: pieces
        model: root.names
        DashPiece {
            panel: root
        }
    }
    function pieceOf(name) {
        for (let i = 0; i < pieces.count; i++)
            if (pieces.itemAt(i)?.name === name)
                return pieces.itemAt(i);
        return null;
    }
    readonly property Item piece: pieceOf(open)
    readonly property Item start: pieceOf(here[0])
    readonly property Item end: pieceOf(here[here.length - 1])

    function show(name) {
        ShellState.dash = name;
    }
    function step(d) {
        show(here[(here.indexOf(open) + d + here.length) % here.length]);
    }
    // The chosen row of the open piece, as in the ribbon.
    property var chosen: null
    function choose(row) {
        chosen = row;
    }
    // The keys come back from a field.
    function keysBack() {
        parent.forceActiveFocus();
    }

    // The open piece first; then tab, left and right or a number for another piece; space and [ ] drive the player from every piece.
    function handleKey(event) {
        const key = event.key;
        if (piece?.handleKey(event))
            return true;
        if (key === Qt.Key_Tab || key === Qt.Key_Right || key === Qt.Key_L)
            step(1);
        else if (key === Qt.Key_Backtab || key === Qt.Key_Left || key === Qt.Key_H)
            step(-1);
        else if (key >= Qt.Key_1 && key < Qt.Key_1 + here.length)
            show(here[key - Qt.Key_1]);
        else if (Media.active && key === Qt.Key_Space)
            Media.command("play-pause");
        else if (Media.active && key === Qt.Key_BracketLeft)
            Media.command("previous");
        else if (Media.active && key === Qt.Key_BracketRight)
            Media.command("next");
        else
            return false;
        return true;
    }
}
