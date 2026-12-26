// Checks the Lattice shape and icon rules in the QML source: no pill shapes,
// no corner above the panel radius, and only Lucide icons that exist.
import { readFileSync, readdirSync } from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const read = f => readFileSync(new URL(f, root), "utf8");
const qml = ["components", "surfaces", "widgets", "lock"].flatMap(d => readdirSync(new URL(d, root)).filter(f => f.endsWith(".qml")).map(f => `${d}/${f}`));

const src = read("components/icons.js").replace(/^\.pragma.*$/m, "");
const icons = new Function(`${src}; return icons;`)();

// Round on purpose: the user picture.
const roundOk = new Set(["lock/LockPrompt.qml:avatar"]);

const errors = [];
for (const file of qml) {
    const lines = read(file).split("\n");
    lines.forEach((line, i) => {
        const at = `${file}:${i + 1}`;
        // A note "// round: <why>" on the line marks a shape that must stay round.
        const why = (line.match(/\/\/ round: (\w+)/) || [])[1];
        if (why && roundOk.has(`${file}:${why}`))
            return;
        if (/radius: (height|width|Math\.min\(width, height\)) \/ 2\s*(\/\/.*)?$/.test(line))
            errors.push(`${at}: pill radius`);
        const r = line.match(/^\s*radius: (\d+)\s*$/);
        if (r && +r[1] > 14)
            errors.push(`${at}: radius ${r[1]} is above the panel radius`);
    });
}

// Icon names given as literals to the Lattice icon parts must be Lucide icons
// we have. The part is the last one opened before the property.
const iconParts = { Icon: "name", LockIcon: "name", Button: "icon", RibbonRow: "icon", RibbonChoice: "icon" };
for (const file of qml) {
    let part = "";
    read(file).split("\n").forEach((line, i) => {
        const open = line.match(/^\s*(\w+) \{/);
        if (open)
            part = open[1];
        // A binding may pick between names: check every literal on the line,
        // except values it compares against (=== "dark").
        const set = line.match(/^\s*(\w+): (.*)$/);
        if (set && iconParts[part] === set[1])
            for (const m of set[2].matchAll(/"([^"]*)"/g))
                if (m[1] && !/[=!]==\s*$/.test(set[2].slice(0, m.index)) && !icons[m[1]])
                    errors.push(`${file}:${i + 1}: ${part} icon "${m[1]}" is not in components/icons.js`);
    });
}

// Names that QtQuick declares FINAL in every Item: the shell does not load with one of them, and only then says so.
const final = /^\s*(?:readonly )?(?:required )?property [\w<>.]+ (left|right|top|bottom|horizontalCenter|verticalCenter|baseline)\b/;
for (const file of qml)
    read(file).split("\n").forEach((line, i) => {
        const m = line.match(final);
        if (m)
            errors.push(`${file}:${i + 1}: "${m[1]}" is a FINAL name of QtQuick`);
    });

// A Label is plain text: one with markup says so on the line before.
for (const file of qml)
    read(file).split("\n").forEach((line, i, all) => {
        if (/^\s*text: .*(Theme\.digits\(|<font)/.test(line) && !/textFormat: .*Text\.StyledText/.test(all[i - 1]))
            errors.push(`${file}:${i + 1}: markup needs textFormat: Text.StyledText on the line before`);
    });

assert.deepEqual(errors, [], `\n${errors.join("\n")}`);
console.log(`style: ${qml.length} files ok`);
