// Checks components/span.js: the wallforge monitor specs for the Shale layout.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../components/span.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const lib = new Function(`${src}; return { monitors, colours, look };`)();
const out = (connector, x, y, width, height, scale, extra) => Object.assign({ connector, x, y, width, height, scale, transform: 0, enabled: true }, extra);

// One screen, or one screen on: no span.
assert.equal(lib.monitors([out("eDP-1", 0, 0, 1920, 1200, 1)]), null);
assert.equal(lib.monitors([out("eDP-1", 0, 0, 1920, 1200, 1), out("DP-3", 1920, 0, 2560, 1440, 1, { enabled: false })]), null);

// The primary keeps the real wallpaper, so it is left out; the rest are laid out on their own.
const three = [out("DP-1", 0, 0, 1920, 1080, 1), out("DP-2", 1920, 0, 2560, 1440, 1, { primary: true }), out("DP-3", 4480, 0, 1920, 1080, 1)];
assert.deepEqual(lib.monitors(three, "DP-2"), { names: ["DP-1", "DP-3"], specs: ["1920x1080+0+0", "1920x1080+4480+0"], width: 6400, height: 1080 });
assert.deepEqual(lib.monitors(three.slice(0, 2), "DP-2").names, ["DP-1"]);
assert.equal(lib.monitors(three.slice(1, 2), "DP-2"), null);

// The saved BOE layout: 2560x1600 at 1.25 (2048 logical wide) left of the laptop.
// Laid out at scale 1.25, so the BOE keeps its pixels and the laptop is drawn at 2400x1500.
assert.deepEqual(lib.monitors([out("DP-3", -2048, 0, 2560, 1600, 1.25), out("eDP-1", 0, 0, 1920, 1200, 1)]), {
    names: ["DP-3", "eDP-1"],
    specs: ["2560x1600+0+0", "2400x1500+2560+0"],
    width: 4960,
    height: 1600
});

// Negative y and a portrait screen (transform 90 swaps the sides).
assert.deepEqual(lib.monitors([out("eDP-1", 0, 0, 1920, 1200, 1), out("HDMI-A-1", 1920, -960, 3840, 2160, 1, { transform: 1 })]).specs, ["1920x1200+0+960", "2160x3840+1920+0"]);

assert.deepEqual(lib.colours([{ hex: "#111111", share: 0.1 }, { hex: "#222222", share: 0.5 }, { hex: "#333333", share: 0.2 }], 2), ["222222", "333333"]);
// One look: cells and blur keep their pixel size whatever the span's size.
assert.deepEqual(lib.look(7680, 3760), ["-t", "lowpoly", "--density", "55", "--blur", "0.29", "--grain", "0.45"]);
assert.deepEqual(lib.look(2160, 3840), ["-t", "lowpoly", "--density", "27", "--blur", "0.51", "--grain", "0.45"]);
console.log("span: ok");
