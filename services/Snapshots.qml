pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme

// Quarter-size screenshots of each workspace, keyed "screen/subspace", for
// the overview. Taken with grim into the private runtime directory, which
// is cleared at logout.
Singleton {
    id: root
    readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/quickshell-workspaces"
    readonly property real scale: 0.25
    // key -> image URL (with a version suffix so views reload it).
    property var shots: ({})
    property var queue: []
    // While the overview is on screen, snapshots would capture it; jobs wait.
    property bool paused: false
    onPausedChanged: next()
    signal taken(string key)

    function take(screenName, subspace) {
        const key = screenName + "/" + subspace;
        if (!queue.some(q => q.key === key))
            queue = queue.concat([
                {
                    key,
                    screenName,
                    path: dir + "/" + screenName + "-" + subspace + ".png"
                }
            ]);
        next();
    }
    function next() {
        if (paused || shot.running || queue.length === 0)
            return;
        const job = queue[0];
        queue = queue.slice(1);
        shot.key = job.key;
        shot.path = job.path;
        shot.command = ["sh", "-c", 'umask 077; mkdir -p "$1" && grim -o "$2" -s "$3" -l 1 "$4"', "sh", dir, job.screenName, String(scale), job.path];
        shot.running = true;
    }
    Process {
        id: shot
        property string key
        property string path
        onExited: code => {
            if (code === 0) {
                const s = Object.assign({}, root.shots);
                s[key] = "file://" + path + "?" + Date.now();
                root.shots = s;
                root.taken(key);
            }
            root.next();
        }
    }
}
