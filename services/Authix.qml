pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme

// TOTP/HOTP manager backed by the authix CLI (~/projects/authix).
// The CLI JSON output is the contract (authix decisions 0005 and 0009).
// Passphrases and OTP URIs go through stdin only, never argv.
// `authix watch` holds decrypted secrets, so it runs only while `watching`.
Singleton {
    id: root

    // false when the authix binary cannot be found (exit 127).
    property bool available: true
    property bool initialized: false
    property bool locked: true
    // Unix seconds when the unlock cache expires, or 0 for no expiry.
    property real expiresAt: 0
    property int accountCount: 0
    // Account metadata from `list --json` (no secrets, no codes).
    property var accounts: []
    // name -> code object from `watch --json` (TOTP only).
    property var codes: ({})
    // name -> code object returned by `copy --json` (HOTP and recent copies).
    property var revealed: ({})
    property real now: Date.now() / 1000
    property int busy: 0
    property string error: ""
    property string message: ""
    // Set by the page while it is visible.
    property bool watching: false

    readonly property int expiresIn: expiresAt > 0 ? Math.max(0, Math.round(expiresAt - now)) : -1

    signal copied(string name)

    // Run authix with args. stdinText (optional) is written and stdin is closed.
    // done(exitCode, stdout, stderr) runs after exit.
    function run(args, stdinText, done, captureOutput) {
        const p = runner.createObject(root, {
            args: args,
            input: stdinText ?? null,
            done: done ?? null,
            capture: captureOutput ?? null
        });
        busy++;
        p.running = true;
    }
    function lastLine(text) {
        const lines = (text || "").trim().split("\n").filter(l => l.length > 0);
        return lines.length ? lines[lines.length - 1].replace(/^error:\s*/, "") : "";
    }
    function fail(code, err, fallback) {
        if (code === 127) {
            available = false;
            error = Tr.t("codes.missing");
            return;
        }
        // Locked and missing vault are states the page shows, not errors.
        if (code === 3) {
            locked = true;
            clearSecrets();
            return;
        }
        if (code === 6) {
            initialized = false;
            return;
        }
        error = lastLine(err) || fallback;
    }
    function clearSecrets() {
        codes = {};
        revealed = {};
    }

    // light: status only, no account list (bar indicator poll).
    function refresh(light) {
        run(["status", "--json"], null, (code, out, err) => {
            if (code !== 0)
                return fail(code, err, Tr.t("codes.noStatus"));
            available = true;
            try {
                const s = JSON.parse(out);
                initialized = s.initialized;
                locked = s.locked;
                accountCount = s.accounts ?? 0;
                expiresAt = s.expires_in === null || s.expires_in === undefined ? 0 : Date.now() / 1000 + s.expires_in;
            } catch (e) {
                error = Tr.t("codes.noStatus");
                return;
            }
            if (locked) {
                accounts = [];
                clearSecrets();
            } else if (!light || accounts.length === 0) {
                refreshAccounts();
            }
        });
    }
    function refreshAccounts() {
        run(["list", "--json"], null, (code, out, err) => {
            if (code !== 0)
                return fail(code, err, Tr.t("codes.noList"));
            try {
                accounts = JSON.parse(out);
                accountCount = accounts.length;
            } catch (e) {
                error = Tr.t("codes.noList");
            }
        });
    }
    function after(okMessage) {
        return (code, out, err) => {
            if (code !== 0) {
                fail(code, err, Tr.t("codes.failed"));
            } else {
                error = "";
                // add/import report "added NAME" on stderr.
                message = okMessage || lastLine(err);
            }
            refresh();
        };
    }

    function init(passphrase) {
        error = "";
        run(["init", "--passphrase-stdin"], passphrase + "\n", after(Tr.t("codes.created")));
    }
    // timeout: "" uses the authix config default (unlock_timeout).
    function unlock(passphrase, timeout) {
        error = "";
        const args = ["unlock", "--passphrase-stdin"];
        if (timeout)
            args.push("--timeout", timeout);
        run(args, passphrase + "\n", after(""));
    }
    function lock() {
        clearSecrets();
        run(["lock"], null, after(""));
    }
    function copy(name) {
        run(["copy", name, "--json"], null, (code, out, err) => {
            if (code !== 0)
                return fail(code, err, Tr.t("codes.noCopy"));
            error = "";
            try {
                const c = JSON.parse(out);
                const r = Object.assign({}, revealed);
                r[c.name] = c;
                revealed = r;
                // HOTP copies move the counter forward.
                if (c.type === "hotp")
                    refreshAccounts();
                root.copied(c.name);
            } catch (e) {
                root.copied(name);
            }
        });
    }
    // Opens and closes its piece. Without the program there is none to open: that is said, and looked for again.
    function toggle() {
        if (available) {
            ShellState.open("authix");
            return;
        }
        ShellState.tell("shield", Tr.t("codes.missing"));
        refresh(true);
    }
    // IPC copy: no page is open, so the island tells it.
    function copyFromIpc(name) {
        run(["copy", name, "--json"], null, (code, out, err) => {
            if (code !== 0) {
                fail(code, err, Tr.t("codes.noCopy"));
                if (code === 5 || code === 4)
                    ShellState.authixQuery = name;
                if (!ShellState.shows("authix"))
                    toggle();
                return;
            }
            error = "";
            let label = name;
            try {
                const c = JSON.parse(out);
                label = c.issuer || c.name;
                if (c.type === "hotp")
                    refreshAccounts();
            } catch (e) {}
            ShellState.tell("check", label, Tr.t("codes.copied"));
        });
    }
    // source: "clipboard" (QR image or URI text). Screen capture uses scan().
    function add(source) {
        error = "";
        message = "";
        run(["add", "--" + source], null, after());
    }
    // Hide the shell, capture the screen with grim and decode any QR code
    // on it, then show the page again with the result.
    function scan() {
        error = "";
        message = "";
        scanOutput = ShellState.screenOr(null)?.name ?? "";
        ShellState.close();
        scanDelay.restart();
    }
    property string scanOutput: ""
    Timer {
        id: scanDelay
        // Longer than the drawer close animation (Motion.moderate2).
        interval: Motion.moderate2 + 250
        onTriggered: root.run(["add", "--image", "-"], null, (code, out, err) => {
            root.after()(code, out, err);
            if (code !== 0)
                root.error = /QR|decode|barcode|not found/i.test(err) ? Tr.t("codes.noQr") : root.lastLine(err) || Tr.t("codes.noScan");
            if (ShellState.panel !== "authix")
                ShellState.open("authix");
        }, root.scanOutput)
    }
    // One or more otpauth:// or otpauth-migration:// lines.
    function addUri(text) {
        error = "";
        message = "";
        run(["add", "--uri", "-"], text.trim() + "\n", after());
    }
    // Manual entry, sent as an otpauth URI on stdin.
    function addManual(issuer, account, secret, digits, period, algorithm) {
        const label = issuer ? encodeURIComponent(issuer) + ":" + encodeURIComponent(account) : encodeURIComponent(account);
        let uri = "otpauth://totp/" + label + "?secret=" + secret.replace(/[\s-]/g, "").toUpperCase();
        if (issuer)
            uri += "&issuer=" + encodeURIComponent(issuer);
        uri += "&algorithm=" + (algorithm || "SHA1") + "&digits=" + (digits || 6) + "&period=" + (period || 30);
        addUri(uri);
    }
    // Atomic name and tags update (`authix edit NAME --stdin`).
    function edit(name, newName, tags) {
        error = "";
        run(["edit", name, "--stdin"], JSON.stringify({
            name: newName,
            tags: tags
        }), after(Tr.t("codes.saved", {
            name: newName
        })));
    }
    function remove(name) {
        error = "";
        run(["rm", name], null, after(Tr.t("codes.removed", {
            name
        })));
    }

    // Display helpers.
    function codeFor(name) {
        return codes[name] ?? revealed[name] ?? null;
    }
    function group(code) {
        if (!code)
            return "";
        const half = Math.floor(code.length / 2);
        return code.length >= 6 ? code.slice(0, half) + " " + code.slice(half) : code;
    }
    function matches(a, query) {
        const q = query.trim().toLowerCase();
        if (!q)
            return true;
        return [a.name, a.issuer ?? "", a.account, ...(a.tags ?? [])].some(f => f.toLowerCase().includes(q));
    }

    Component.onCompleted: refresh()

    onWatchingChanged: {
        if (watching) {
            error = "";
            message = "";
            refresh();
            startWatch();
        } else {
            watchRetry.stop();
            watch.running = false;
            clearSecrets();
        }
    }
    onInitializedChanged: startWatch()
    function startWatch() {
        if (watching && available && initialized && !watch.running)
            watch.running = true;
    }

    Component {
        id: runner
        Process {
            id: proc
            property var args: []
            property var input: null
            property var done: null
            // Output name (or "") to capture with grim and pipe to authix stdin.
            property var capture: null
            // Prefer the user's install locations; the compositor's PATH may lack them.
            readonly property string path: 'PATH="$HOME/.local/bin:$HOME/.nix-profile/bin:/run/current-system/sw/bin:$PATH"; '
            command: capture === null ? ["sh", "-c", path + 'exec authix "$@"', "authix", ...args] : ["sh", "-c", path + 'out=$1; shift; if [ -n "$out" ]; then grim -o "$out" -; else grim -; fi | authix "$@"', "authix", capture, ...args]
            stdinEnabled: input !== null
            stdout: StdioCollector {
                id: out
                onStreamFinished: proc.step()
            }
            stderr: StdioCollector {
                id: err
                onStreamFinished: proc.step()
            }
            // done() runs once the process exited and both streams finished.
            property int pending: 3
            property int exitCode: -1
            function step() {
                if (--pending > 0)
                    return;
                root.busy = Math.max(0, root.busy - 1);
                if (done)
                    done(exitCode, out.text, err.text);
                destroy();
            }
            onStarted: {
                if (input !== null) {
                    write(input);
                    input = null;
                    // Closes stdin, so readers that wait for EOF finish.
                    stdinEnabled = false;
                }
            }
            onExited: code => {
                exitCode = code;
                step();
            }
        }
    }

    // Live codes while the page is visible. Restarts if it stops early.
    Child {
        id: watch
        run: ["sh", "-c", 'PATH="$HOME/.local/bin:$HOME/.nix-profile/bin:/run/current-system/sw/bin:$PATH"; exec authix watch --json']
        stdout: SplitParser {
            onRead: line => {
                let w;
                try {
                    w = JSON.parse(line);
                } catch (e) {
                    return;
                }
                root.now = w.time;
                if (w.locked !== root.locked) {
                    root.locked = w.locked;
                    root.refresh();
                }
                const map = {};
                for (const c of w.codes)
                    map[c.name] = c;
                root.codes = map;
            }
        }
        onExited: code => {
            root.codes = {};
            if (code === 127)
                root.available = false;
            else if (code === 6)
                root.initialized = false;
            else if (root.watching)
                watchRetry.restart();
        }
    }
    Timer {
        id: watchRetry
        interval: 2000
        onTriggered: root.startWatch()
    }
    // Keep the bar indicator current when authix is used elsewhere: the kernel keyring
    // announces nothing, so one short `status` call a minute, and one at expiry.
    Connections {
        target: Clock
        enabled: root.available && !root.watching && !Shale.away
        function onMinutesChanged() {
            root.refresh(true);
        }
    }
    Timer {
        interval: Math.max(1000, (root.expiresAt - Date.now() / 1000 + 1) * 1000)
        running: root.expiresAt > 0 && !root.locked
        onTriggered: root.refresh(true)
    }
    // Countdown for the expiry line when watch is not running.
    Timer {
        interval: 1000
        repeat: true
        running: root.watching
        onTriggered: root.now = Date.now() / 1000
    }
}
