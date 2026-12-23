.pragma library
// The messages of Shale's event stream (docs/stream.md in its repo) as state. Pure functions, tested by
// tests/messages.mjs.

// In the order in which they are set: what a card moves by (overview.move) is there before its new box.
const kinds = ["monitors", "workspaces", "subspaces", "windows", "focus", "session", "overview", "cards"];
const single = ["focus", "session", "overview"];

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

// What the bar and the desktop widgets need of the windows, so that a new title or box changes nothing there.
// used: subspace id -> "urgent" or "used". covered: monitor id -> true when a window that does not float is on it.
function summary(windows) {
    const used = {}, covered = {};
    for (const id in windows) {
        const w = windows[id];
        if (w.subspace !== null && used[w.subspace] !== "urgent")
            used[w.subspace] = w.flags.includes("urgent") ? "urgent" : "used";
        if (w.monitor !== null && w.visible && (w.mode !== "floating" || w.fullscreen || w.maximized))
            covered[w.monitor] = true;
    }
    return { used, covered };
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

// The ids of the cards of the open Overview with their middle in this box.
function cardsIn(cards, box) {
    return Object.keys(cards).filter(id => {
        const c = cards[id].box, x = c.x + c.width / 2, y = c.y + c.height / 2;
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
