// Checks components/span.js: the wallforge monitor specs for the Shale layout.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../components/span.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const lib = new Function(`${src}; return { monitors, edges, colours, look };`)();
const out = (connector, x, y, width, height, scale, extra) => Object.assign({ connector, x, y, width, height, scale, transform: 0, enabled: true }, extra);

// One screen, or one screen on: no span.
assert.equal(lib.monitors([out("eDP-1", 0, 0, 1920, 1200, 1)]), null);
assert.equal(lib.monitors([out("eDP-1", 0, 0, 1920, 1200, 1), out("DP-3", 1920, 0, 2560, 1440, 1, { enabled: false })]), null);

// All screens share one picture, in logical pixels. The centre is halfway between the primary
// and the largest other screen, here at the seam of two equal screens, half way down.
const three = [out("DP-3", 0, 0, 3840, 2160, 1.5), out("DP-2", 2560, 0, 3840, 2160, 1.5), out("HDMI-A-1", 549, 1440, 2560, 1600, 1.75)];
assert.deepEqual(lib.monitors(three, "DP-3"), {
    names: ["DP-3", "DP-2", "HDMI-A-1"],
    specs: ["2560x1440+0+0", "2560x1440+2560+0", "1463x914+549+1440"],
    width: 5120,
    height: 2354,
    center: "50.00,30.58"
});
assert.equal(lib.monitors(three, "gone"), null);
assert.equal(lib.monitors(three.slice(0, 1), "DP-3"), null);

// The real wallpaper fades only where another screen touches: left, top, right, bottom.
assert.deepEqual(lib.edges(three, "DP-3"), [0, 0, 1, 1]);
assert.deepEqual(lib.edges(three, "DP-2"), [1, 0, 0, 0]);
assert.deepEqual(lib.edges(three, "HDMI-A-1"), [0, 1, 0, 0]);

// Negative positions and a portrait screen (transform 90 swaps the sides).
assert.deepEqual(lib.monitors([out("eDP-1", 0, 0, 1920, 1200, 1), out("HDMI-A-1", 1920, -960, 3840, 2160, 1, { transform: 1 })], "eDP-1").specs, ["1920x1200+0+960", "2160x3840+1920+0"]);

assert.deepEqual(lib.colours([{ hex: "#111111", share: 0.1 }, { hex: "#222222", share: 0.5 }, { hex: "#333333", share: 0.2 }], 2), ["222222", "333333"]);
// One look: cells and blur keep their pixel size whatever the span's size.
assert.deepEqual(lib.look(5120, 2354), ["-t", "lowpoly", "--density", "64", "--blur", "0.13"]);
assert.deepEqual(lib.look(1080, 1920), ["-t", "lowpoly", "--density", "24", "--blur", "0.28"]);
console.log("span: ok");
