// Where the window labels go: services/labels.js.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../services/labels.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const { place, bare } = new Function(`${src}; return { place, bare };`)();

assert.equal(bare("✳ notes - Alacritty", "Alacritty"), "notes");
assert.equal(bare("Inbox — Mozilla Firefox", "Firefox"), "Inbox");
assert.equal(bare("Alacritty", "Alacritty"), "");
assert.equal(bare("a - b", "Files"), "a - b");
assert.equal(bare("- draft", ""), "- draft");

const W = 200, H = 40, GAP = 8;
const screen = (connector, x, stack, in_use = true) => ({ connector, in_use, stack, box: { x, y: 0, width: 1280, height: 720 }, area: { x, y: 0, width: 1280, height: 720 } });
const windows = boxes => Object.fromEntries(boxes.map(([x, y, width, height], i) => [i + 1, { box: { x, y, width, height } }]));
const apart = labels => labels.every((a, i) => labels.slice(i + 1).every(b => Math.abs(a.x - b.x) >= W + GAP || Math.abs(a.y - b.y) >= H + GAP));

// The screen on the left comes first, whatever its id is; a screen that is gone has no labels.
const tiled = place({ 1: screen("right", 1280, [2, 1]), 2: screen("left", 0, [3]), 3: screen("gone", 2560, [4], false) },
    windows([[1280, 0, 640, 720], [1920, 0, 640, 720], [0, 0, 1280, 720], [2560, 0, 100, 100]]), W, H, GAP);
assert.deepEqual(tiled, [{ id: 3, screen: "left", x: 540, y: 340 }, { id: 1, screen: "right", x: 1500, y: 340 }, { id: 2, screen: "right", x: 2140, y: 340 }]);

// Thirty windows in monocle: all labels apart and on the screen, the front one in the middle.
const ids = Array.from({ length: 30 }, (_, i) => i + 1);
const monocle = place({ 1: screen("one", 0, ids) }, windows(ids.map(() => [0, 0, 1280, 720])), W, H, GAP);
assert.equal(new Set(monocle.map(l => l.id)).size, 30);
assert.ok(apart(monocle));
assert.ok(monocle.every(l => l.x >= 0 && l.y >= 0 && l.x + W <= 1280 && l.y + H <= 720));
assert.deepEqual(monocle.find(l => l.id === 1), { id: 1, screen: "one", x: 540, y: 340 });

// A scratchpad window has no label, and takes no place from the window under it.
const under = windows([[0, 0, 1280, 720], [320, 180, 640, 360]]);
under[2].state = "scratchpad";
assert.deepEqual(place({ 1: screen("one", 0, [2, 1]) }, under, W, H, GAP), [{ id: 1, screen: "one", x: 540, y: 340 }]);

// Behind a fullscreen window nothing has a label; what floats above it has one.
const behind = windows([[0, 0, 640, 720], [0, 0, 1280, 720], [900, 500, 300, 200]]);
behind[2].fullscreen = true;
assert.deepEqual(place({ 1: screen("one", 0, [3, 2, 1]) }, behind, W, H, GAP).map(l => l.id), [2, 3]);

// A window that hangs off the screen keeps its label on it.
const [off] = place({ 1: screen("one", 0, [1]) }, windows([[1200, 700, 400, 300]]), W, H, GAP);
assert.deepEqual([off.x, off.y], [1080, 680]);
console.log("labels: ok");
