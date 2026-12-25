.pragma library
// The messages of Shale's event stream (docs/stream.md in its repo) as state. Pure functions, tested by
// tests/messages.mjs.

// In the order in which they are set: what a card moves by (overview.card_move_ms) is there before its new box.
const kinds = ["monitors", "workspaces", "subspaces", "windows", "focus", "session", "overview", "thumbnails", "cards", "pick_place"];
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
