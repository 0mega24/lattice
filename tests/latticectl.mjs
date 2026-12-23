// Runs bin/latticectl from a copy with a fake qs, so it never meets the real shell. The
// fake lists shells of two store paths and of another display; each is a sleep process.
import { spawn, spawnSync } from "node:child_process";
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";

const dir = mkdtempSync(join(tmpdir(), "lattice-ctl-"));
const procs = [];
try {
    const repo = join(dir, "new/share/lattice");
    mkdirSync(join(repo, "bin"), { recursive: true });
    writeFileSync(join(repo, "shell.qml"), "");
    copyFileSync(fileURLToPath(new URL("../bin/latticectl", import.meta.url)), join(repo, "bin/latticectl"));
    const list = join(dir, "list"), log = join(dir, "log"), qs = join(dir, "qs");
    writeFileSync(qs, `#!/bin/sh
[ "$1" = list ] && exec cat "${list}"
echo "$*" >> "${log}"
# A start: the shell is in the list only after a while, and this returns later, as the real one does.
[ "$1" = -n ] || exit 0
sleep 60 >/dev/null 2>&1 &
sleep 0.3
printf 'Instance x:\\n  Process ID: %s\\n  Config path: %s/shell.qml\\n  Display connection: wayland/wayland-0\\n' $! "$4" >> "${list}"
sleep 0.2
`, { mode: 0o755 });

    const shell = (path, display) => {
        // Not a child of this process: it would stay a zombie, which still counts as alive.
        const pid = Number(spawnSync("sh", ["-c", "sleep 60 >/dev/null 2>&1 & echo $!"], { encoding: "utf8" }).stdout);
        procs.push(pid);
        writeFileSync(list, `Instance x:\n  Process ID: ${pid}\n  Config path: ${path}\n  Display connection: wayland/${display}\n`, { flag: "a" });
        return pid;
    };
    const alive = pid => {
        try {
            return process.kill(pid, 0);
        } catch {
            return false;
        }
    };
    const program = join(repo, "bin/latticectl");
    const options = { encoding: "utf8", timeout: 20000, env: { ...process.env, WAYLAND_DISPLAY: "wayland-0", XDG_RUNTIME_DIR: dir, LATTICE_QS: qs } };
    const ctl = (...args) => spawnSync(program, args, options);

    const old = shell("/nix/store/old-lattice/share/lattice/shell.qml", "wayland-0");
    const nested = shell("/nix/store/old-lattice/share/lattice/shell.qml", "wayland-1");
    const lock = shell("/nix/store/old-lattice/share/lattice/lock/shell.qml", "wayland-0");

    // A key bind after an update talks to the running shell and starts no second one.
    assert.equal(ctl("open", "controls").status, 0);
    assert.equal(readFileSync(log, "utf8"), `ipc --pid ${old} call lattice open controls\n`);

    // stop ends that shell, not the lock and not the shell of another display.
    assert.equal(ctl("stop").status, 0);
    assert.deepEqual([old, nested, lock].map(alive), [false, true, true]);

    // The first seconds of a session: commands that come together, with no shell yet, start one.
    const together = commands => Promise.all(commands.map(args => new Promise(resolve => spawn(program, args, { ...options, stdio: "ignore" }).on("close", resolve))));
    const started = () => {
        const pids = [...readFileSync(list, "utf8").matchAll(/Process ID: (\d+)/g)].map(m => Number(m[1]));
        procs.push(...pids);
        return pids;
    };
    writeFileSync(list, "");
    writeFileSync(log, "");
    assert.deepEqual(await together(Array(10).fill(["close"])), Array(10).fill(0));
    const [first] = started();
    assert.equal(started().length, 1, "more than one shell");
    const calls = readFileSync(log, "utf8").trim().split("\n");
    assert.deepEqual(calls, [`-n -d -p ${repo}`, ...Array(10).fill(`ipc --pid ${first} call lattice close`)]);

    // `start` in place of the running one: it waits for nobody, so the shell did not keep the lock. Then the
    // autostart line and key binds together: each shell but the last has ended.
    assert.equal(ctl("start").status, 0);
    assert.deepEqual(started().map(alive), [false, true]);
    ctl("stop");
    writeFileSync(list, "");
    assert.deepEqual(await together([["close"], ["start"], ["close"], ["start"], ["close"]]).then(all => [all[1], all[3]]), [0, 0]);
    assert.equal(started().filter(alive).length, 1, "more than one shell after start");
    console.log("latticectl: ok");
} finally {
    for (const pid of procs) spawnSync("kill", [String(pid)]);
    rmSync(dir, { recursive: true });
}
