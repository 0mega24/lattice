pragma Singleton
import QtQuick
import Quickshell
import "keynames.js" as Names

// Shale's live bindings, with a readable label and a group for each. Read again after each load of its config.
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

    // Empty without a connection: the next Shale can have other bindings after as many loads.
    readonly property string version: Shale.live ? String(Shale.session.config.loads) : ""
    onVersionChanged: read()
    function read() {
        if (version)
            Shale.run(["wm", "--binds"], answer => {
                if (answer.ok)
                    binds = JSON.parse(answer.output).map(bind => ({
                                combo: bind.keys,
                                keys: Names.keys(bind.keys),
                                command: bind.command,
                                group: group(bind.command),
                                label: Names.plain(bind.command)
                            }));
            });
    }
    function group(command) {
        if (/^.*(?:shellctl|latticectl)"?\)?"?\s+\S/.test(command))
            return "shell";
        if (/shalec"?\s+scratchpad/.test(command))
            return "scratchpads";
        return /shalec"?\s/.test(command) ? "windows" : /XF86|pactl|brightnessctl|playerctl/.test(command) ? "media" : "apps";
    }
}
