// Checks where components/band.js puts the pieces of the overview.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../components/band.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const { lay, hit } = new Function(`${src}; return { lay, hit };`)();

const gap = 8, past = 70, least = 64;
for (const [screen, wide] of [[1920, 1222], [2560, 1640], [1463, 940]]) {
    for (let n = 1; n <= 24; n++) {
        for (let at = 0; at < n; at++) {
            const used = Array.from({ length: n }, (_, i) => i % 3 !== 1);
            const p = lay(used, at, screen, wide, least, gap, past);
            const about = `${n} pieces, ${at} open, on ${screen}`;
            assert.equal(p.length, n, about);
            // Side by side, off the screen at both ends.
            for (let i = 1; i < n; i++)
                assert.ok(Math.abs(p[i].x - (p[i - 1].x + p[i - 1].w + gap)) < 0.01, about);
            assert.ok(p[0].x <= -past + 0.01 && p[n - 1].x + p[n - 1].w >= screen + past - 0.01, about);
            // The open one is seen whole, and no folded one is too thin to press.
            const left = Math.max(0, p[at].x), right = Math.min(screen, p[at].x + p[at].w);
            assert.ok(right - left >= 0.4 * screen - 0.01, about);
            assert.ok(p.every((q, i) => q.w >= least - 0.01 && (i === at || p[at].w >= q.w - past)), about);
        }
    }
}
// Five fit beside each other with the open one as wide as it wants; an empty one is as wide as the others there.
const five = lay([1, 1, 1, 0, 1], 0, 1920, 1222, least, gap, past);
assert.ok(Math.abs(five[0].w - past - 1222) < 1);
assert.ok(five[3].w > 2 * least);
assert.equal(hit(five, 100), 0);
assert.equal(hit(five, five[2].x + 5), 2);
console.log("band: ok");
