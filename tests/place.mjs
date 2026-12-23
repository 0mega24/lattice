// Where the big clock goes behind a subject: components/place.js.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../components/place.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const { best, shares } = new Function(`${src}; return { best, shares };`)();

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
