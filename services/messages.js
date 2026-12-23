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

// The sections of a screen, in their order.
function sectionsOn(sections, screen) {
    return Object.values(sections).filter(s => s.screen === screen).sort((a, b) => a.order - b.order);
}

// The section that a screen shows. With the dock away it can show several of one workspace side by side: then the
// focused one, or the first. A blank screen shows none.
function shownOn(sections, screen, focused) {
    const shown = sectionsOn(sections, screen).filter(s => s.shown);
    return shown.find(s => s.id === focused) ?? shown[0] ?? null;
}

// The workspaces of a screen, in the order of its sections, each with the ids of its sections there.
// `used` is the one of summary().
function workspacesOn(sections, screen, used) {
    const found = new Map();
    for (const s of sectionsOn(sections, screen)) {
        if (!found.has(s.workspace))
            found.set(s.workspace, { id: s.workspace, sections: [], shown: false, use: "" });
        const workspace = found.get(s.workspace);
        workspace.sections.push(s.id);
        workspace.shown = workspace.shown || s.shown;
        if (workspace.use !== "urgent")
            workspace.use = used[s.id] ?? workspace.use;
    }
    return [...found.values()];
}
