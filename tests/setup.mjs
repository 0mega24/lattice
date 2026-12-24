// Runs latticectl doctor and setup as a process, with a fake PATH and config folder.
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, writeFileSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";

const ctl = fileURLToPath(new URL("../bin/latticectl", import.meta.url));
const dir = mkdtempSync(join(tmpdir(), "lattice-setup-"));
try {
    // PATH has qs (the one required tool) and nothing else.
    const bin = join(dir, "bin");
    mkdirSync(bin);
    writeFileSync(join(bin, "qs"), "#!/bin/sh\n", { mode: 0o755 });
    const config = join(dir, "config");
    const run = (...args) => spawnSync(ctl, args, { encoding: "utf8", env: { PATH: bin, HOME: dir, XDG_CONFIG_HOME: config } });

    // 1. Optional tools are missing with what they turn off; the required ones are there.
    let r = run("doctor");
    assert.equal(r.status, 0, r.stdout + r.stderr);
    assert.match(r.stdout, /ok +qs/);
    assert.match(r.stdout, /missing +grim +screenshots/);

    // A tool outside PATH (rembg in the wallmap venv) is found at its path.
    assert.match(r.stdout, /missing +rembg/);
    const venv = join(dir, ".local/share/wallmap/venv/bin");
    mkdirSync(venv, { recursive: true });
    writeFileSync(join(venv, "rembg"), "", { mode: 0o755 });
    assert.match(run("doctor").stdout, /ok +rembg/);

    // A missing required tool fails.
    rmSync(join(bin, "qs"));
    r = run("doctor");
    assert.equal(r.status, 1);
    assert.match(r.stdout, /missing +qs +runs the shell \(required\)/);
    writeFileSync(join(bin, "qs"), "#!/bin/sh\n", { mode: 0o755 });

    // 2. A config.toml that does not parse, and keys the schema does not know.
    mkdirSync(join(config, "lattice"), { recursive: true });
    writeFileSync(join(config, "lattice", "config.toml"), "mode = dark\n");
    assert.match(run("doctor").stdout, /config\.toml: not valid TOML/);
    writeFileSync(join(config, "lattice", "config.toml"), "dock = true\ndok = true\n[appearance]\nchosenSlant = 3\nslnt = 1\n[bar]\nleft = []\n");
    r = run("doctor");
    assert.match(r.stdout, /config\.toml: unknown setting "dok"/);
    assert.match(r.stdout, /config\.toml: unknown setting "slnt"/);
    assert.doesNotMatch(r.stdout, /"(dock|chosenSlant|left)"/);

    // 3. setup adds the autostart lines inside Shale's setup(), once.
    mkdirSync(join(config, "shale"));
    const autostart = join(config, "shale", "autostart.lua");
    writeFileSync(autostart, 'local M = {}\n\nfunction M.setup()\n    autostart("waybar")\nend\n\nreturn M\n');
    r = run("setup", "--yes");
    assert.equal(r.status, 0, r.stdout + r.stderr);
    const once = readFileSync(autostart, "utf8");
    assert.match(once, /autostart\('".*latticectl" start'\)\n(.*\n)*end\n/);
    assert.match(once, /wl-paste --watch cliphist store/);
    assert.ok(once.indexOf("waybar") < once.indexOf("latticectl"), "added after the existing lines");
    run("setup", "--yes");
    assert.equal(readFileSync(autostart, "utf8"), once, "a second setup changes nothing");

    // 4. Setup leaves a config.toml alone and makes one where there is none; every line of it is a right setting.
    const mine = join(config, "lattice", "config.toml");
    assert.match(readFileSync(mine, "utf8"), /^dock = true\ndok = true/);
    rmSync(mine);
    run("setup", "--yes");
    const example = readFileSync(mine, "utf8");
    writeFileSync(mine, example.replace(/^# (?=\w+ = )/gm, ""));
    assert.match(readFileSync(mine, "utf8"), /^weatherLocation = "Paris"/m);
    assert.doesNotMatch(run("doctor").stdout, /config\.toml/);
} finally {
    rmSync(dir, { recursive: true, force: true });
}
console.log("setup: ok");
