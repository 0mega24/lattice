// The store (services/Shale.qml) in a real Quickshell, against a Shale that this test plays: refused, dropped in
// the middle of a line, back with another state.
import { spawn } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createServer } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createInterface } from "node:readline";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";

const repo = fileURLToPath(new URL("..", import.meta.url));
const dir = mkdtempSync(join(tmpdir(), "lattice-shale-"));
const path = join(dir, "stream");

// Lines that came and nobody took yet; `next` waits for one.
function inbox(what) {
    const lines = [], waiting = [];
    return {
        lines,
        put: line => waiting.length ? waiting.shift()(line) : lines.push(line),
        next: () => lines.length ? Promise.resolve(lines.shift()) : new Promise((resolve, reject) => {
            const timer = setTimeout(() => reject(new Error(`nothing from ${what}`)), 15000);
            waiting.push(line => (clearTimeout(timer), resolve(line)));
        })
    };
}

let connections = 0, client = null, greet = true;
const asked = inbox("the shell"), said = inbox("the store");
const server = createServer(socket => {
    connections++;
    client = socket;
    socket.on("error", () => {});
    if (!greet)
        return socket.destroy();
    createInterface({ input: socket }).on("line", line => asked.put(JSON.parse(line)));
    send({ type: "hello", protocol: 2, version: "test" });
});
const send = message => client.write(JSON.stringify(message) + "\n");

const monitor = { id: 1, connector: "DP-1", connected: true, primary: true };
const subspace = { id: 2, name: "1", workspace: 2, monitor: 1, order: 0, layout: "tiled", shown: true };
const win = { id: 7, title: "a", app_id: "foot", subspace: 2, monitor: 1, mode: "tiled", fullscreen: false, maximized: false, visible: true, flags: [] };
const session = { locked: false, idle: null, chord: null, config: { loads: 1, errors: [], error_count: 0 } };
const full = { type: "full", revision: 1, monitors: { 1: monitor }, workspaces: {}, subspaces: { 2: subspace }, windows: { 7: win }, focus: { window: 7, monitor: 1, subspace: 2 } };

mkdirSync(join(dir, "services"));
for (const file of ["Shale.qml", "Spaces.qml", "Stream.qml", "messages.js", "GlassRule.qml"])
    cpSync(join(repo, "services", file), join(dir, "services", file));
cpSync(join(repo, "tests/shale"), dir, { recursive: true });
// The only program that is installed. It names no StartupWMClass, as most do.
mkdirSync(join(dir, "applications"));
writeFileSync(join(dir, "applications/mixer.desktop"), "[Desktop Entry]\nType=Application\nName=Volume Control\nExec=true\n");
// No Shale yet: the first connection is refused.
const qs = spawn(join(repo, "scripts/qs"), ["-p", dir], { env: { ...process.env, SHALE_STREAM: path, XDG_RUNTIME_DIR: dir, XDG_CACHE_HOME: dir, XDG_DATA_HOME: dir, XDG_DATA_DIRS: dir, QT_QPA_PLATFORM: "offscreen" } });
const log = [];
const loaded = new Promise(resolve => {
    for (const out of [qs.stdout, qs.stderr])
        createInterface({ input: out }).on("line", line => {
            log.push(line);
            if (line.includes("Configuration Loaded"))
                resolve();
            const at = line.indexOf("SAY ");
            if (at >= 0)
                said.put(JSON.parse(line.slice(at + 4)));
        });
});
// Everything that the store says about one message, as {part: value}. A turn of `idle` after it marks the end.
let idle = null;
async function changes(message) {
    send(message.type === "full" ? { ...message, session: { ...session, idle } } : message);
    idle = idle ? null : "dim";
    send({ type: "patch", session: { ...session, idle } });
    const out = {};
    for (;;) {
        const [what, value] = await said.next();
        if (what === "away")
            return out;
        assert.ok(!(what in out), `${what} changed twice in one message`);
        out[what] = value;
    }
}

try {
    await loaded;
    await new Promise(resolve => server.listen(path, resolve));
    assert.deepEqual(await asked.next(), { type: "watch" });
    let got = await changes(full);
    assert.deepEqual(got, { monitors: full.monitors, subspaces: full.subspaces, windows: full.windows, used: { 2: "used" }, covered: { 2: true }, focused: "DP-1" });

    // A new title reaches the windows and nothing that the bar reads. A field and a type of a later Shale do no harm.
    assert.deepEqual(await changes({ type: "patch", revision: 2, colour: { 1: {} }, windows: { 7: { ...win, title: "b", later: 1 } } }), { windows: { 7: { ...win, title: "b", later: 1 } } });
    assert.deepEqual(await changes({ type: "news", windows: { 7: null } }), {});
    // The title of a private window is there and is not written.
    for (const [hidden, written] of [[true, ""], [false, "bank"]]) {
        const now = { ...win, title: "bank", private: hidden };
        assert.deepEqual(await changes({ type: "patch", windows: { 7: now } }), { windows: { 7: now }, written });
    }
    // The name of a program. Quickshell reads the desktop files by itself, so the first answers can be without them.
    const called = async (app_id, n) => (await changes({ type: "patch", windows: { 7: { ...win, app_id, title: `called ${n}` } } })).called;
    for (let n = 0; await called("mixer", n) !== "Volume Control"; n++) {
        assert.ok(n < 100, "the desktop file is not read");
        await new Promise(resolve => setTimeout(resolve, 50));
    }
    assert.deepEqual([await called("other", 0), await called("", 0)], ["other", ""]);
    // A patch that repeats what is there.
    assert.deepEqual(await changes({ type: "patch", revision: 3, subspaces: { 2: subspace } }), {});
    assert.deepEqual(await changes({ type: "patch", revision: 4, windows: { 7: null } }), { windows: {}, used: {}, covered: {} });

    // Xwayland hangs: a count that appears is no news, one that goes up is, also by two, and only once.
    const hangs = n => (session.xwayland_hangs = n, changes({ type: "patch", session: { ...session, idle } }));
    assert.deepEqual([await hangs(1), await hangs(2), await hangs(2), await hangs(4)], [{}, { ended: 2 }, {}, { ended: 4 }]);

    // Commands: an answer, and one that the end of the connection takes away.
    const run = title => changes({ type: "patch", windows: { 7: { ...win, title } } });
    await run("run node 7 -f");
    let command = await asked.next();
    assert.deepEqual([command.type, command.args], ["do", ["node", "7", "-f"]]);
    send({ type: "done", id: command.id, ok: true, output: "x", revision: 5 });
    assert.equal((await said.next())[1].output, "x");
    await run("run node 9 -f");
    await asked.next();

    // Shale dies in the middle of a line, then refuses for a while: no hot loop, and the old state stays.
    greet = false;
    connections = 0;
    client.write('{"type":"patch","windows":{"7":nu');
    client.destroy();
    assert.deepEqual(await said.next(), ["answer", { ok: false, error: "the connection ended" }]);
    await new Promise(resolve => setTimeout(resolve, 2000));
    assert.ok(connections >= 2 && connections <= 4, `${connections} connections in 2 s`);
    assert.deepEqual(said.lines, []);

    // The next Shale has other ids: nothing of the old state is left.
    greet = true;
    session.xwayland_hangs = 5;
    assert.deepEqual(await asked.next(), { type: "watch" });
    got = await changes({ ...full, monitors: { 3: { ...monitor, id: 3 } }, subspaces: { 4: { ...subspace, id: 4, monitor: 3 } }, windows: {}, focus: { window: null, monitor: 3, subspace: 4 } });
    assert.deepEqual(Object.keys(got.monitors), ["3"]);
    assert.deepEqual([got.windows, got.used, got.covered], [{}, {}, {}]);
    assert.ok(!("ended" in got), "the first state of a connection is no news");
    assert.deepEqual(await hangs(6), { ended: 6 });

    // The glass rule: a change while Shale lists its rules goes with the answer, and only our own rules leave.
    const blur = strength => changes({ type: "patch", windows: { 7: { ...win, title: `blur ${strength}` } } });
    const answered = async (output = "") => {
        const { id, args } = await asked.next();
        send({ type: "done", id, ok: true, output });
        return args.join(" ");
    };
    const names = JSON.parse(readFileSync(join(repo, "services/GlassRule.qml"), "utf8").match(/names: (\[.*?\])/)[1]);
    const added = async strength => {
        for (const name of names)
            assert.equal(await answered(), `rule -a quickshell-${name} blur_xray=auto blur_strength=${strength}`);
    };
    await blur(4);
    await blur(5);
    assert.equal(await answered("1: *quickshell* blur=true\n2: quickshell-dock corner=4\n5: quickshell-main blur_xray=auto\n6: quickshell-dock blur_xray=true blur_strength=3\n"), "rule -l");
    assert.deepEqual([await answered(), await answered()], ["rule -r 5", "rule -r 6"]);
    await added(5);
    // A Shale that started again has none, and counts from 0.
    client.destroy();
    session.xwayland_hangs = 0;
    assert.deepEqual(await asked.next(), { type: "watch" });
    assert.ok(!("ended" in await changes({ ...full, windows: {} })));
    assert.deepEqual(await hangs(1), { ended: 1 });
    assert.equal(await answered(), "rule -l");
    await added(5);
    assert.deepEqual(asked.lines, []);
    console.log("shale: ok");
} catch (error) {
    console.error(log.join("\n"));
    throw error;
} finally {
    qs.kill();
    client?.destroy();
    server.close();
    rmSync(dir, { recursive: true, force: true });
}
