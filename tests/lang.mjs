// The words of the shell: every key in the code is in lang/en.json and every key there is used, other languages have no
// key and no placeholder that English lacks, and no part has words of its own in the code.
import { readFileSync, readdirSync } from "node:fs";
import { execFileSync } from "node:child_process";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const read = f => readFileSync(new URL(f, root), "utf8");
const { say, codes } = new Function(`${read("config/words.js").replace(/^\.pragma.*$/m, "")}; return { say, codes };`)();

// The rules.
const table = { a: "plain", b: "{n} of {all}", c: { one: "{n} window", other: "{n} windows" } };
assert.equal(say([table], "a"), "plain");
assert.equal(say([table], "b", { n: 0, all: 3 }), "0 of 3");
assert.equal(say([table], "b", { n: 1 }), "1 of {all}");
assert.equal(say([table], "c", { n: 1 }), "1 window");
assert.equal(say([table], "c", { n: 0 }), "0 windows");
assert.equal(say([{}, { a: "first" }, table], "a"), "first");
assert.equal(say([table], "gone"), "gone");
assert.deepEqual(codes("auto", "de_AT"), ["de_AT", "de"]);
assert.deepEqual(codes("pt-BR", "de_AT"), ["pt_BR", "pt"]);
assert.deepEqual(codes("fr", "de_AT"), ["fr"]);

// The code and the English words.
const en = JSON.parse(read("lang/en.json"));
const schema = JSON.parse(read("data/settings.json"));
const files = execFileSync("find", [".", "(", "-name", "*.qml", "-o", "-name", "*.js", ")", "-not", "-path", "*/.*", "-type", "f"], { cwd: root, encoding: "utf8" }).split("\n").filter(f => f);
const used = new Set(), heads = new Set(["said.", "settings.group."]);
for (const f of files) {
    const text = read(f);
    for (const [, key, more] of text.matchAll(/\b[Tt]r\.(?:t|has)\("([^"]+)"( \+)?/g))
        more ? heads.add(key) : used.add(key);
    if (/\bTr\./.test(text) && f.endsWith(".qml") && !/^\.\/((config|lock)\/|(lock|greeter|preview)\.qml$)/.test(f))
        assert.ok(text.includes("import qs.config"), `${f}: uses Tr without qs.config`);
    // One of two keys, and a key with a part in it.
    for (const [, a, b] of text.matchAll(/\bTr\.t\([^"]*(?:"[^"]*"[^"]*)?\? "([^"]+\.[^"]+)" : "([^"]+\.[^"]+)"/g))
        used.add(a).add(b);
    for (const [, key] of text.matchAll(/\bTr\.t\(`([^$`]+)\$/g))
        heads.add(key);
    if (f.endsWith("keynames.js"))
        heads.add("keys.");
}
const headed = key => [...heads].some(h => key.startsWith(h));
for (const key of used)
    assert.ok(en[key] !== undefined, `lang/en.json has no "${key}"`);
for (const key of Object.keys(en))
    assert.ok(used.has(key) || headed(key), `lang/en.json: nothing uses "${key}"`);
for (const s of schema.filter(s => s.section))
    assert.ok(en["settings.group." + s.group], `lang/en.json has no name for the group "${s.group}"`);
const helpers = execFileSync("cat", readdirSync(new URL("helper/src", root)).filter(f => f.endsWith(".rs")).map(f => "helper/src/" + f), { cwd: root, encoding: "utf8" });
for (const key of Object.keys(en).filter(k => k.startsWith("said.")))
    assert.ok(helpers.includes(key.slice(5)), `lang/en.json: no helper says "${key.slice(5)}"`);

// The other languages.
const holes = v => [...new Set((typeof v === "string" ? v : Object.values(v).join(" ")).match(/\{\w+\}/g) ?? [])].sort().join();
const setting = key => {
    const [, name, part, value] = key.match(/^settings\.(\w+)\.(label|help|unit|placeholder|choice)(?:\.(.+))?$/) ?? [], s = schema.find(s => s.key === name);
    return !!s && (part !== "choice" || !!s.choices?.some(c => String(c[0]) === value));
};
for (const f of readdirSync(new URL("lang", root)).filter(f => f.endsWith(".json") && f !== "en.json"))
    for (const [key, v] of Object.entries(JSON.parse(read("lang/" + f)))) {
        assert.ok(en[key] !== undefined || setting(key), `lang/${f}: English has no "${key}"`);
        if (en[key] !== undefined)
            assert.equal(holes(v), holes(en[key]), `lang/${f}: ${key} has other placeholders`);
    }

// Words in the code instead of a key. Names stay as they are.
const names = ["esc", "Lattice", "Shale", "GIF", "MP4", "hello", "Quickshell lock screen preview", "Mirrored"];
for (const f of files.filter(f => f.endsWith(".qml") && !/^\.\/(plugins|capture\/components)\//.test(f)))
    read(f).split("\n").forEach((line, i) => {
        for (const [, text] of line.matchAll(/\b(?:text|title|words|about|placeholder|placeholderText|holder|note|head|said|hint): "([^"]*[A-Za-z]{2}[^"]*)"/g))
            assert.ok(names.includes(text), `${f}:${i + 1}: "${text}" belongs in lang/en.json`);
    });
console.log(`lang: ${Object.keys(en).length} keys ok`);
