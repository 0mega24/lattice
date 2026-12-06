// Checks components/icons.js: every icon builds a path, and joined parts
// never start with a relative moveto (it would offset the part).
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../components/icons.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const lib = new Function(`${src}; return { icons, path, has };`)();

assert.equal(lib.path("x"), "M18 6 6 18 M6 6 l12 12");
assert.equal(lib.path("missing"), "");
// The pairs after a leading relative moveto stay relative linetos.
assert.equal(lib.path("bluetooth"), "M7 7 l10 10-5 5V2l5 5L7 17");
for (const name of Object.keys(lib.icons)) {
    const d = lib.path(name);
    assert.ok(d.length > 0, name);
    assert.ok(!/(^| )m/.test(d), `${name}: relative moveto after join`);
    assert.ok(!/ l[A-Za-z]/.test(d), `${name}: empty lineto`);
}
console.log(`icons: ${Object.keys(lib.icons).length} ok`);
