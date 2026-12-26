// Runs bin/latticectl from a copy with a fake qs, so it never meets the real shell. The
// fake lists shells of two store paths and of another display; each is a sleep process.
// Each story has a folder, a qs and a session of its own, so they run at the same time.
import { spawn, spawnSync } from "node:child_process";
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createServer } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";

const program = "new/share/lattice/bin/latticectl";
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
// Not kill(pid, 0): one that has ended and waits for its parent is not alive.
const alive = pid => {
    try {
        return !/\) [ZX] /.test(readFileSync(`/proc/${pid}/stat`, "utf8"));
    } catch {
        return false;
    }
};

async function story(tell) {
    const dir = mkdtempSync(join(tmpdir(), "lattice-ctl-"));
    const procs = [];
    let session = null;
    try {
        const repo = join(dir, "new/share/lattice");
        mkdirSync(join(repo, "bin"), { recursive: true });
        writeFileSync(join(repo, "shell.qml"), "");
        copyFileSync(fileURLToPath(new URL("../bin/latticectl", import.meta.url)), join(dir, program));
        const list = join(dir, "list"), log = join(dir, "log"), qs = join(dir, "qs");
        writeFileSync(qs, `#!/bin/sh
[ "$1" = list ] && { while IFS= read -r line; do
    case "$line" in *"Process ID: "*) kill -0 "\${line##*: }" 2>/dev/null && on=1 || on= ;; esac
    [ "$on" ] && echo "$line"
done < "${list}"; exit 0; }
echo "$*" >> "${log}"
# A start: the shell is in the list only after a while, and this returns later, as the real one does.
[ "$1" = -n ] || exit 0
echo "$XDG_SESSION_TYPE $DISPLAY" > "${dir}/env"
sleep 60 >/dev/null 2>&1 &
sleep 0.3
printf '  Process ID: %s\\n  Config path: %s/shell.qml\\n  Display connection: wayland/wayland-0\\n' $! "$4" >> "${list}"
sleep 0.2
`, { mode: 0o755 });
        writeFileSync(list, "");
        writeFileSync(log, "");
        mkdirSync(join(dir, "bin"));
        writeFileSync(join(dir, "bin/systemctl"), "#!/bin/sh\necho DISPLAY=:7\necho WAYLAND_DISPLAY=wayland-0\n", { mode: 0o755 });
        const shell = (path, display) => {
            // Not a child of this process: it would stay a zombie, which still counts as alive.
            const pid = Number(spawnSync("sh", ["-c", "sleep 60 >/dev/null 2>&1 & echo $!"], { encoding: "utf8" }).stdout);
            procs.push(pid);
            writeFileSync(list, `  Process ID: ${pid}\n  Config path: ${path}\n  Display connection: wayland/${display}\n`, { flag: "a" });
            return pid;
        };
        // No logind: the helper that locks before sleep would take the real one, and is one more client of the session.
        const options = { timeout: 20000, env: { ...process.env, PATH: `${join(dir, "bin")}:${process.env.PATH}`, XDG_SESSION_TYPE: "tty", DISPLAY: "", WAYLAND_DISPLAY: "wayland-0", XDG_RUNTIME_DIR: dir, XDG_STATE_HOME: join(dir, "state"), DBUS_SYSTEM_BUS_ADDRESS: "unix:path=/nonexistent", LATTICE_QS: qs } };
        const ctl = (...args) => new Promise(resolve => spawn(join(dir, program), args, { ...options, stdio: "ignore" }).on("close", resolve));
        const together = commands => Promise.all(commands.map(args => ctl(...args)));
        const started = () => {
            const pids = [...readFileSync(list, "utf8").matchAll(/Process ID: (\d+)/g)].map(m => Number(m[1]));
            procs.push(...pids);
            return pids;
        };
        // The session is a socket; it ends when that closes. A story without one has no watcher.
        const clients = new Set();
        const open = () => {
            session = createServer(client => (clients.add(client), client.on("error", () => {}).on("close", () => clients.delete(client))));
            return new Promise(resolve => session.listen(join(dir, "wayland-0"), resolve));
        };
        const running = () => started().filter(alive);
        const until = async (what, check, limit = 10000) => {
            for (const end = Date.now() + limit; Date.now() < end; await wait(20))
                if (check())
                    return;
            assert.fail(`${what}: ${running().length} shells, ${clients.size} watchers\n${readFileSync(log, "utf8")}`);
        };
        const quiet = () => wait(1000);
        const watched = async old => {
            let now;
            await until("one shell", () => (now = running()).length === 1 && now[0] !== old);
            await until("one watcher", () => clients.size === 1);
            return now[0];
        };
        await tell({ dir, repo, list, log, shell, ctl, together, started, clients, open, running, until, quiet, watched });
    } finally {
        session?.close();
        for (const pid of procs) spawnSync("kill", [String(pid)]);
        rmSync(dir, { recursive: true });
    }
}

const stories = [
    async ({ log, shell, ctl }) => {
        const old = shell("/nix/store/old-lattice/share/lattice/shell.qml", "wayland-0");
        const nested = shell("/nix/store/old-lattice/share/lattice/shell.qml", "wayland-1");
        const lock = shell("/nix/store/old-lattice/share/lattice/lock.qml", "wayland-0");

        // A key bind after an update talks to the running shell and starts no second one.
        assert.equal(await ctl("open", "controls"), 0);
        assert.equal(readFileSync(log, "utf8"), `ipc --pid ${old} call lattice open controls\n`);

        // stop ends that shell, not the lock and not the shell of another display.
        assert.equal(await ctl("stop"), 0);
        // The kernel may need a moment to end it.
        for (let i = 0; i < 100 && alive(old); i++)
            await wait(20);
        assert.deepEqual([old, nested, lock].map(alive), [false, true, true]);
    },
    async ({ dir, repo, list, log, ctl, together, started }) => {
        // The first seconds of a session: commands that come together, with no shell yet, start one.
        assert.deepEqual(await together(Array(10).fill(["close"])), Array(10).fill(0));
        const [first] = started();
        assert.equal(started().length, 1, "more than one shell");
        const calls = readFileSync(log, "utf8").trim().split("\n");
        assert.deepEqual(calls, [`-n -d -p ${repo}`, ...Array(10).fill(`ipc --pid ${first} call lattice close`)]);

        // Commands over ssh have the session type tty and no DISPLAY: the shell gets those of the desktop.
        assert.equal(readFileSync(join(dir, "env"), "utf8"), "wayland :7\n");

        // `start` in place of the running one: it waits for nobody, so the shell did not keep the lock. Then the
        // autostart line and key binds together: each shell but the last has ended.
        assert.equal(await ctl("start"), 0);
        assert.deepEqual(started().map(alive), [false, true]);
        await ctl("stop");
        writeFileSync(list, "");
        assert.deepEqual(await together([["close"], ["start"], ["close"], ["start"], ["close"]]).then(all => [all[1], all[3]]), [0, 0]);
        assert.equal(started().filter(alive).length, 1, "more than one shell after start");
        await ctl("stop");
    },
    async ({ open, dir, repo, shell, ctl, together, clients, running, until, watched }) => {
        await open();
        assert.equal(await ctl("start"), 0);
        let shellNow = await watched();
        // It dies alone, and with ten commands at the same moment.
        process.kill(shellNow, "SIGKILL");
        shellNow = await watched(shellNow);
        process.kill(shellNow, "SIGKILL");
        assert.deepEqual(await together(Array(10).fill(["close"])), Array(10).fill(0));
        shellNow = await watched(shellNow);
        // Somebody starts one by hand before the watcher does: that one is watched, and no death is counted.
        const byHand = shell(join(repo, "shell.qml"), "wayland-0");
        process.kill(shellNow, "SIGKILL");
        await until("the watcher has it", () => readFileSync(join(dir, "lattice-shell-wayland-0"), "utf8") === String(byHand));
        shellNow = await watched(shellNow);
        process.kill(shellNow, "SIGKILL");
        shellNow = await watched(shellNow);
        assert.equal(readFileSync(join(dir, "state/lattice/watch.log"), "utf8").trim().split("\n").length, 4);
        // `start` in its place is no death, and leaves one watcher. `stop` stays stopped, also in the middle of a start.
        assert.equal(await ctl("start"), 0);
        shellNow = await watched(shellNow);
        assert.equal(await ctl("stop"), 0);
        await until("no watcher after stop", () => clients.size === 0);
        assert.equal(running().length, 0);
    },
    async ({ open, ctl, clients, running, until, quiet, watched }) => {
        await open();
        // `stop` stays stopped, also in the middle of a start.
        assert.equal(await ctl("start"), 0);
        process.kill(await watched(), "SIGKILL");
        await wait(150);
        assert.equal(await ctl("stop"), 0);
        await until("no watcher after stop in a start", () => clients.size === 0);
        await quiet();
        assert.equal(running().length, 0, "a shell after stop");
    },
    async ({ open, dir, ctl, clients, running, until, quiet, watched }) => {
        await open();
        // The fifth death in a minute is the last one, with one line in the log.
        const said = join(dir, "state/lattice/watch.log");
        assert.equal(await ctl("start"), 0);
        let shellNow;
        for (let death = 1; death <= 5; death++) {
            shellNow = await watched(shellNow);
            process.kill(shellNow, "SIGKILL");
        }
        await until("the watcher ends after five deaths", () => clients.size === 0);
        await quiet();
        assert.equal(running().length, 0, "a shell after five deaths");
        assert.deepEqual(readFileSync(said, "utf8").trim().split("\n").map(line => /stays off/.test(line)), [false, false, false, false, true]);
    },
    async ({ open, ctl, clients, running, quiet, watched }) => {
        await open();
        // The session ends, and the shell with it: nothing starts in the next one.
        assert.equal(await ctl("start"), 0);
        const shellNow = await watched();
        for (const client of clients) client.destroy();
        process.kill(shellNow, "SIGKILL");
        await quiet();
        assert.deepEqual([running().length, clients.size], [0, 0]);
    }
];
for (const { reason } of (await Promise.allSettled(stories.map(story))).filter(r => r.status === "rejected"))
    console.error(reason), process.exitCode = 1;
if (!process.exitCode)
    console.log("latticectl: ok");
