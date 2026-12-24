pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// The plugins there are (plugins/README.md): folders in ~/.config/lattice/plugins, then those that came with the shell.
Singleton {
    id: root
    // {name: {Bar: file, Launcher: file, Dash: file}}
    property var all: ({})
    // The file of one part of "plugin:<name>"; empty until the folders are read, or when it has none.
    function url(entry, part) {
        const file = all[entry.replace(/^plugin:/, "")]?.[part];
        return file ? "file://" + file : "";
    }
    // As choices of a list setting: those that have the part, and those the list names.
    function choices(part, named) {
        const there = Object.keys(all).filter(n => all[n][part]).map(n => "plugin:" + n);
        return [...new Set(there.concat(named.filter(n => n.startsWith("plugin:"))))].map(n => [n, n.slice(7)]);
    }
    Process {
        running: true
        command: ["sh", "-c", 'for d in "$@"; do for p in Bar Launcher Dash; do for f in "$d"/*/$p.qml; do [ -f "$f" ] && printf "%s\\t%s\\n" "$p" "$f"; done; done; done; true', "sh", Config.dir + "/plugins", Qt.resolvedUrl("../plugins").toString().replace("file://", "")]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const line of text.split("\n").filter(l => l)) {
                    const [part, file] = line.split("\t"), name = file.split("/").slice(-2)[0];
                    found[name] = Object.assign({
                        [part]: file
                    }, found[name]);
                }
                root.all = found;
            }
        }
    }
}
