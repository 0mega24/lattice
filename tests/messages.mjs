// services/messages.js against exchange.jsonl, recorded from Shale: a title, moves, a floating window, the
// monocle layout, a window that closed. Its last line is the state that Shale gave a new client at the end.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../services/messages.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const { calledOn, cardsOn, changes, colorOf, frontOf, homeOf, tabRows, thumbnailsOn, summary, shownOn, workspacesOn } = new Function(`${src}; return { calledOn, cardsOn, changes, colorOf, frontOf, homeOf, tabRows, thumbnailsOn, summary, shownOn, workspacesOn };`)();

const recording = name => readFileSync(new URL(name, import.meta.url), "utf8").trim().split("\n").map(JSON.parse);
const lines = recording("exchange.jsonl");
const { type, revision, ...end } = lines.pop();
let state = {};
for (const message of lines)
    state = { ...state, ...changes(state, message) };
assert.deepEqual(state, { ...end, thumbnails: {}, cards: {}, tabs: {} });
assert.deepEqual(changes(state, { type: "full", ...end }), {}, "the same state again changes nothing");

const win = more => ({ subspace: 1, monitor: 1, visible: true, state: "tiled", fullscreen: false, maximized: false, flags: [], ...more });
const cases = [
    ["a floating window leaves the desktop in view", [win({ state: "floating" })], { used: { 1: "used" }, covered: {} }],
    ["also a fullscreen one covers it", [win({ state: "floating", fullscreen: true })], { used: { 1: "used" }, covered: { 1: true } }],
    ["a minimized window", [win({ visible: false, flags: ["minimized"] })], { used: { 1: "used" }, covered: {} }],
    ["urgent wins, whatever the order", [win(), win({ flags: ["urgent"] }), win()], { used: { 1: "urgent" }, covered: { 1: true } }],
    ["the scratchpad", [win({ subspace: null, monitor: null, state: "scratchpad" })], { used: {}, covered: {} }]
];
for (const [name, windows, want] of cases)
    assert.deepEqual(summary(windows, {}, {}), want, name);

// dock.jsonl, recorded from Shale: the dock of a laptop goes, the shell goes through the workspaces, and the dock
// comes back with a screen that no config names. What the bar of each screen has after each change: its workspaces, *
// for a shown one, + for one with windows, then the subspace that stands for the screen.
const bars = [];
state = {};
for (const message of recording("dock.jsonl")) {
    state = { ...state, ...changes(state, message) };
    const { used } = summary(state.windows, state.subspaces, state.monitors);
    const bar = Object.values(state.monitors).sort((a, b) => a.connector < b.connector ? -1 : 1).map(monitor => {
        const cells = workspacesOn(state.subspaces, monitor.id, used).map(w => state.workspaces[w.id].name + (w.shown ? "*" : "") + (w.use ? "+" : ""));
        return [...cells, shownOn(state.subspaces, monitor.id, state.focus.subspace)?.id ?? "none"].join(" ");
    }).join(" | ");
    if (bar !== bars.at(-1))
        bars.push(bar);
}
assert.deepEqual(bars, [
    "1*+ 2 3 5 | 1* 2 3",
    "1*+ 2 3 5 | 1*+ 2 3",
    "1*+ 2 3 5", // side by side: the laptop's own part has the focus, then the other one
    "1*+ 2 3 3",
    "1+ 2* 3 6",
    "1+ 2 3* 7",
    "1+ 2* 3 6",
    "1*+ 2 3 5",
    "1*+ 2 3 3",
    "1+ 2* 3 6",
    "1*+ 2 3 5",
    "1*+ 2 3 5 | 1*+ 2 3",
    "1*+ 2 3 5 | 1*+ 2 3 | none", // the blank screen
    "1*+ 3 5 | 1+ 2* 4 | 2*+ 6" // a window opened there: shale gave it a workspace without windows
]);

// What the recording does not have: an urgent window in either part of a workspace, only the first part shown, an
// order that is not the one of the ids, and a screen that shows none.
const part = (id, more) => ({ id, workspace: 9, monitor: 1, order: id, shown: false, ...more });
for (const used of [{ 1: "urgent", 2: "used" }, { 1: "used", 2: "urgent" }])
    assert.deepEqual(workspacesOn({ 2: part(2), 1: part(1) }, 1, used), [{ id: 9, subspaces: [1, 2], shown: false, use: "urgent" }]);
assert.deepEqual(workspacesOn({ 1: part(1), 2: part(2, { order: 0, shown: true }) }, 1, {}), [{ id: 9, subspaces: [2, 1], shown: true, use: "" }]);
assert.equal(shownOn({ 1: part(1) }, 1, 1), null, "a hidden subspace does not stand for its screen");

// The Overview: its cards, and `overview`, which is null when it closes. The move time comes before the new boxes.
const shut = { monitors: {}, workspaces: {}, subspaces: { 5: part(5), 6: part(6, { monitor: 2 }) }, windows: { 7: { subspace: 5 }, 8: { subspace: 5 } }, overview: null, thumbnails: {}, cards: {}, tabs: {} };
const card = (id, x, width) => ({ id, box: { x, y: 10, width, height: 60 } });
const cards = { 7: card(7, 10, 80), 8: card(8, 90, 40) }, overview = { style: "windows", search: "", selected: 7, card_move_ms: 200 };
const opened = changes(shut, { type: "patch", cards, overview });
assert.deepEqual(Object.entries(opened), [["overview", overview], ["cards", cards]]);
const left = { id: 1, box: { x: 0, y: 0, width: 100, height: 100 } }, right = { id: 2, box: { ...left.box, x: 100 } };
const open = { ...shut, ...opened };
assert.deepEqual([cardsOn(open, left), cardsOn(open, right)], [[7], [8]], "a card on an edge is on the screen of its middle");
const thumbnails = { 5: { id: 5 }, 6: { id: 6 } };
assert.deepEqual([thumbnailsOn(thumbnails, shut.subspaces, 1), thumbnailsOn(thumbnails, shut.subspaces, 2)], [[5], [6]]);
assert.deepEqual([cardsOn({ ...open, thumbnails }, left), cardsOn({ ...open, thumbnails }, right)], [[7, 8], []], "a card of a small workspace stays on its screen, also past the edge");
assert.deepEqual(changes({ ...open, thumbnails }, { type: "patch", overview: null, thumbnails: { 5: null, 6: null }, cards: { 7: null, 8: null } }), { overview: null, thumbnails: {}, cards: {} });

// A row over two monitors: its windows belong to subspace 1, and that on the other monitor counts for subspace 2 there.
const row = { 1: { id: 1, workspace: 9, monitor: 1, order: 0, shown: true }, 2: { id: 2, workspace: 9, monitor: 2, order: 1, shown: true }, 3: { id: 3, workspace: 8, monitor: 2, order: 0, shown: false } };
assert.deepEqual([win(), win({ monitor: 2 }), win({ monitor: 3 }), win({ subspace: null, monitor: null }), win({ subspace: 3, monitor: 1 })].map(w => homeOf(w, row)), [1, 2, 1, null, 3]);
const hidden = { 1: { ...row[1], shown: false }, 2: { ...row[1], id: 2 } };
assert.deepEqual([homeOf(win(), hidden), homeOf(win({ visible: false }), hidden), homeOf(win(), { 1: hidden[1] })], [2, 1, 1], "in view, but its own subspace is not shown");
assert.deepEqual(summary([win({ state: "floating" }), win({ monitor: 2 })], row, {}), { used: { 1: "used", 2: "used" }, covered: { 2: true } });
const pair = { 1: { box: { x: 0, y: 0, width: 100, height: 100 } }, 2: { box: { x: 100, y: 0, width: 100, height: 100 } } };
const wide = (width, more) => summary([win({ box: { x: 20, y: 0, width, height: 100 }, ...more })], row, pair).covered;
assert.deepEqual([wide(80), wide(120), wide(120, { state: "floating" })], [{ 1: true }, { 1: true, 2: true }, {}], "a column over the edge covers both desktops");
const three = [win({ id: 7, monitor: 2, visible: false }), win({ id: 8, monitor: 2 }), win({ id: 9, monitor: 2 })];
assert.deepEqual([frontOf(three, row, { 2: 7 }).id, frontOf(three, row, { 2: 9 }).id, frontOf(three.slice(0, 1), row, {}).id, frontOf([], row, {})], [8, 9, 7, null], "one in view goes first");
const called = [win({ id: 5, scratchpad_monitor: null }), win({ id: 6, scratchpad_monitor: 2 }), win({ id: 7, scratchpad_monitor: 2 }), win({ id: 8 })];
assert.deepEqual([calledOn(called, { id: 2 }, 7)?.id, calledOn(called, { id: 2 }, 5)?.id, calledOn(called, { id: 1 }, 5), calledOn(called, null, 5)], [7, 6, null, null], "the scratchpad window on a monitor");
const across = { subspaces: row, windows: [win(), win({ monitor: 2 })], thumbnails: { 1: {}, 2: {} }, cards: { 0: { box: left.box }, 1: { box: left.box } } };
assert.deepEqual([cardsOn(across, left), cardsOn(across, right)], [[0], [1]], "a card of the row is on the monitor of its window");
// Rows of tabs, by monitor: the second row lies over the edge of both, and one without a height is not drawn.
const field = (id, group, order, x, width) => ({ id, group, order, box: { x, y: 10, width, height: 18 }, shown: order === 0 });
const beside = { 1: { connector: "A", in_use: true, area: left.box }, 2: { connector: "B", in_use: true, area: right.box } };
const tabs = [field(3, 1, 1, 30, 19), field(4, 1, 0, 10, 19), field(5, 2, 0, 60, 30), field(6, 2, 1, 91, 30), field(7, 3, 0, 5, 0)];
assert.deepEqual(tabRows(tabs, beside), {
    "A 1": { connector: "A", box: { x: 10, y: 10, width: 39, height: 18 }, tabs: [4, 3] },
    "A 2": { connector: "A", box: { x: 60, y: 10, width: 40, height: 18 }, tabs: [5, 6] },
    "B 2": { connector: "B", box: { x: 100, y: 10, width: 21, height: 18 }, tabs: [6] }
});
assert.deepEqual(changes({ ...shut, tabs: { 3: tabs[0] } }, { type: "patch", tabs: { 3: null } }), { tabs: {} });
assert.deepEqual([colorOf("#ff000080 #00ff00"), colorOf("#00FF00"), colorOf("")], [[1, 0, 0, 128 / 255], [0, 1, 0, 1], null]);
console.log("messages: ok");
