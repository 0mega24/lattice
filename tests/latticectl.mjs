// Runs bin/latticectl from a copy with a fake qs, so it never meets the real shell. The
// fake lists shells of two store paths and of another display; each is a sleep process.
import { spawnSync } from "node:child_process";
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
    const ctl = (...args) => spawnSync(join(repo, "bin/latticectl"), args, { encoding: "utf8", timeout: 20000, env: { ...process.env, WAYLAND_DISPLAY: "wayland-0", LATTICE_QS: qs } });

    const old = shell("/nix/store/old-lattice/share/lattice/shell.qml", "wayland-0");
    const nested = shell("/nix/store/old-lattice/share/lattice/shell.qml", "wayland-1");
    const lock = shell("/nix/store/old-lattice/share/lattice/lock/shell.qml", "wayland-0");

    // A key bind after an update talks to the running shell and starts no second one.
    assert.equal(ctl("open", "controls").status, 0);
    assert.equal(readFileSync(log, "utf8"), `ipc --pid ${old} call lattice open controls\n`);

    // stop ends that shell, not the lock and not the shell of another display.
    assert.equal(ctl("stop").status, 0);
    // The kernel may need a moment to end it.
    for (let i = 0; i < 100 && alive(old); i++)
        spawnSync("sleep", ["0.02"]);
    assert.deepEqual([old, nested, lock].map(alive), [false, true, true]);
    console.log("latticectl: ok");
} finally {
    for (const pid of procs) spawnSync("kill", [String(pid)]);
    rmSync(dir, { recursive: true });
}
