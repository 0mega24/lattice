pragma ComponentBehavior: Bound
import QtQuick
import qs.components
import qs.config
import qs.theme
import qs.services

// The settings: the line and the sheet of the launcher. The line has the sections, the sheet the rows of the open one in columns, or
// what was found in all of them. SettingsPages has the rows, SettingsSheet and SettingsLine draw them; here are the keys.
Item {
    id: root
    // How far it is in, 0 to 1.
    property real shown: 1
    // Over one full window.
    property bool band: false
    readonly property color glass: band ? Colors.glassFull : Colors.glass
    readonly property int letters: Math.round(Config.launcherText * Config.textScale)
    readonly property int section: Math.max(0, Math.min(pages.sections.length - 1, ShellState.settingsTab))
    readonly property string words: line.field.text.trim()
    // What the sheet has: the name of a section, or "find". It follows once the words of the last one are gone.
    readonly property string wanted: words ? "find" : pages.sections[section][0]
    property string kind: ""
    onWantedChanged: {
        at = "";
        told = null;
        if (kind)
            sheet.change(() => kind = wanted);
    }

    SettingsPages {
        id: pages
        displays: draft
    }
    DisplaysDraft {
        id: draft
    }
    readonly property var groups: kind === "find" ? pages.find(words, pages.sections[section][0]) : pages.groups(kind, Config.settingsAll)

    FontMetrics {
        id: plain
        font.family: Theme.faces.words.family
        font.variableAxes: Theme.faces.words.axes
        font.weight: Theme.faces.words.weight
        font.pixelSize: root.letters
    }
    FontMetrics {
        id: bold
        font.family: Theme.faces.title.family
        font.variableAxes: Theme.faces.title.axes
        font.weight: Theme.faces.title.weight
        font.pixelSize: root.letters
    }
    function wide(list, metrics) {
        return Math.max(0, ...list.map(t => Math.ceil(metrics.advanceWidth(t))));
    }
    // What stands at the end of a row: its widest value, so nothing moves when it changes.
    function endWide(r) {
        const k = Config.textScale;
        return r.kind === "switch" ? 42 : r.kind === "number" ? 88 * k + 12 + Math.max(50 * k, wide(r.longest, bold)) : r.kind === "text" ? 190 * k + (r.tone ? 26 : 0) : r.kind === "tones" ? 7 * 28 : r.kind === "none" ? 0 : Math.min(260 * k, 1.04 * wide(r.longest ?? [r.shows()], plain));
    }
    // The groups cut into columns, with their widths from what is in them.
    readonly property var columns: {
        const found = [], scale = plain.font.pixelSize / 15;
        const cut = [];
        for (const g of groups) {
            if (g.map) {
                cut.push({
                    map: true,
                    cells: []
                });
                continue;
            }
            const cells = [
                {
                    head: g.head,
                    tone: g.tone,
                    least: g.least
                }
            ].concat(g.rows.map(row => ({
                        row
                    })));
            // A short group stands below the one before it, with a line between them.
            const last = cut[cut.length - 1];
            if (last && !last.map && !g.alone && !last.alone && last.cells.length + 1 + cells.length <= sheet.rows) {
                last.cells.push({}, ...cells);
                continue;
            }
            for (let i = 0; i < cells.length; i += sheet.rows)
                cut.push({
                    alone: g.alone,
                    cells: cells.slice(i, i + sheet.rows)
                });
        }
        const own = c => {
            const rows = c.cells.filter(o => o.row).map(o => o.row);
            // A list keeps its widths when a row goes from one column to the other.
            const names = wide(rows.map(r => r.name()).concat(...rows.filter(r => r.kind === "switch").map(r => r.longest ?? [])), plain);
            const ends = Math.max(0, ...rows.map(endWide));
            return Math.max(200 * scale, names + (ends ? 34 + ends : 0) + 54, wide([].concat(...c.cells.map(o => [o.head ?? "", o.least ?? ""])), bold) + 60);
        };
        // All columns are as wide as the widest, so the values stand below each other from page to page.
        const each = Math.max(0, ...cut.filter(c => !c.map).map(own));
        for (const c of cut)
            found.push(Object.assign(c, {
                w: Math.ceil((c.map ? 620 * scale : each) + (found.length || c.map ? 0 : 28))
            }));
        // Past the right side of the screen, as the first one is past the left one.
        if (found.length)
            found[found.length - 1].w += 34;
        // A short section has room: its columns grow and say what each setting does.
        const all = found.reduce((n, c) => n + c.w, 0), room = width + 60 - all;
        if (room > 0 && found.length) {
            // The rows of a list all have the same help: the line says it.
            const plainOnes = found.filter(c => c.cells.some(o => o.row?.help && !o.row.list));
            const own = plainOnes.length ? plainOnes : found;
            const more = Math.min(room / own.length, 520 * scale);
            for (const c of own) {
                c.w += Math.floor(more);
                c.helps = plainOnes.length > 0 && more > 120;
            }
            // No row gets wider than an eye can follow: behind them the glass goes on as a piece of its own.
            const rest = room - more * own.length;
            if (rest > 1)
                found.push({
                    w: Math.ceil(rest),
                    cells: []
                });
        }
        return found;
    }
    // Whether the row itself says all of its help (SettingsRow).
    function tells(row) {
        const column = columns.find(c => c.cells.some(o => o.row?.id === row.id));
        return !!column?.helps && plain.advanceWidth(row.help) < column.w - 54 - plain.advanceWidth(row.name()) - endWide(row) - 48;
    }
    readonly property var rows: [].concat(...groups.map(g => g.rows)).filter(r => r.kind !== "none")

    // The row the keys are for, by its id; none, and they are for the sections.
    property string at: ""
    readonly property var now: rows.find(r => r.id === at) ?? null
    // The row to tell about: that one, or the last one under the pointer.
    property var told: null
    // Of what was found the first is in use, so Enter takes it.
    onRowsChanged: if (kind === "find" && rows.length && !rows.some(r => r.id === at))
        choose(rows[0].id)
    function choose(id) {
        at = id ?? "";
        told = null;
        sheet.reveal(sheet.columns.findIndex(c => c.cells.some(o => o.row?.id === at)));
    }
    // What moves a row answers where it went.
    function follow(id) {
        if (typeof id === "string")
            choose(id);
    }
    function use(row) {
        if (!row?.can())
            return;
        if (row.kind === "text")
            sheet.edits(row.id);
        else {
            // Out of a text that was being typed.
            if (sheet.editing)
                root.forceActiveFocus();
            follow(row.press?.());
        }
    }
    function undo(row) {
        if (row?.changed?.())
            follow(row.reset());
    }
    function step(by) {
        const i = rows.findIndex(r => r.id === at);
        // Up from the first one: back to the sections.
        if (i === 0 && by < 0)
            choose("");
        else if (rows.length)
            choose(rows[i < 0 ? by > 0 ? 0 : rows.length - 1 : Math.max(0, Math.min(rows.length - 1, i + by))].id);
    }
    // The same height in another column, or the last row of one that is shorter.
    function aside(by) {
        const cols = sheet.columns, c = cols.findIndex(o => o.cells.some(r => r.row?.id === at));
        if (c < 0)
            return step(by);
        const row = cols[c].cells.findIndex(r => r.row?.id === at);
        for (let to = c + by; to >= 0 && to < cols.length; to += by) {
            const own = cols[to].cells.map((o, i) => [o, i]).filter(([o]) => o.row && o.row.kind !== "none");
            if (own.length)
                return choose((own.find(([, i]) => i >= row) ?? own[own.length - 1])[0].row.id);
        }
    }
    function go(i) {
        line.field.text = "";
        root.forceActiveFocus();
        ShellState.settingsTab = (i + pages.sections.length) % pages.sections.length;
    }
    // The section that has what is chosen, with that row in use.
    function visit() {
        const row = now, group = groups.find(g => g.rows.includes(row));
        if (!group)
            return;
        go(pages.sections.findIndex(s => s[0] === group.id));
        later = row.id;
    }
    property string later: ""
    onKindChanged: if (later && kind !== "find")
        Qt.callLater(() => {
            choose(later);
            later = "";
        })

    function moves(event) {
        const k = event.key, control = event.modifiers & Qt.ControlModifier, sign = ["-", "_", "+", "="].indexOf(event.text);
        if (k === Qt.Key_Down || control && k === Qt.Key_J)
            step(1);
        else if (k === Qt.Key_Up || control && k === Qt.Key_K)
            step(-1);
        else if (now && (k === Qt.Key_Left || k === Qt.Key_Right))
            aside(k === Qt.Key_Right ? 1 : -1);
        else if (k === Qt.Key_PageDown || k === Qt.Key_PageUp)
            aside(k === Qt.Key_PageDown ? 1 : -1);
        else if (now?.step && now.can() && sign >= 0 && !control)
            follow(now.step(sign < 2 ? -1 : 1, false));
        else if (k === Qt.Key_Delete && now)
            undo(now);
        else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && now)
            use(now);
        else
            return false;
        return true;
    }
    function handleKey(event) {
        const k = event.key, shift = event.modifiers & Qt.ShiftModifier;
        if (line.field.activeFocus)
            return false;
        if (event.text === "/") {
            line.field.forceActiveFocus();
            return true;
        }
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            go(section + (k === Qt.Key_Tab ? 1 : -1));
            return true;
        }
        if (event.modifiers & Qt.AltModifier && k >= Qt.Key_1 && k < Qt.Key_1 + pages.sections.length || !event.modifiers && k >= Qt.Key_1 && k < Qt.Key_1 + pages.sections.length) {
            go(k - Qt.Key_1);
            return true;
        }
        const letter = [Qt.Key_H, Qt.Key_J, Qt.Key_K, Qt.Key_L].indexOf(k);
        if (shift && letter >= 0 && now?.shift && now.can()) {
            follow(now.shift([-1, 0, 0, 1][letter], [0, 1, -1, 0][letter]));
            return true;
        }
        if (event.text === ".") {
            Config.settingsAll = !Config.settingsAll;
            return true;
        }
        if (kind === "displays" && draft.handleKey(event) || moves(event))
            return true;
        if (now && k === Qt.Key_Space) {
            use(now);
            return true;
        }
        // With shift, further at once.
        if (now?.step && now.can() && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && (letter === 0 || letter === 3)) {
            follow(now.step(letter ? 1 : -1, shift));
            return true;
        }
        if (now && k === Qt.Key_Backspace) {
            choose("");
            return true;
        }
        if (!now && (k === Qt.Key_Left || k === Qt.Key_Right)) {
            go(section + (k === Qt.Key_Left ? -1 : 1));
            return true;
        }
        if (event.text.length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            // Caps Lock turns the letters around: then the other case is meant.
            const other = event.text === event.text.toLowerCase() ? event.text.toUpperCase() : event.text.toLowerCase();
            const hit = rows.find(r => r.key === event.text) ?? rows.find(r => r.key === other);
            if (hit) {
                choose(hit.id);
                use(hit);
                return true;
            }
        }
        return false;
    }

    Component.onCompleted: {
        kind = wanted;
        Qt.callLater(seek);
    }
    // After the window gave the keys to this part.
    function seek() {
        if (ShellState.settingsFind)
            line.field.forceActiveFocus();
        ShellState.settingsFind = false;
    }
    Connections {
        target: ShellState
        function onSettingsFindChanged() {
            Qt.callLater(root.seek);
        }
    }

    readonly property rect covers: Qt.rect(0, height - foot - ground.height, width, ground.height)
    // Above the keyboard on the screen.
    readonly property real foot: Config.launcherGap + (Extras.keyboard ? Extras.keyboardTall : 0)
    Item {
        id: ground
        readonly property real into: Math.max(0, Math.min(1, root.shown * 1.6))
        // The sheet grows out of the line, once that is there.
        readonly property real risen: Math.max(0, Math.min(1, (root.shown - 0.35) / 0.65))
        width: parent.width
        height: line.height + sheet.height + Config.pieceGap
        y: root.height - root.foot - height + (line.height + root.foot) * (1 - into)
        MouseArea {
            anchors.fill: parent
        }
        // Shale blurs only below what is drawn: without this the windows show sharp in the gaps between the pieces.
        Rectangle {
            y: sheet.height * (1 - ground.risen)
            width: parent.width
            height: parent.height - y
            color: Colors.veil
            opacity: 0.02
        }
        // A notch is about a column: less would settle back.
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: w => {
                const y = w.phase !== Qt.NoScrollPhase ? w.pixelDelta.y : w.angleDelta.y * 3.8 * Config.textScale;
                if (Math.abs(w.angleDelta.y) >= Math.abs(w.angleDelta.x))
                    sheet.scroll(-y);
            }
            onActiveChanged: if (!active)
                sheet.settle()
        }
        WheelHandler {
            orientation: Qt.Horizontal
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: w => {
                const x = w.phase !== Qt.NoScrollPhase ? w.pixelDelta.x : w.angleDelta.x * 3.8 * Config.textScale;
                if (Math.abs(w.angleDelta.x) > Math.abs(w.angleDelta.y))
                    sheet.scroll(-x);
            }
            onActiveChanged: if (!active)
                sheet.settle()
        }
        Swipe {
            onMoved: (dx, dy) => sheet.scroll(Math.abs(dy) > Math.abs(dx) ? -dy : -dx)
            onEnded: sheet.settle()
        }
        SettingsSheet {
            id: sheet
            width: parent.width
            height: implicitHeight
            opacity: Math.min(1, ground.risen * 3)
            transform: Scale {
                origin.y: sheet.height
                yScale: Math.max(0.01, ground.risen)
            }
            letters: root.letters
            glass: root.glass
            columns: root.columns
            at: root.at
            map: Component {
                DisplaysMap {
                    draft: root.plan
                    letters: root.letters
                }
            }
            onUsed: row => {
                root.told = row;
                root.use(row);
            }
            onUndone: row => root.undo(row)
            onHovered: row => root.told = row
            onDone: root.forceActiveFocus()
            onDropped: (row, on, below) => root.follow(row.onto?.(on, below))
        }
        SettingsLine {
            id: line
            y: parent.height - height
            width: parent.width
            height: Math.round(Config.launcherHeight * Config.textScale)
            letters: root.letters
            glass: root.glass
            sections: pages.sections
            section: root.section
            finding: root.words !== "" || field.activeFocus
            onPicked: i => root.go(i)
            readonly property var row: root.told ?? root.now
            said: {
                const row = root.rows.find(r => r.id === line.row?.id);
                // Where the row itself has room for its help, that is not here again.
                if (row)
                    return (row.usual && row.changed?.() ? Tr.t("settings.default", {
                            value: row.usual?.()
                        }) + " " : "") + (root.tells(row) ? "" : row.help);
                const n = root.rows.length;
                if (root.kind === "find")
                    return n ? Tr.t("settings.found", {
                        n
                    }) : "";
                return tight ? "" : root.kind === "displays" ? Tr.t("count.displays", {
                    n: draft.draft.length
                }) : Tr.t(root.kind === "keys" ? "count.shortcuts" : "count.settings", {
                    n,
                    groups: root.groups.length
                });
            }
            keys: sheet.editing ? [["enter", Tr.t("key.save")], ["esc", Tr.t("key.cancel")]] : field.activeFocus ? [["↑ ↓", Tr.t("key.choose")], ["enter", Tr.t("key.use")], ["tab", Tr.t("key.toSection")], ["esc", field.text ? Tr.t("key.clear") : Tr.t("key.back")]] : root.now ? (root.now.step ? [["− +", Tr.t("key.change")]] : []).concat([["enter", Tr.t("key.use")]]).concat(root.now.shift ? [["shift h j k l", Tr.t("key.move")]] : []).concat(root.now.changed?.() && root.told === null ? [["del", Tr.t("key.reset")]] : []) : [["← →", Tr.t("key.section")], ["↑ ↓", Tr.t("key.choose")]].concat(root.kind === "displays" ? !Displays.pending && !draft.dirty && draft.draft.length > 1 ? [["[ ]", Tr.t("key.screen")], ["shift h j k l", Tr.t("key.move")]] : [] : []).concat(["displays", "keys"].includes(root.kind) ? [] : [[".", Config.settingsAll ? Tr.t("key.fewer") : Tr.t("key.all")]]).concat([["esc", Tr.t("key.close")]])
        }
        Connections {
            target: line.field.Keys
            function onPressed(event) {
                const k = event.key;
                event.accepted = true;
                if (k === Qt.Key_Escape) {
                    if (line.field.text)
                        line.field.text = "";
                    else
                        root.forceActiveFocus();
                } else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                    root.now ? root.visit() : root.forceActiveFocus();
                } else if (k === Qt.Key_Backspace && !line.field.text) {
                    root.forceActiveFocus();
                } else if (!root.moves(event)) {
                    event.accepted = false;
                }
            }
        }
    }
    readonly property alias plan: draft
}
