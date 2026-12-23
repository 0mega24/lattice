// Checks the Lattice shape and icon rules in the QML source: no pill shapes,
// no corner above the panel radius, and only Lucide icons that exist.
import { readFileSync, readdirSync, lstatSync, readlinkSync } from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const read = f => readFileSync(new URL(f, root), "utf8");
const qml = ["components", "surfaces", "widgets", "lock"].flatMap(d => readdirSync(new URL(d, root)).filter(f => f.endsWith(".qml")).map(f => `${d}/${f}`));

const src = read("components/icons.js").replace(/^\.pragma.*$/m, "");
const icons = new Function(`${src}; return icons;`)();

// Round on purpose: the colon dots of the lock clock and the user picture.
const roundOk = new Set(["lock/LockSurface.qml:colon", "lock/LockSurface.qml:avatar", "surfaces/SessionMenu.qml:mark", "surfaces/SessionMenu.qml:dot"]);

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
const iconParts = { Icon: "name", LockIcon: "name", Button: "icon", Entry: "icon" };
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

// The lock draws the shell's icons, not a copy of an old set. Quickshell keeps
// imports inside the config root, so lock/icons.js is a link to the shell's file.
const lockIcons = new URL("lock/icons.js", root);
if (!lstatSync(lockIcons).isSymbolicLink() || readlinkSync(lockIcons) !== "../components/icons.js")
    errors.push("lock/icons.js: must be a link to ../components/icons.js");

assert.deepEqual(errors, [], `\n${errors.join("\n")}`);
console.log(`style: ${qml.length} files ok`);
