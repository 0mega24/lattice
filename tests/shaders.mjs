// Each shader that a QML file names is there. And:
// A running shell keeps each shader it has loaded, by file name, also over a reload. So a changed shader needs a
// name that main never had: an old one draws with the old shader, or draws nothing.
import { execFileSync } from "node:child_process";
import { existsSync, globSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";

const root = fileURLToPath(new URL("../", import.meta.url));
const lost = globSync("{*.qml,*/**/*.qml}", { cwd: root }).flatMap(file =>
    [...readFileSync(join(root, file), "utf8").matchAll(/resolvedUrl\("([^"$]+\.qsb)"\)/g)].filter(([, to]) => !existsSync(join(root, dirname(file), to))).map(([, to]) => `${file}: ${to}`));
assert.deepEqual(lost, [], "these shaders are not there");

const git = (...args) => execFileSync("git", args, { cwd: root, encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim();
let changed = [];
try {
    changed = git("diff", "--no-renames", "--diff-filter=AM", "--name-only", "origin/main", "--", "components/shaders/*.frag").split("\n").filter(Boolean);
} catch {
    // A build from an archive has no history to compare with.
}
const used = changed.filter(file => git("log", "-1", "--format=%h", "origin/main", "--", file));
assert.deepEqual(used, [], "these shaders changed under a name that main has had; give them a new one");
console.log("shaders: ok");
