// Checks components/span.js: the side screens around the primary, from the Shale layout.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../components/span.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const { layout, beside, reach } = new Function(`${src}; return { layout, beside, reach };`)();
const out = (connector, x, y, width, height, scale, extra) => Object.assign({ connector, x, y, width, height, scale, transform: 0, enabled: true }, extra);

// One screen, one screen on, or no primary: no picture.
assert.equal(layout([out("eDP-1", 0, 0, 1920, 1200, 1)], "eDP-1"), null);
assert.equal(layout([out("eDP-1", 0, 0, 1920, 1200, 1), out("DP-3", 1920, 0, 2560, 1440, 1, { enabled: false })], "eDP-1"), null);

const three = [out("DP-3", 0, 0, 3840, 2160, 1.5), out("DP-2", 2560, 0, 3840, 2160, 1.5), out("HDMI-A-1", 549, 1440, 2560, 1600, 1.75)];
assert.equal(layout(three, "gone"), null);
assert.deepEqual(layout(three, "DP-3"), {
    width: 5120,
    height: 2354,
    primary: [0, 0, 2560, 1440],
    screens: [[2560, 0, 2560, 1440], [549, 1440, 1463, 914]],
    names: ["DP-2", "HDMI-A-1"]
});

// The right screen is beside the primary, the lower one is not; the front has to cross 2560 px.
assert.deepEqual([0, 1].map(i => beside(layout(three, "DP-3"), i)), [true, false]);
assert.equal(reach(layout(three, "DP-3")), 2560);
assert.equal(Math.round(reach(layout(three, "HDMI-A-1"))), Math.round(Math.hypot(3108, 1440)));

// Negative positions and a portrait screen (transform 90 swaps the sides).
const tall = layout([out("eDP-1", 0, 0, 1920, 1200, 1), out("HDMI-A-1", 1920, -960, 3840, 2160, 1, { transform: 1 })], "eDP-1");
assert.deepEqual([tall.primary, tall.screens], [[0, 960, 1920, 1200], [[1920, 0, 2160, 3840]]]);
console.log("span: ok");
