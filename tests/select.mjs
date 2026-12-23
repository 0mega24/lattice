// Checks capture/components/select.js: which part of a selection the pointer grabs, and the
// selection after a drag, also over more than one screen.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../capture/components/select.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const lib = new Function(`${src}; return { grabAt, between, drag, around, clip, oneScreen, keep, home };`)();
const r = { x: 100, y: 100, width: 200, height: 100 };

for (const [x, y, want] of [
    [200, 150, "move"], [100, 100, "tl"], [305, 205, "br"], [200, 95, "t"], [300, 150, "r"],
    [100, 205, "bl"], [80, 150, ""], [200, 220, ""],
]) assert.equal(lib.grabAt(r, x, y, 10), want, `${x},${y}`);
// A selection smaller than the grab distance takes the nearest edge, so it can grow again.
assert.equal(lib.grabAt({ x: 100, y: 100, width: 8, height: 8 }, 108, 108, 10), "br");
assert.equal(lib.grabAt(null, 0, 0, 10), "");

const at = (x, y, width, height) => ({ x, y, width, height });
const screen = at(0, 0, 1000, 600);
for (const [grab, dx, dy, want] of [
    ["move", 10, -20, at(110, 80, 200, 100)],
    ["move", 900, -900, at(800, 0, 200, 100)], // stops at the edges, keeps its size
    ["br", 50, 25, at(100, 100, 250, 125)],
    ["l", -10, 99, at(90, 100, 210, 100)],
    ["r", -250, 0, at(50, 100, 50, 100)], // past the left edge: turned over
    ["b", 0, 9999, at(100, 100, 200, 500)],
]) assert.deepEqual(lib.drag(r, grab, dx, dy, screen), want, grab);
assert.deepEqual(lib.between(300, 200, 100, -5, screen), at(100, 0, 200, 200));

// Three screens, one below and one left of the main one's origin: a selection crosses the seams.
const screens = [screen, at(1000, 0, 1000, 600), at(-200, 600, 800, 500)];
const all = lib.around(screens);
assert.deepEqual(all, at(-200, 0, 2200, 1100));
assert.deepEqual(lib.between(900, 500, 1300, 700, all), at(900, 500, 400, 200));
assert.deepEqual(lib.drag(r, "move", 850, 0, all), at(950, 100, 200, 100));
assert.deepEqual(lib.drag(r, "bl", -900, 900, all), at(-200, 100, 500, 1000));
// The part on one screen, and the one screen a recording keeps.
assert.deepEqual(lib.clip(at(900, 500, 400, 200), screens[1]), at(1000, 500, 300, 100));
assert.equal(lib.clip(at(900, 100, 100, 100), screens[1]), null);
assert.deepEqual(lib.oneScreen(at(900, 500, 400, 200), screens), at(1000, 500, 300, 100));
assert.equal(lib.oneScreen(at(1500, 700, 50, 50), screens), null);
console.log("select: ok");

// Shift: a new rectangle is a square, a corner keeps the shape, both stop at the area; an edge moves as it is.
const from = { x: 100, y: 100 };
assert.deepEqual(lib.keep(null, "new", from, 60, -20, screen), { x: 60, y: -60 });
assert.deepEqual(lib.keep(null, "new", from, 50, -400, screen), { x: 100, y: -100 });
assert.deepEqual(lib.keep(r, "br", from, 100, 10, screen), { x: 100, y: 50 });
assert.deepEqual(lib.keep(r, "tl", from, -500, 0, screen), { x: -100, y: -50 });
assert.deepEqual(lib.keep(r, "r", from, 30, 9, screen), { x: 30, y: 9 });
assert.equal(lib.home(at(900, 500, 400, 50), screens), screens[1]);

// Where the words stand: beside the selection, on one side, else in a row; always on the screen, and never on the
// selection unless it leaves no room at all.
const place = new Function(`${readFileSync(new URL("../capture/components/place.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "")}; return { stand };`)();
const acts = { width: 110, height: 250 }, facts = { width: 120, height: 130 }, row = { width: 700, height: 52 };
const kinds = new Set();
for (const [w, h] of [[1920, 1200], [3840, 2160], [1366, 768]])
    for (let x = 0; x < w; x += w / 8)
        for (let y = 0; y < h; y += h / 6)
            for (const [sw, sh] of [[20, 20], [w / 3, h / 3], [w - x, h / 4], [w / 4, h - y], [w - x, h - y]]) {
                const sel = at(x, y, Math.min(sw, w - x), Math.min(sh, h - y)), p = place.stand(sel, w, h, acts, facts, row, 22, 24);
                const boxes = p.kind.startsWith("side") ? [{ ...p.acts, ...acts }, { ...p.facts, ...facts }] : [{ ...p.acts, ...row }];
                kinds.add(p.kind);
                for (const b of boxes) {
                    assert.ok(b.x >= 23 && b.y >= 23 && b.x + b.width <= w - 23 && b.y + b.height <= h - 23, `${p.kind} off the screen`);
                    if (p.kind !== "inside")
                        assert.equal(lib.clip(b, sel), null, `${p.kind} on the selection`);
                }
                if (boxes[1])
                    assert.equal(lib.clip(boxes[0], boxes[1]), null, `${p.kind}: words on words`);
            }
assert.deepEqual([...kinds].sort(), ["above", "below", "inside", "side", "sides"]);
