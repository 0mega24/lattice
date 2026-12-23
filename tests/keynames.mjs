// Key bindings in words (services/keynames.js), as the launcher and the key list show them.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../services/keynames.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const { plain, keys } = new Function(`${src}; return { plain, keys };`)();

assert.equal(keys("super+shift+Return"), "super shift enter");
assert.equal(keys("@super+comma"), "super ,");
assert.equal(plain("latticectl open dashboard"), "dashboard");
// The binds of `latticectl setup` find the program first: the last name counts.
assert.equal(plain('/bin/sh -c "$(command -v latticectl || echo "$HOME/projects/lattice/bin/latticectl")" open wifi'), "Wi-Fi");
assert.equal(plain("shalec node -w 3"), "window to workspace 3");
assert.equal(plain("/bin/sh -c latticectl labels node {} -w 4"), "pick a window for workspace 4");
// Not known: the command itself, never nothing.
assert.equal(plain("shalec node --chord"), "move the window: a window, then a side");
assert.equal(plain("shalec something new"), "something new");
assert.equal(plain("firefox --private-window"), "firefox --private-window");
console.log("keynames: ok");
