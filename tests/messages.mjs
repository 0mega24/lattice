// services/messages.js against exchange.jsonl, recorded from Shale: a title, moves, a floating window, the
// monocle layout, a window that closed. Its last line is the state that Shale gave a new client at the end.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../services/messages.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const { changes, summary } = new Function(`${src}; return { changes, summary };`)();

const lines = readFileSync(new URL("exchange.jsonl", import.meta.url), "utf8").trim().split("\n").map(JSON.parse);
const { type, revision, ...end } = lines.pop();
let state = {};
for (const message of lines)
    state = { ...state, ...changes(state, message) };
assert.deepEqual(state, end);
assert.deepEqual(changes(state, { type: "full", ...end }), {}, "the same state again changes nothing");

const win = more => ({ section: 1, screen: 1, visible: true, mode: "tiled", fullscreen: false, maximized: false, flags: [], ...more });
const cases = [
    ["a floating window leaves the desktop in view", [win({ mode: "floating" })], { used: { 1: "used" }, covered: {} }],
    ["also a fullscreen one covers it", [win({ mode: "floating", fullscreen: true })], { used: { 1: "used" }, covered: { 1: true } }],
    ["a hidden section", [win({ visible: false })], { used: { 1: "used" }, covered: {} }],
    ["urgent wins, whatever the order", [win(), win({ flags: ["urgent"] }), win()], { used: { 1: "urgent" }, covered: { 1: true } }],
    ["the scratchpad", [win({ section: null, screen: null, mode: "scratch" })], { used: {}, covered: {} }]
];
for (const [name, windows, want] of cases)
    assert.deepEqual(summary(windows), want, name);
console.log("messages: ok");
