.pragma library
// The messages of Shale's event stream (docs/stream.md in its repo) as state. Pure functions, tested by
// tests/messages.mjs.

// In the order in which they are set: what a card moves by (overview.card_move_ms) is there before its new box.
const kinds = ["monitors", "workspaces", "subspaces", "windows", "focus", "session", "overview", "thumbnails", "cards", "tabs", "pick_place"];
const single = ["focus", "session", "overview", "pick_place"];

function same(a, b) {
    return JSON.stringify(a) === JSON.stringify(b);
}

// The parts of `state` that a `full` or `patch` message makes different, as new objects. A part that stays the
// same is not in the answer: a new object runs every binding on it again.
function changes(state, message) {
    const out = {}, full = message.type === "full";
    for (const kind of kinds) {
        if (single.includes(kind)) {
            if (kind in message && !same(message[kind], state[kind]))
                out[kind] = message[kind];
            continue;
        }
        const given = message[kind] ?? {};
        const next = full ? {} : Object.assign({}, state[kind]);
        for (const id in given) {
            if (given[id] === null)
                delete next[id];
            else
                next[id] = given[id];
        }
        if (!same(next, state[kind]))
            out[kind] = next;
    }
    return out;
}

// The id of the subspace whose place a window has. In a row over two monitors a window can be in view while its own subspace is on
// the other monitor or not shown: then the one of the same workspace that its monitor shows counts. Null in the scratchpad.
function homeOf(window, subspaces) {
    const own = subspaces[window.subspace];
    if (!own || own.monitor === window.monitor && (own.shown || !window.visible))
        return window.subspace;
    const there = subspacesOn(subspaces, window.monitor).filter(s => s.workspace === own.workspace);
    return (there.find(s => s.shown) ?? (own.monitor === window.monitor ? own : there[0]) ?? own).id;
}

// What the bar and the desktop widgets need of the windows, so that a new title or box changes nothing there.
// By subspace: used is "urgent" or "used", covered true with a window in it that does not float. Not by the `visible` of the
// window, which stays true on the old workspace while a switch moves. A column of a row can lie over the edge of two monitors: it
// covers the desktop of both.
function summary(windows, subspaces, monitors) {
    const used = {}, covered = {};
    for (const id in windows) {
        const w = windows[id], home = homeOf(w, subspaces);
        if (home === null)
            continue;
        if (used[home] !== "urgent")
            used[home] = w.flags.includes("urgent") ? "urgent" : "used";
        if (w.flags.includes("minimized") || (w.state === "floating" && !w.fullscreen && !w.maximized))
            continue;
        covered[home] = true;
        for (const s of w.visible ? Object.values(subspaces) : []) {
            if (s.shown && s.monitor !== w.monitor && s.workspace === subspaces[home]?.workspace && meets(w.box, monitors[s.monitor]?.box))
                covered[s.id] = true;
        }
    }
    return { used, covered };
}

function meets(a, b) {
    return !!a && !!b && a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height;
}

// The window that stands for a workspace: the one that had the keys last, by subspace in `last`, or the first. One in view goes
// before one that a row has moved out of view; on a hidden workspace none is in view.
function frontOf(windows, subspaces, last) {
    const seen = windows.filter(w => w.visible), own = seen.length ? seen : windows;
    return own.find(w => w.id === last[homeOf(w, subspaces)]) ?? own[0] ?? null;
}

// The scratchpad window that shows over all others on a monitor, or null: with its dialogs, the one that has the keys.
function calledOn(windows, monitor, focused) {
    const own = Object.values(windows).filter(w => monitor && w.scratchpad_monitor === monitor.id);
    return own.find(w => w.id === focused) ?? own[0] ?? null;
}

// The subspaces of a monitor, in their order.
function subspacesOn(subspaces, monitor) {
    return Object.values(subspaces).filter(s => s.monitor === monitor).sort((a, b) => a.order - b.order);
}

// The subspace that a monitor shows. With the dock away it can show several of one workspace side by side: then the
// focused one, or the first. A blank monitor shows none.
function shownOn(subspaces, monitor, focused) {
    const shown = subspacesOn(subspaces, monitor).filter(s => s.shown);
    return shown.find(s => s.id === focused) ?? shown[0] ?? null;
}

// The ids of the small workspaces (thumbnails) of a monitor in the open Overview.
function thumbnailsOn(thumbnails, subspaces, monitor) {
    return Object.keys(thumbnails).filter(id => subspaces[id]?.monitor === monitor).map(Number);
}

// The ids of the cards of a monitor in the open Overview: those of its small workspaces, which can be past its edge
// and over the next monitor. With none, those with their middle on it.
function cardsOn(state, monitor) {
    const own = thumbnailsOn(state.thumbnails, state.subspaces, monitor.id), box = monitor.box;
    return Object.keys(state.cards).filter(id => {
        if (Object.keys(state.thumbnails).length)
            return id in state.windows && own.includes(homeOf(state.windows[id], state.subspaces));
        const c = state.cards[id].box, x = c.x + c.width / 2, y = c.y + c.height / 2;
        return x >= box.x && x < box.x + box.width && y >= box.y && y < box.y + box.height;
    }).map(Number);
}

// The rows of tabs (windows that share a cell), by "CONNECTOR GROUP": {connector, box, tabs}. The box is the part on that monitor,
// `tabs` the ids from left to right. A row over the edge of two monitors is there for both; one without a height for none.
function tabRows(tabs, monitors) {
    const rows = {};
    for (const tab of Object.values(tabs).filter(t => t.box.width > 0).sort((a, b) => a.order - b.order)) {
        for (const { connector, area, in_use } of Object.values(monitors)) {
            const left = Math.max(tab.box.x, area.x), top = Math.max(tab.box.y, area.y);
            const right = Math.min(tab.box.x + tab.box.width, area.x + area.width), bottom = Math.min(tab.box.y + tab.box.height, area.y + area.height);
            if (!in_use || right <= left || bottom <= top)
                continue;
            const key = connector + " " + tab.group;
            rows[key] = rows[key] ?? { connector, box: { x: left, y: top, width: 0, height: bottom - top }, tabs: [] };
            const row = rows[key];
            row.box.width = right - row.box.x;
            row.tabs.push(tab.id);
        }
    }
    return rows;
}

// A color of Shale (#RRGGBB or #RRGGBBAA; of several the first) as [r, g, b, a] from 0 to 1, null when there is none.
function colorOf(text) {
    const m = /#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})?/i.exec(text ?? "");
    return m && m.slice(1).map(part => parseInt(part ?? "ff", 16) / 255);
}

// The workspaces of a monitor, in the order of its subspaces, each with the ids of its subspaces there.
// `used` is the one of summary().
function workspacesOn(subspaces, monitor, used) {
    const found = new Map();
    for (const s of subspacesOn(subspaces, monitor)) {
        if (!found.has(s.workspace))
            found.set(s.workspace, { id: s.workspace, subspaces: [], shown: false, use: "" });
        const workspace = found.get(s.workspace);
        workspace.subspaces.push(s.id);
        workspace.shown = workspace.shown || s.shown;
        if (workspace.use !== "urgent")
            workspace.use = used[s.id] ?? workspace.use;
    }
    return [...found.values()];
}
