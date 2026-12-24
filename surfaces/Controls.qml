pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The controls: the status line of the bar with the rest of its icons. The slices of the bar stay as they are; the switches and what
// is not in the bar come out to their left. The icon that is open has its section below it (ControlSheet), on the same slant.
// It covers the window, so the places are those of the bar.
Item {
    id: root
    // How far it is out of the bar, 0 to 1.
    property real shown: 1
    property Item bar
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int rowTall: Math.round(Config.controlsHeight * Config.textScale)
    readonly property int fold: Math.round(Config.controlsFold * Config.textScale)
    readonly property real high: (bar?.y ?? 0) + (bar?.groupY ?? 0)

    function mix(a, b, t) {
        return a + (b - a) * t;
    }

    readonly property var pieces: Switches.all
    // In the bar (Config.barStatus), and what comes out beside it (Config.controls), by name and in order.
    readonly property var still: bar?.statusItem?.names ?? []
    readonly property var extra: (Recorder.recording ? ["record"] : []).concat(Config.controls.filter(n => pieces[n] && (pieces[n].there ?? true) && !still.includes(n)))
    readonly property var names: extra.concat(still)
    readonly property string open: names.includes(ShellState.section) && pieces[ShellState.section].sheet ? ShellState.section : ""
    // Where the keys are: the open piece, or a switch.
    property string at: ""
    Component.onCompleted: {
        if (open === "")
            ShellState.section = names.find(n => pieces[n].sheet) ?? "";
        at = open;
    }
    onOpenChanged: {
        chosen = null;
        at = open;
    }

    // Where each slice is now: {x, w}.
    readonly property real start: bar?.statusStart ?? width - Theme.barInset
    readonly property var places: {
        const found = {};
        for (const n of still)
            found[n] = bar.statusItem.places[n] ? {
                x: start + bar.statusItem.places[n].x,
                w: bar.statusItem.places[n].w
            } : undefined;
        let x = start;
        for (let i = extra.length - 1; i >= 0; i--) {
            const n = extra[i], w = slices.itemAt(i)?.implicitWidth ?? fold;
            // The switches stand a little apart from what has a section.
            x -= w + Theme.barInset + (i < extra.length - 1 && !pieces[n].sheet !== !pieces[extra[i + 1]].sheet ? 2 * Theme.barInset : 0);
            // They come out from behind the first slice of the bar.
            found[n] = {
                x: mix(start - w, x, shown),
                w
            };
        }
        return found;
    }
    readonly property real reach: places[names[0]]?.x ?? start

    // The one slant of it all: how far something at this height, from the top of the bar's slices, is to the side.
    readonly property real tan: Theme.tanChosen
    function lean(y) {
        return -tan * (y - Theme.barGroup / 2);
    }
    // The sections begin below the bar, which is taller in monocle.
    readonly property real head: bar?.band ? Theme.barHeight + Theme.windowGap - (bar?.groupY ?? 0) : Theme.barGroup
    Repeater {
        id: sheets
        model: root.names.filter(n => root.pieces[n].sheet)
        ControlSheet {
            panel: root
        }
    }
    readonly property Item sheet: {
        for (let i = 0; i < sheets.count; i++)
            if (sheets.itemAt(i)?.name === open)
                return sheets.itemAt(i);
        return null;
    }
    Repeater {
        id: slices
        model: root.extra
        StatusSlice {
            required property string modelData
            name: modelData
            x: root.places[name]?.x ?? 0
            y: root.high
            width: implicitWidth
            height: implicitHeight
            opacity: root.shown
            band: root.bar?.band ?? false
            awake: true
            chosen: root.open === name
            focused: root.at === name && !what.sheet
            onPressed: root.press(name)
        }
    }

    // The chosen row or column of the sheet; none, and the keys are for the piece itself.
    property var chosen: null
    function targets(from) {
        const found = [];
        function walk(item) {
            for (const child of item.children) {
                if (!child.visible)
                    continue;
                if (typeof child.activate === "function")
                    found.push(child);
                else
                    walk(child);
            }
        }
        if (from)
            walk(from);
        return found.filter(t => t.enabled);
    }
    function show(name) {
        at = name;
        chosen = null;
        if (pieces[name].sheet)
            ShellState.section = name;
    }
    function press(name) {
        pieces[name].sheet ? show(name) : pieces[name].act();
    }
    function side(d) {
        show(names[(names.indexOf(at) + d + names.length) % names.length]);
    }
    function handleKey(event) {
        const k = event.key, control = event.modifiers & Qt.ControlModifier;
        const all = at === open ? targets(sheet?.body) : [];
        // The sheet is of columns or of rows; the first column has the keys at once.
        const columns = all.length > 0 && all.every(t => t.tall);
        const now = all.includes(chosen) ? chosen : columns ? all[0] : null;
        const up = k === Qt.Key_Up || control && k === Qt.Key_K, down = k === Qt.Key_Down || control && k === Qt.Key_J;
        const back = k === Qt.Key_Left || k === Qt.Key_Backtab, next = k === Qt.Key_Right || k === Qt.Key_Tab;
        if (columns && (up || down || !control && ["h", "l", "-", "+", "="].includes(event.text))) {
            chosen = now;
            now.adjusted(down || event.text === "h" || event.text === "-" ? -1 : 1);
        } else if (up || down) {
            const to = all.indexOf(now) + (up ? -1 : 1);
            chosen = to < 0 ? null : all[Math.min(to, all.length - 1)] ?? null;
            sheet?.reveal(chosen);
        } else if (back || next) {
            // Past the columns to the next piece.
            const to = all.indexOf(now) + (next ? 1 : -1);
            columns && to >= 0 && to < all.length ? chosen = all[to] : side(next ? 1 : -1);
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
            now ? now.activate() : at !== open ? press(at) : chosen = all[0] ?? null;
        else if (now?.dismiss && event.text.toLowerCase() === "x")
            now.dismiss();
        else if (event.text.length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            // The sheet first: its letters may stand elsewhere too. Caps Lock turns the letters around.
            const other = event.text === event.text.toLowerCase() ? event.text.toUpperCase() : event.text.toLowerCase();
            const row = all.find(t => t.key === event.text), act = letter(event.text) ?? letter(other);
            if (row)
                row.activate();
            else if (act)
                act();
            else
                return false;
        } else
            return false;
        return true;
    }
    readonly property var others: ({
            v: () => Audio.toggleMute(),
            m: () => Audio.toggleMic(),
            g: () => show("levels"),
            e: () => settings(2),
            W: () => {
                if (Network.status.hasWifi && !Network.busy)
                    Network.run({
                        action: "radio",
                        enabled: !Network.status.wifi
                    });
            },
            B: () => {
                if (Bt.adapter)
                    Bt.toggle();
            }
        })
    // The letters work whether or not their piece is in the row; a sheet needs its piece.
    function letter(text) {
        const name = Object.keys(pieces).find(n => pieces[n].key === text && (pieces[n].there ?? true) && (n !== "record" || Recorder.recording) && (!pieces[n].sheet || names.includes(n)));
        return name ? () => press(name) : others[text];
    }
    function settings(tab) {
        ShellState.settingsTab = tab;
        ShellState.go("settings");
    }
}
