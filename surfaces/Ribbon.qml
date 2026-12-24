pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The right side of the bar, open: its slices turn the corner into a ribbon from the top of the screen to its bottom, as the pictures of
// the picker. The slice that was pressed is open, its neighbours stay folded above and below it, in the order of the bar: the last
// one is on top. It covers the window, so the places are those of the bar.
Item {
    id: root
    // How far it is out of the bar, 0 to 1.
    property real shown: 1
    property Item bar
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int rowTall: Math.round(Config.controlsHeight * Config.textScale)
    readonly property int foldTall: Math.round(Config.controlsFold * Config.textScale)
    readonly property real gap: Config.pieceGap
    readonly property real wide: Math.min(Config.controlsWidth * Config.textScale, width - 2 * Config.pickerGap)
    readonly property real start: width - Config.pickerGap - wide
    readonly property real high: (bar?.y ?? 0) + (bar?.groupY ?? 0)
    readonly property bool band: bar?.band ?? false
    readonly property color glass: band ? Colors.glassFull : Colors.glassBand
    readonly property real rise: Theme.tanChosen
    // How far the first and the last piece go on past the screen: their slant and their corners do not show there.
    readonly property real past: rise * wide / 2 + 2 * Theme.radiusPiece

    // The left side of the last one hangs lower: this much more of it stands above the edge.
    readonly property real hang: Math.round(rise * wide / 4)

    // From the top down. What the bar does not have comes last and grows out of the edge.
    readonly property var pieces: Switches.all
    readonly property var names: {
        const all = ["power", "notifications", "battery", "levels", "bluetooth", "network", "switches", "authix", "tray"].filter(n => pieces[n].there ?? true);
        const here = [...(bar?.pieceNames ?? [])].reverse().filter(n => all.includes(n));
        return here.concat(all.filter(n => !here.includes(n)));
    }
    readonly property string open: names.includes(ShellState.section) ? ShellState.section : names.includes("levels") ? "levels" : names[0]
    onOpenChanged: chosen = null
    // Where the slice of each stands in the bar: {x, w}.
    function slot(name) {
        return bar?.placeOf(name) ?? {
            x: width,
            w: Theme.barGroup
        };
    }

    // A folded piece is one low line. The open one is as tall as its content, or scrolls. The height that is left goes to the levels,
    // which stay open beside it, and where they have enough the switches open too.
    readonly property int least: Math.round(220 * Config.textScale)
    readonly property int switchesTall: Config.controls.filter(n => pieces[n] && !pieces[n].sheet && (pieces[n].there ?? true)).length * (rowTall + 2) + 52 + (low ? 0 : 28)
    readonly property bool low: foldTall < 58
    readonly property var plan: {
        const n = names.length, tall = {};
        names.forEach(name => tall[name] = foldTall);
        // The left side of the last one hangs lower.
        const under = names[n - 1] === open ? Math.round(rise * wide / 2) : hang;
        const mine = open === "levels" ? least : (pieces_.itemAt(names.indexOf(open))?.natural ?? 300) + (names[n - 1] === open ? under : 0);
        let room = height - (n - 1) * gap - (n - 1) * foldTall - (names[n - 1] === open ? 0 : under);
        const levels = names.includes("levels") && !shut.includes("levels") && open !== "levels" && room - Math.min(mine, 320 * Config.textScale) >= least - foldTall;
        tall[open] = open === "levels" ? room : Math.min(mine, levels ? room - least + foldTall : room);
        const free = room - tall[open];
        if (levels)
            tall.levels = foldTall + free;
        else
            tall[open] = room;
        const has = tall.levels - switchesTall + foldTall, also = levels ? ["levels"] : [];
        const more = open !== "switches" && names.includes("switches") && !shut.includes("switches");
        if (more && !levels && open !== "levels" && free >= switchesTall - foldTall) {
            tall.switches = switchesTall;
            tall[open] = room - switchesTall + foldTall;
            also.push("switches");
        } else if (more && names.includes("levels") && has >= Config.controlsLevel * Config.textScale) {
            tall.levels = has;
            tall.switches = switchesTall;
            also.push("switches");
        }
        return {
            tall,
            also,
            under: names[n - 1] === open ? 0 : under
        };
    }
    property var also: []
    // Delayed: a piece that opens loads its content, and that has a say in the plan.
    Binding {
        root.also: root.plan.also
        delayed: true
    }
    // Where each piece of the ribbon is: {y, h}.
    readonly property var goals: {
        const found = [];
        let y = -past;
        names.forEach((name, i) => {
            const h = plan.tall[name] + (i === 0 ? past : 0) + (i === names.length - 1 ? past + plan.under : 0);
            found.push({
                y,
                h
            });
            y += h + gap;
        });
        return found;
    }
    Repeater {
        id: pieces_
        model: root.names
        RibbonPiece {
            panel: root
        }
    }
    readonly property Item piece: {
        for (let i = 0; i < pieces_.count; i++)
            if (pieces_.itemAt(i)?.name === open)
                return pieces_.itemAt(i);
        return null;
    }

    // What was folded by hand stays so until it is opened again.
    property var shut: []
    function toggle(name) {
        if (open !== name && !also.includes(name)) {
            show(name);
            return;
        }
        // One of them is always open: the ribbon reaches from the top of the screen to its bottom.
        const next = open !== name ? open : also.find(n => n !== name) ?? (names.includes("levels") ? "levels" : names.find(n => n !== name));
        show(next);
        shut = shut.concat([name]);
    }
    function show(name) {
        chosen = null;
        shut = shut.filter(n => n !== name);
        ShellState.section = name;
    }
    function step(d) {
        show(names[(names.indexOf(open) + d + names.length) % names.length]);
    }

    // The chosen row or column of the open piece; none, and the keys are for the ribbon.
    property var chosen: null
    function choose(row) {
        chosen = row;
    }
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
    function handleRelease(event) {
        if (!event.isAutoRepeat)
            piece?.body?.letGo?.();
    }
    function handleKey(event) {
        const k = event.key, control = event.modifiers & Qt.ControlModifier, alt = event.modifiers & Qt.AltModifier;
        // A piece with fields of its own (the codes) takes its keys first.
        if (piece?.body?.handleKey?.(event))
            return true;
        const all = targets(piece?.body);
        const columns = all.length > 0 && !!all[0].tall;
        const now = all.includes(chosen) ? chosen : columns ? all[0] : null;
        const up = k === Qt.Key_Up || control && k === Qt.Key_K, down = k === Qt.Key_Down || control && k === Qt.Key_J;
        const back = k === Qt.Key_Left, next = k === Qt.Key_Right;
        const press = k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space;
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            step(k === Qt.Key_Tab ? 1 : -1);
        } else if (now?.adjusted && (back || next || !control && ["h", "l", "-", "+", "="].includes(event.text))) {
            chosen = now;
            now.adjusted(back || event.text === "h" || event.text === "-" ? -1 : 1);
        } else if (up || down) {
            // The whole ribbon is one list: past the last row comes the first one of the next piece.
            const to = now ? all.indexOf(now) + (up ? -1 : 1) : up ? -1 : 0;
            if (to < 0 || to >= all.length) {
                step(up ? -1 : 1);
                Qt.callLater(() => {
                    const rows = targets(piece?.body);
                    chosen = rows[up ? rows.length - 1 : 0] ?? null;
                    piece?.reveal(chosen);
                });
            } else {
                chosen = all[to];
                piece?.reveal(chosen);
            }
        } else if (press) {
            if (now?.startHold)
                event.isAutoRepeat || now.startHold();
            else if (now)
                now.activate();
            else
                chosen = all[0] ?? null;
        } else if (now?.dismiss && event.text.toLowerCase() === "x" && now.drops) {
            now.dismiss();
        } else if (event.text.length === 1 && !control && !alt) {
            // The open piece first: its letters may stand elsewhere too. Caps Lock turns the letters around.
            const other = event.text === event.text.toLowerCase() ? event.text.toUpperCase() : event.text.toLowerCase();
            const row = all.find(t => t.key === event.text), act = letter(event.text) ?? letter(other);
            if (row) {
                chosen = row;
                if (row.startHold)
                    event.isAutoRepeat || row.startHold();
                else
                    row.activate();
            } else if (event.text === "r" && pieces[open].flip?.can)
                pieces[open].flip.act();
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
            u: () => show("levels"),
            g: () => show("levels"),
            e: () => settings(2),
            C: () => Notifs.clear(),
            X: () => Notifs.clear(),
            W: () => pieces.network.flip.can && pieces.network.flip.act(),
            B: () => pieces.bluetooth.flip.can && pieces.bluetooth.flip.act()
        })
    // The letters work whether or not their row is in the switches.
    function letter(text) {
        const name = Object.keys(pieces).find(n => pieces[n].key === text && (pieces[n].there ?? true) && (!pieces[n].sheet || names.includes(n)));
        return name ? () => pieces[name].sheet ? show(name) : pieces[name].act() : others[text];
    }
    function settings(tab) {
        ShellState.settingsTab = tab;
        ShellState.go("settings");
    }
}
