// Checks config/toml.js: reading TOML, the line of a mistake, and changing a file without losing what a person wrote.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const src = f => readFileSync(new URL(f, root), "utf8").replace(/^\.pragma.*$/m, "");
const { read, parse, write, opening, renewed } = new Function(`${src("config/toml.js")}; return { read, parse, write, opening, renewed };`)();
const schema = JSON.parse(readFileSync(new URL("data/settings.json", root), "utf8"));
const data = t => read(t).data;

// Reading.
assert.deepEqual(data(`
a = 1 # one
b = -0.5
c = 1_000
hex = 0xff
e = 1e3
yes = true
s = "tab\\t \\"q\\" \\u00e9 # no comment"
raw = 'C:\\x'
long = """
one \\
   two
three"""
list = [
  "a", # first
  'b',
]
"dawn.jpg".x = 0.4
[t.u]
k = { x = 1, y.z = [1, 2] }
[[w]]
n = 1
[[w]]
n = 2
`), { a: 1, b: -0.5, c: 1000, hex: 255, e: 1000, yes: true, s: "tab\t \"q\" é # no comment", raw: "C:\\x", long: "one two\nthree", list: ["a", "b"], "dawn.jpg": { x: 0.4 }, t: { u: { k: { x: 1, y: { z: [1, 2] } } } }, w: [{ n: 1 }, { n: 2 }] });
assert.deepEqual(data(""), {});
assert.deepEqual(data("a = 1\r\nb = 2\r\n"), { a: 1, b: 2 });

// A mistake says where it is and what to do.
for (const [text, says] of [
    ["a = 1\nmode = dark\n", /^line 2: dark is not a value; a text needs quotes: "dark"$/],
    ["a = 1\na = 2", /^line 2: a is set twice/],
    ["a", /^line 1: = is missing after a/],
    ["a =\nb = 1", /^line 1: a value is missing/],
    ["a = \"x\nb = 1", /^line 1: a text without its closing quote/],
    ["a = [1, 2\nb = 3", /^line 2: a comma or \]/],
    ["a = 1 b = 2", /^line 1: "b = 2" does not belong here/],
    ["[a]\n[a]", /^line 2: \[a\] is there twice/],
    ["a = 1\n[a]", /^line 2: a has a value already/],
    ["a = { x = 1 }\n[a.b]", /^line 2: a has a value already/],
    ["[a", /^line 1: \] is missing/],
    ["a = 012", /^line 1: 012 is not a value/],
    ["a = \"\\q\"", /^line 1: \\q is not an escape/],
    ["__proto__ = 1", /^line 1: this name is not allowed/]
])
    assert.throws(() => data(text), e => says.test(e.message) || assert.fail(`${JSON.stringify(text)}: ${e.message}`));

// A setting may stand at the top or under a heading; [bar] is a heading and a setting.
assert.deepEqual(parse(schema, `
mode = "light"
[appearance]
chosenSlant = 3
[bar]
barSize = 30
left = ["mark"]
[general]
nope = 1
`), { mode: "light", chosenSlant: 3, barSize: 30, bar: { left: ["mark"] }, general: { nope: 1 } });

// Changing one value leaves the rest of the file as it was, to the letter.
const mine = `# my shell
wallpaper = "~/a.jpg"   # the good one

[appearance]
# not too much
chosenSlant   = 3 # tiny
mode = 'dark'

[bar]
left = ["mark"]
barSize = 30

[wallpaperFrames]
"dawn.jpg" = { x = 0.4, y = 0.5 }

# where things are
[[widgets]]
item = "clock"
x = 1
`;
const now = parse(schema, mine);
assert.equal(write(schema, mine, now), mine, "nothing changed");
assert.equal(write(schema, mine, { ...now, chosenSlant: 5 }), mine.replace("= 3 #", "= 5 #"));
assert.equal(write(schema, mine, { ...now, mode: "light" }), mine.replace("'dark'", "\"light\""));
assert.equal(write(schema, mine, { ...now, pickerGap: 60 }), mine.replace("mode = 'dark'\n", "mode = 'dark'\npickerGap = 60\n"));
assert.equal(write(schema, mine, { ...now, bar: { left: ["mark"], right: ["power"] } }), mine.replace("barSize = 30\n", "barSize = 30\nright = [\"power\"]\n"));
assert.equal(write(schema, mine, { ...now, lockBlur: now.lockBlur ?? 0.5 }), mine.trimEnd() + "\n\n[lock]\nlockBlur = 0.5\n");
const { chosenSlant, ...less } = now;
assert.equal(write(schema, mine, less), mine.replace("chosenSlant   = 3 # tiny\n", ""));
const { bar, ...barless } = now;
assert.equal(write(schema, mine, barless), mine.replace("left = [\"mark\"]\n", ""), "the heading keeps its other settings");
assert.equal(write(schema, mine, { ...now, wallpaperFrames: { "dawn.jpg": { x: 0.4, y: 0.6 }, "b c.png": { x: 1 } } }), mine.replace("{ x = 0.4, y = 0.5 }\n", "{ x = 0.4, y = 0.6 }\n\"b c.png\" = { x = 1 }\n"));
const moved = write(schema, mine, { ...now, widgets: [{ item: "clock", x: 2 }, { item: "media", x: 0 }] });
assert.ok(moved.startsWith(mine.slice(0, mine.indexOf("[[widgets]]"))) && moved.endsWith("[[widgets]]\nitem = \"clock\"\nx = 2\n\n[[widgets]]\nitem = \"media\"\nx = 0\n"), moved);

// A name of an older version, under a heading or at the top. The new name wins when both are there.
const was = 'bandGlass = 0.7 # panels\n\n[appearance]\n# mine: colourTint\ncolourTint = 0.5\nmode = "dark"\n';
assert.equal(renewed(schema, was), 'panelOpacity = 0.7 # panels\n\n[appearance]\n# mine: colourTint\ncolorTint = 0.5\nmode = "dark"\n');
assert.equal(renewed(schema, "colorTint = 1\n[appearance]\ncolourTint = 0.5\n"), "colorTint = 1\n[appearance]\n");
assert.equal(renewed(schema, mine), mine);

// A new file, and every default, goes there and back.
const all = Object.fromEntries(schema.map(s => [s.key, s.default]));
const fresh = write(schema, opening, all);
assert.ok(fresh.startsWith(opening));
assert.deepEqual(parse(schema, fresh), all);
assert.deepEqual(parse(schema, write(schema, "", all)), all);

// Any change to any file: the result says exactly what was asked, and the comments are still there.
let seed = 7;
const rnd = n => (seed = (seed * 48271) % 2147483647) % n;
const odd = ["", "a b", "é\"\\\n\t'", "~/x", "#no", "[x]", "a.b", "\u007f"];
const any = depth => [() => rnd(2) === 1, () => rnd(1000) / 8 - 20, () => odd[rnd(odd.length)], () => Array.from({ length: rnd(4) }, () => any(depth + 1)), () => Object.fromEntries(Array.from({ length: rnd(4) }, () => [odd[rnd(odd.length)] || "k", any(depth + 1)]))][rnd(depth > 2 ? 3 : 5)]();
const pick = s => s.type === "object" ? Object.fromEntries(["left", "x y", "k"].slice(rnd(4)).map(k => [k, any(1)])) : any(s.type === "list" ? 0 : 3);
let text = mine, kept = 0;
for (let i = 0; i < 1500; i++) {
    const want = parse(schema, text);
    for (let n = 1 + rnd(3); n--;) {
        const name = rnd(2) ? schema[rnd(schema.length)].key : ["bar", "widgets", "wallpaperFrames"][rnd(3)];
        const s = schema.find(s => s.key === name);
        const v = pick(s);
        if (rnd(3) && !(s.key === "bar" && !Object.keys(v).length))
            want[s.key] = v;
        else
            delete want[s.key];
    }
    text = write(schema, text, want);
    assert.deepEqual(parse(schema, text), want);
    kept += text.includes("# my shell") && text.includes("# not too much") && text.includes("# where things are");
}
assert.equal(kept, 1500, "a change lost a comment");
console.log("toml: ok");
