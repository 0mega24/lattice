pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Shale's live bindings (`shalec wm --binds`), with a readable label and a
// group for each. Refreshed every time something asks, so it never goes stale.
Singleton {
    id: root
    property var binds: []
    // Commands bound to more than one combo.
    readonly property var duplicates: {
        const seen = {};
        for (const b of binds)
            (seen[b.command] = seen[b.command] || []).push(b.combo);
        return Object.keys(seen).filter(c => seen[c].length > 1).map(c => seen[c]);
    }

    function refresh() {
        if (!proc.running)
            proc.running = true;
    }
    // "super+shift+d" -> "super ⇧ d"
    function pretty(combo) {
        return combo.replace(/^@/, "").replace(/shift/g, "⇧").replace(/Return/g, "↵").replace(/BackSpace/g, "⌫").replace(/comma/g, ",").replace(/period/g, ".").replace(/grave/g, "`").replace(/\+/g, " ");
    }
    function describe(command) {
        // The last one: the binds of setup say `"$(command -v latticectl || echo ".../latticectl")" open x`.
        const ctl = command.match(/^.*(?:shellctl|latticectl)"?\)?"?\s+(.*)$/);
        if (ctl)
            return {
                group: "shell",
                label: ctl[1]
            };
        const shale = command.match(/shalec"?\s+(.*)$/);
        if (shale)
            return {
                group: shale[1].startsWith("scratchpad") ? "scratchpads" : "windows",
                label: shale[1].replace(/\s*\{\}\s*/g, " ").trim()
            };
        if (/XF86|pactl|brightnessctl|playerctl/.test(command))
            return {
                group: "media",
                label: command.replace(/^\/bin\/sh -c\s*/, "")
            };
        return {
            group: "apps",
            label: command.replace(/^\/bin\/sh -c\s*/, "").replace(/"\$\{XDG_CONFIG_HOME:-\$HOME\/\.config\}\//, "~/.config/").replace(/"/g, "")
        };
    }
    Process {
        id: proc
        command: [Config.ctl, "run", "shalec", "wm", "--binds"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const line of text.split("\n")) {
                    const at = line.indexOf(" -- ");
                    if (at < 0)
                        continue;
                    const combo = line.slice(0, at).trim();
                    const command = line.slice(at + 4).trim();
                    const d = root.describe(command);
                    out.push({
                        combo,
                        keys: root.pretty(combo),
                        command,
                        group: d.group,
                        label: d.label
                    });
                }
                root.binds = out;
            }
        }
    }
}
