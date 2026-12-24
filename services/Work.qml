pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Agents and machines from herdr (`hc ls`), and ready work from bd for Config.workRepos. It reads once a minute while something shows
// it (`users`); bd, which opens each repo, once, and then only for the open piece (`readers`). What it read stays for the next time.
Singleton {
    id: root
    // Without herdr and repos there are only the notes.
    readonly property bool there: Extras.hasHc || Config.workRepos.length > 0
    property int users: 0
    property int readers: 0
    property var terminals: []
    property var machines: []
    property bool looked: false
    property var ready: [] // [{repo, id, title, priority}]
    // The ones that work first, then those that wait for something.
    readonly property var agents: {
        const order = a => a.status === "working" ? 0 : a.status === "blocked" ? 1 : 2;
        return terminals.filter(t => t.agent === "claude-code" || t.agent === "codex").sort((a, b) => order(a) - order(b));
    }
    readonly property int working: agents.filter(a => a.status === "working").length
    function nameOf(agent) {
        return agent.name || agent.where || agent.address || "";
    }

    Timer {
        interval: 60000
        running: root.users > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: herdr.running = true
    }
    Timer {
        interval: 60000
        running: (root.readers > 0 || root.users > 0 && !root.looked) && Config.workRepos.length > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: beads.running = true
    }
    Process {
        id: herdr
        command: ["hc", "ls"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const found = JSON.parse(text);
                    root.terminals = found.terminals ?? [];
                    root.machines = found.machines ?? [];
                } catch (e) {
                    root.terminals = [];
                }
            }
        }
    }
    // One line of JSON per repo: {"repo": name, "items": [...]}
    Process {
        id: beads
        command: ["sh", "-c", 'for r in "$@"; do case "$r" in "~"*) d="$HOME${r#\\~}" ;; *) d="$r" ;; esac; printf \'{"repo":"%s","items":\' "$(basename "$d")"; (cd "$d" 2>/dev/null && bd --readonly --sandbox ready --json 2>/dev/null | tr -d "\\n") || printf "[]"; printf "}\\n"; done', "sh"].concat(Config.workRepos)
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const line of text.split("\n")) {
                    try {
                        const r = JSON.parse(line);
                        for (const it of r.items ?? [])
                            out.push({
                                repo: r.repo,
                                id: it.id,
                                title: it.title,
                                priority: it.priority ?? 9
                            });
                    } catch (e) {}
                }
                out.sort((a, b) => a.priority - b.priority);
                root.ready = out;
                root.looked = true;
            }
        }
    }
}
