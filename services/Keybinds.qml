pragma Singleton
import QtQuick
import Quickshell
import qs.config
import "keynames.js" as Names

// Shale's live bindings, with a readable label and a group for each. Read again after each load of its config.
Singleton {
    id: root
    property var list: []
    readonly property var binds: list.map(bind => {
        // The config can say it itself.
        const label = bind.label || Names.plain(bind.command, Tr.t);
        return {
            combo: bind.keys,
            keys: Names.keys(bind.keys, Tr.t),
            command: bind.command,
            group: group(bind.command),
            label: label[0].toUpperCase() + label.slice(1)
        };
    })
    // One entry for each deed; `others` are the keys it has besides the first.
    readonly property var joined: {
        const found = {};
        for (const b of binds) {
            const deed = b.label + "\n" + b.command, first = found[deed];
            if (first)
                first.others.push(b.keys);
            else
                found[deed] = Object.assign({
                    others: []
                }, b);
        }
        return Object.values(found);
    }

    // Empty without a connection: the next Shale can have other bindings after as many loads.
    readonly property string version: Shale.live ? String(Shale.session.config.loads) : ""
    onVersionChanged: read()
    function read() {
        if (version)
            Shale.run(["wm", "--binds"], answer => {
                if (answer.ok)
                    list = JSON.parse(answer.output);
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
