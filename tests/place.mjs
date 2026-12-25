// Where the big clock goes behind a subject: components/place.js.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../components/place.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const { best, shares, behind, seek } = new Function(`${src}; return { best, shares, behind, seek };`)();

const w = 96, h = 60;
const scene = inside => ({ w, h, on: Array.from({ length: w * h }, (_, i) => +inside((i % w + 0.5) / w, (Math.floor(i / w) + 0.5) / h)) });
const cases = [
    ["a person at the lower left", (x, y) => x > 0.2 && x < 0.32 && y > 0.45, true],
    ["a mountain range", (x, y) => y > 0.55 - 0.2 * Math.abs(Math.sin(x * 9)), true],
    ["no subject", () => false, false],
    ["a subject that fills the screen", () => true, false],
    ["a small thing at the bottom edge", (x, y) => y > 0.95 && x < 0.1, false]
];
for (const [name, inside, fits] of cases) {
    const grid = scene(inside), at = best(grid, 3.4, 1.6, 0.35, 0.26);
    assert.equal(at !== null, fits, name);
    if (!at)
        continue;
    const wide = at.size * 3.4 / 1.6, hidden = shares(grid)(at.x - wide / 2, at.y - at.size / 2, at.x + wide / 2, at.y + at.size / 2);
    assert.ok(hidden > 0.02 && hidden < 0.4, `${name}: ${hidden} of the time is hidden`);
    assert.ok(at.x - wide / 2 > 0 && at.x + wide / 2 < 1 && at.y - at.size / 2 > 0.05, `${name}: off the screen`);
}
console.log("place: ok");

// Behind a layer by place: a tower at the side of a box covers it, one through its middle does not, and `seek` goes to the nearest edge.
{
    const small = { w: 96, h: 60, on: Array.from({ length: 96 * 60 }, (_, i) => +(i % 96 >= 40 && i % 96 < 44)) };
    const covers = { near: shares({ ...small, on: small.on.map(() => 0) }), far: shares(small) };
    const box = x => ({ x: x / 96, y: 0.5, w: 20 / 96, h: 0.1 });
    assert.equal(behind(covers, box(42), 0.25, [0.2, 0.2]), "far");
    assert.equal(behind(covers, box(32), 0.25, [0.2, 0.2]), "");
    assert.equal(behind(covers, box(70), 0.25, [0.2, 0.2]), "");
    assert.equal(behind(covers, box(42), 0, [0.2, 0.2]), "");
    // A row of numbers: only its first side may be hidden.
    const sides = [[0.2, 0], [0, 0.2]].map(side => behind(covers, box(42), 0.25, side));
    assert.deepEqual([...sides].sort(), ["", "far"]);
    const room = { x: 10, y: 30, w: 940, h: 560 }, wide = { x: 700, y: 300, w: 200, h: 60 };
    const found = seek(covers, wide, 0.25, [0.2, 0.2], [], room, 10, 960, 600);
    assert.equal(found.layer, "far");
    assert.ok(found.x >= 380 && found.x < 440 && Math.abs(found.y - 300) < 20, JSON.stringify(found));
    // Something is there already: beside it.
    const other = seek(covers, wide, 0.25, [0.2, 0.2], [{ ...wide, x: found.x, y: found.y }], room, 10, 960, 600);
    assert.ok(other.y >= found.y + 70 || other.y <= found.y - 70 || other.x + 210 <= found.x, JSON.stringify(other));
    assert.equal(seek({ near: covers.near }, wide, 0.25, [0.2, 0.2], [], room, 10, 960, 600), null);
}
console.log("depth: ok");
