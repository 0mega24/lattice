// Checks components/frame.js: the part of a wallpaper the screen shows for a
// saved frame (center and zoom), and the clamp that keeps it inside the image.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../components/frame.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const lib = new Function(`${src}; return { crop, clamp };`)();
const near = (a, b) => a.forEach((v, i) => assert.ok(Math.abs(v - b[i]) < 1e-9, `${a} != ${b}`));

// No frame: centered cover crop. A 21:9 image on a 16:10 screen loses its sides.
const wide = 1.6 / (2100 / 900); // view width of a 21:9 image on 16:10
near(lib.crop(2100, 900, 1600, 1000, null), [(1 - wide) / 2, 0, wide, 1]);
// Same aspect: the whole image.
near(lib.crop(1920, 1200, 1600, 1000, null), [0, 0, 1, 1]);
// Moved left: the view starts at the left edge, never past it.
near(lib.crop(2100, 900, 1600, 1000, { x: 0, y: 0.5, zoom: 1 }), [0, 0, wide, 1]);
// Zoom 2 halves the view, centered on (x, y).
near(lib.crop(1600, 1000, 1600, 1000, { x: 0.25, y: 0.25, zoom: 2 }), [0, 0, 0.5, 0.5]);
near(lib.crop(1600, 1000, 1600, 1000, { x: 0.5, y: 0.5, zoom: 2 }), [0.25, 0.25, 0.5, 0.5]);
// Zoom below 1 would show past the image: held at 1.
near(lib.crop(1600, 1000, 1600, 1000, { x: 0.5, y: 0.5, zoom: 0.5 }), [0, 0, 1, 1]);

// clamp keeps the center where the view still fits, so nudging past an edge does not build up.
assert.deepEqual(lib.clamp(1600, 1000, 1600, 1000, { x: 0.9, y: 0.1, zoom: 2 }), { x: 0.75, y: 0.25, zoom: 2 });
assert.deepEqual(lib.clamp(1600, 1000, 1600, 1000, { x: 0.9, y: 0.1, zoom: 9 }), { x: 0.875, y: 0.125, zoom: 4 });
assert.deepEqual(lib.clamp(2100, 900, 1600, 1000, { x: 0.5, y: 0.9, zoom: 1 }), { x: 0.5, y: 0.5, zoom: 1 });
console.log("frame: ok");
