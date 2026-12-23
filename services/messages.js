.pragma library
// The messages of Shale's event stream (docs/stream.md in its repo) as state. Pure functions, tested by
// tests/messages.mjs.

const maps = ["screens", "workspaces", "sections", "windows"];
const single = ["focus", "session"];

function same(a, b) {
    return JSON.stringify(a) === JSON.stringify(b);
}

// The parts of `state` that a `full` or `patch` message makes different, as new objects. A part that stays the
// same is not in the answer: a new object runs every binding on it again.
function changes(state, message) {
    const out = {}, full = message.type === "full";
    for (const kind of maps) {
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
    for (const kind of single) {
        if (message[kind] && !same(message[kind], state[kind]))
            out[kind] = message[kind];
    }
    return out;
}

// What the bar and the desktop widgets need of the windows, so that a new title or box changes nothing there.
// used: section id -> "urgent" or "used". covered: screen id -> true when a window that does not float is on it.
function summary(windows) {
    const used = {}, covered = {};
    for (const id in windows) {
        const w = windows[id];
        if (w.section !== null && used[w.section] !== "urgent")
            used[w.section] = w.flags.includes("urgent") ? "urgent" : "used";
        if (w.screen !== null && w.visible && (w.mode !== "floating" || w.fullscreen || w.maximized))
            covered[w.screen] = true;
    }
    return { used, covered };
}
