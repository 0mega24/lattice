// Key bindings in words (services/keynames.js), as the launcher and the key list show them.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../services/keynames.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const words = new Function(`${readFileSync(new URL("../config/words.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "")}; return say;`)();
const en = JSON.parse(readFileSync(new URL("../lang/en.json", import.meta.url), "utf8"));
const t = (key, args) => words([en], key, args);
const found = new Function(`${src}; return { plain, keys, rules };`)();
const plain = command => found.plain(command, t), keys = combo => found.keys(combo, t);

assert.equal(keys("super+shift+Return"), "super shift enter");
assert.equal(keys("@super+comma"), "super ,");
assert.equal(plain("latticectl open dashboard"), "dashboard");
// The binds of `latticectl setup` find the program first: the last name counts.
assert.equal(plain('/bin/sh -c "$(command -v latticectl || echo "$HOME/projects/lattice/bin/latticectl")" open wifi'), "Wi-Fi");
assert.equal(plain("shalec node -w 3"), "move window to workspace 3");
assert.equal(plain("shalec node -f west"), "focus left");
assert.equal(plain("shalec node -z left -20 0"), "grow at the left");
assert.equal(keys("XF86AudioMute"), "mute");
assert.equal(keys("XF86Unknown"), "XF86Unknown");
assert.equal(plain("/bin/sh -c latticectl labels node {} -w 4"), "move a window to workspace 4");
assert.equal(plain("shalec node --pick-place"), "move window: pick a window, then a side");
assert.equal(plain("shalec node --tab west"), "make it a tab of the window on the left");
assert.equal(plain("shalec node --tab-show prev"), "previous tab");
assert.equal(plain("shalec node --tab-order next"), "move tab right");
assert.equal(plain("shalec node --untab"), "take window out of its tabs");
// Not known: the command itself, never nothing.
assert.equal(plain("shalec something new"), "something new");
assert.equal(plain("firefox --private-window"), "firefox --private-window");
// Every sentence the rules can say has its words.
for (const [, key] of readFileSync(new URL("../services/keynames.js", import.meta.url), "utf8").matchAll(/\["([a-zA-Z]+)"[,\]]/g))
    assert.ok(en["keys." + key], `lang/en.json has no "keys.${key}"`);
console.log("keynames: ok");
