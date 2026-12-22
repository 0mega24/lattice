// Checks capture/components/select.js: which part of a selection the pointer grabs, and the
// selection after a drag.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../capture/components/select.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const lib = new Function(`${src}; return { grabAt, between, drag };`)();
const r = { x: 100, y: 100, width: 200, height: 100 };

for (const [x, y, want] of [
    [200, 150, "move"], [100, 100, "tl"], [305, 205, "br"], [200, 95, "t"], [300, 150, "r"],
    [100, 205, "bl"], [80, 150, ""], [200, 220, ""],
]) assert.equal(lib.grabAt(r, x, y, 10), want, `${x},${y}`);
// A selection smaller than the grab distance takes the nearest edge, so it can grow again.
assert.equal(lib.grabAt({ x: 100, y: 100, width: 8, height: 8 }, 108, 108, 10), "br");
assert.equal(lib.grabAt(null, 0, 0, 10), "");

const at = (x, y, width, height) => ({ x, y, width, height });
for (const [grab, dx, dy, want] of [
    ["move", 10, -20, at(110, 80, 200, 100)],
    ["move", 900, -900, at(800, 0, 200, 100)], // stops at the edges, keeps its size
    ["br", 50, 25, at(100, 100, 250, 125)],
    ["l", -10, 99, at(90, 100, 210, 100)],
    ["r", -250, 0, at(50, 100, 50, 100)], // past the left edge: turned over
    ["b", 0, 9999, at(100, 100, 200, 500)],
]) assert.deepEqual(lib.drag(r, grab, dx, dy, 1000, 600), want, grab);
assert.deepEqual(lib.between(300, 200, 100, -5, 1000, 600), at(100, 0, 200, 200));
console.log("select: ok");
