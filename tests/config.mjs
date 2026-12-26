// Checks data/settings.json (the one source of every setting), config/layers.js (defaults, then
// defaults.toml, then config.toml, then fixed.toml), Config.qml against the schema, and docs/config.md.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";
import { render, withTools } from "../scripts/gen-config-docs.mjs";

const root = new URL("../", import.meta.url);
const read = f => readFileSync(new URL(f, root), "utf8");
const load = (f, names) => new Function(`${read(f).replace(/^\.pragma.*$/m, "")}; return { ${names} };`)();

const schema = JSON.parse(read("data/settings.json"));
const tools = JSON.parse(read("data/tools.json")).map(t => t.command);
const { icons } = load("components/icons.js", "icons");
const { layer, changes, valid, fixedKeys, standard } = load("config/layers.js", "layer, changes, valid, fixedKeys, standard");

// The schema.
const types = ["bool", "number", "choice", "text", "path", "object", "list"];
const byKey = Object.fromEntries(schema.map(s => [s.key, s]));
assert.equal(Object.keys(byKey).length, schema.length, "duplicate key");
const rows = {};
for (const s of schema) {
    assert.ok(types.includes(s.type), `${s.key}: type ${s.type}`);
    assert.ok(s.help, `${s.key}: help`);
    assert.ok(valid(s, s.default), `${s.key}: default ${JSON.stringify(s.default)} is not a valid ${s.type}`);
    if (s.when)
        for (const [key, value] of s.when.split("|").map(w => w.split("=")))
            assert.equal(byKey[key]?.type, value === undefined ? "bool" : "text", `${s.key}: when ${key} is not a setting that can be asked`);
    for (const old of s.old ?? [])
        assert.ok(!byKey[old], `${s.key}: its old name ${old} is a setting`);
    if (s.follows)
        assert.ok([s, byKey[s.follows]].every(o => o?.type === "number" && o.min === 0 && o.max === 1 && o.default > 0 && o.default < 1) && !byKey[s.follows].follows, `${s.key}: can not follow ${s.follows}`);
    if (s.needs)
        assert.ok(tools.includes(s.needs), `${s.key}: needs ${s.needs} is not in data/tools.json`);
    if (!s.section)
        continue;
    assert.ok(s.label && s.group, `${s.key}: a shown setting needs label and group`);
    assert.ok(icons[s.icon], `${s.key}: icon ${s.icon} is not in components/icons.js`);
    assert.ok(s.type !== "object" && (s.type !== "list" || s.choices), `${s.key}: ${s.type} has no row`);
    if (s.row) {
        rows[s.section] ??= new Set();
        assert.ok(!rows[s.section].has(s.row), `${s.key}: row key ${s.row} is taken in ${s.section}`);
        rows[s.section].add(s.row);
    }
}

// Layers: defaults, then defaults.toml, then config.toml; wrong types are skipped.
const spec = [
    { key: "on", type: "bool", default: false },
    { key: "n", type: "number", default: 5, min: 1, max: 9 },
    { key: "pick", type: "choice", default: "a", choices: [["a", "A"], ["b", "B"]] },
    { key: "dir", type: "path", default: "~/x" },
    { key: "bar", type: "object", default: { left: [] } }
];
const base = layer(spec, "/home/u", { n: 7 });
assert.deepEqual(base, { on: false, n: 7, pick: "a", dir: "/home/u/x", bar: { left: [] } });
const values = layer(spec, "/home/u", { n: 7 }, { on: true, n: 42, pick: "c", dir: "~/y", bar: [], junk: 1 });
assert.deepEqual(values, { on: true, n: 7, pick: "a", dir: "/home/u/y", bar: { left: [] } });
// config.toml keeps only what differs from the base.
assert.deepEqual(changes(spec, values, base), { on: true, dir: "/home/u/y" });
assert.deepEqual(changes(spec, base, base), {});

// A setting that follows another: its default at the other's default, 0 and 1 at the ends, its own value when it has one.
const led = [{ key: "all", type: "number", default: 0.56, min: 0, max: 1 }, { key: "bar", type: "number", default: 0.82, min: 0, max: 1, follows: "all" }];
assert.deepEqual(layer(led, ""), { all: 0.56, bar: 0.82 });
assert.deepEqual([0, 0.5, 1].map(all => layer(led, "", {}, { all }).bar), [0, 0.79, 1]);
assert.equal(layer(led, "", { bar: 0.3 }, { all: 0.5 }).bar, 0.3);
// What only follows is not written to config.toml.
for (const user of [{ all: 0.5 }, { all: 0.5, bar: 0.5 }]) {
    const now = layer(led, "", {}, user);
    assert.deepEqual(changes(led, now, standard(led, "", {}, now), [], user), user);
}

// fixed.toml wins over config.toml. Saving keeps what config.toml held for a fixed setting, so the
// user's own value is back when the setting is no longer fixed.
const fixed = { n: 3, pick: "typo" };
assert.equal(layer(spec, "/home/u", {}, { n: 7 }, fixed).n, 3);
assert.deepEqual(fixedKeys(spec, fixed), ["n"], "a wrong value fixes nothing");
assert.deepEqual(changes(spec, { ...base, on: true, n: 3 }, base, ["n"], { n: 7.5 }), { on: true, n: 7.5 });
assert.deepEqual(changes(spec, { ...base, n: 3 }, base, ["n"], {}), {});

// Saving loses nothing the user wrote: an unknown name stays, a wrong value stays until it is changed.
const own = { junk: 1, n: 42, on: true };
assert.deepEqual(changes(spec, layer(spec, "/home/u", {}, own), layer(spec, "/home/u"), [], own), own);
assert.deepEqual(changes(spec, { ...layer(spec, "/home/u", {}, own), n: 3 }, layer(spec, "/home/u"), [], own), { junk: 1, on: true, n: 3 });
assert.deepEqual(changes(spec, layer(spec, "/home/u"), layer(spec, "/home/u"), [], { n: 7 }), {}, "back at the default");

// A list with choices takes only those names, and at least `min` of them; a list without is free.
const tabs = { key: "tabs", type: "list", default: ["a"], min: 1, choices: [["a", "A"], ["b", "B"]] };
assert.ok(valid(tabs, ["b", "a"]));
assert.ok(!valid(tabs, ["a", "typo"]), "an unknown name");
assert.ok(!valid(tabs, []), "fewer than min");
assert.ok(valid({ type: "list" }, ["anything"]));
assert.ok(!valid(tabs, ["a", "plugin:x"]) && valid({ ...tabs, plugins: true }, ["a", "plugin:x"]), "a plugin only where the setting takes them");
// A name from an older version becomes what it is now, once each.
const older = { ...tabs, was: { old: ["a", "b"] } };
assert.deepEqual(layer([older], "/home/u", { tabs: ["b", "old"] }).tabs, ["b", "a"]);
assert.ok(!valid(older, ["old", "typo"]));

// Config.qml declares each setting with the QML type of the schema and no default of its own.
const qml = read("config/Config.qml");
const qmlType = s => s.type === "bool" ? "bool" : ["text", "path"].includes(s.type) ? "string" : ["object", "list"].includes(s.type) ? "var" : typeof s.default === "string" ? "string" : Number.isInteger(s.default) && Number.isInteger(s.step ?? 1) ? "int" : "real";
for (const s of schema) {
    const m = qml.match(new RegExp(`^\\s*property (\\w+) ${s.key}(:.*)?$`, "m"));
    assert.ok(m, `Config.qml: no property ${s.key}`);
    assert.equal(m[1], qmlType(s), `Config.qml: ${s.key} is ${m[1]}, the schema says ${qmlType(s)}`);
    assert.equal(m[2], undefined, `Config.qml: ${s.key} has a default; it belongs in data/settings.json`);
}

// Each group is on the settings page: SettingsPages makes them all from the schema, section by section, so a section it does not have
// has rows nobody can find. What it adds by hand to a group must name one that exists.
const page = read("surfaces/SettingsPages.qml");
const sections = [...page.match(/property var sections: (\[\[.*\]\])$/m)[1].matchAll(/\["([^"]+)", Tr\.t\("[^"]+"\), "([^"]+)"\]/g)];
for (const s of schema.filter(s => s.section))
    assert.ok(sections.some(m => m[1] === s.section), `SettingsPages.qml: no section ${s.section} (${s.key})`);
for (const [, name, icon] of sections)
    assert.ok(icons[icon], `SettingsPages.qml: icon ${icon} of ${name} is not in components/icons.js`);
for (const [, block] of page.matchAll(/readonly property var (?:before|extra): \(\{\n([\s\S]*?)\n        \}\)/g)) {
    let section = "";
    for (const line of block.split("\n")) {
        section = line.match(/^ {12}(\w+): \{$/)?.[1] ?? section;
        const group = line.match(/^ {16}"?([^":]+)"?: \[/)?.[1];
        if (group)
            assert.ok(schema.some(s => s.section === section && s.group === group), `SettingsPages.qml: no group "${group}" in ${section}`);
    }
}

// An object setting keeps the default of each key it does not set: `bar.left` alone leaves the right side.
const bar = [{ key: "bar", type: "object", default: { left: ["a"], right: ["b"] } }];
assert.deepEqual(layer(bar, "/home/u", { bar: { left: ["c"] } }).bar, { left: ["c"], right: ["b"] });

assert.equal(read("docs/config.md"), render(schema), "docs/config.md is stale: run make docs");
assert.equal(read("docs/install.md"), withTools(read("docs/install.md"), JSON.parse(read("data/tools.json"))), "the tools in docs/install.md are stale: run make docs");
console.log(`config: ${schema.length} settings ok`);

// Once on the screen (docs/design.md): in one section no two settings have the same name, and none has that of its heading.
const words = JSON.parse(read("lang/en.json"));
for (const [, section] of sections) {
    const rows = schema.filter(s => s.section === section);
    for (const s of rows) {
        assert.notEqual(s.label, words[`settings.group.${s.group}`], `data/settings.json: ${s.key} has the name of its group`);
        assert.ok(!rows.some(o => o !== s && o.label === s.label), `data/settings.json: two settings of ${section} are called "${s.label}"`);
    }
}
