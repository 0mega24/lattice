// The theme files of other programs: only those of the themes that the settings name are written. No PATH, so gsettings is not
// found and the desktop of who runs this keeps its look.
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";

const home = mkdtempSync(join(tmpdir(), "lattice-colours-"));
const at = name => join(home, ".config", name);
const names = ["background", "surface", "raised", "container", "foreground", "muted", "accent", "onAccent", "border", "red", "green", "yellow"];
const palette = JSON.stringify(Object.fromEntries(names.map((n, i) => [n, `#0000${10 + i}`])));
const run = (...themes) => spawnSync(fileURLToPath(new URL("../bin/latticectl", import.meta.url)), ["run", "colours", "dark", palette, ...themes], { env: { HOME: home, PATH: home }, encoding: "utf8" }).stderr;
try {
    for (const dir of ["vesktop/themes/mine", "vesktop/themes/other", "spicetify/Themes/Mine", "spicetify/Themes/Other"])
        mkdirSync(at(dir), { recursive: true });
    for (const theme of ["", "mine", "other"])
        writeFileSync(at(`vesktop/themes/${theme}/theme.css`), "");
    const written = ["vesktop/themes/midnight.css", "vesktop/themes/colors.css", "vesktop/themes/mine/colors.css", "vesktop/themes/other/colors.css", "spicetify/Themes/color.ini", "spicetify/Themes/Mine/color.ini", "spicetify/Themes/Other/color.ini"];
    const there = () => written.filter(f => existsSync(at(f)));

    assert.doesNotMatch(run("", ""), /vesktop|spotify|usage/);
    assert.deepEqual(there(), []);
    assert.doesNotMatch(run("mine", "Mine"), /vesktop|spotify|usage/);
    assert.deepEqual(there(), ["vesktop/themes/midnight.css", "vesktop/themes/mine/colors.css", "spicetify/Themes/Mine/color.ini"]);
    assert.match(readFileSync(at("vesktop/themes/midnight.css"), "utf8"), /mine\/theme\.css[^]*mine\/colors\.css/);
    console.log("colours: ok");
} finally {
    rmSync(home, { recursive: true });
}
