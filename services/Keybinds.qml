pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "keynames.js" as Names

// Shale's live bindings (`shalec wm --binds`), with a readable label and a
// group for each. Refreshed every time something asks, so it never goes stale.
Singleton {
    id: root
    property var binds: []
    readonly property alias busy: proc.running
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
    function group(command) {
        if (/^.*(?:shellctl|latticectl)"?\)?"?\s+\S/.test(command))
            return "shell";
        if (/shalec"?\s+scratchpad/.test(command))
            return "scratchpads";
        return /shalec"?\s/.test(command) ? "windows" : /XF86|pactl|brightnessctl|playerctl/.test(command) ? "media" : "apps";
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
                    const label = Names.plain(command, Tr.t);
                    out.push({
                        combo,
                        keys: Names.keys(combo, Tr.t),
                        command,
                        group: root.group(command),
                        label: label[0].toUpperCase() + label.slice(1)
                    });
                }
                root.binds = out;
            }
        }
    }
}
