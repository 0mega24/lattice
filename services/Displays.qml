pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme

Singleton {
    id: root
    property var outputs: []
    property var pending: null
    property bool hasSaved: false
    property string error: ""
    property string topology: ""
    property string operation: ""
    property string request: ""
    property var queued: null
    property string lastResponse: ""
    property real now: Date.now() / 1000
    readonly property int remaining: pending ? Math.max(0, Math.ceil(pending.deadline - now)) : 0
    readonly property bool busy: queued !== null || (worker.running && operation !== "query")
    readonly property bool refreshing: worker.running
    signal applied

    function run(action, values) {
        if (worker.running) {
            if (action === "query")
                return false;
            queued = {
                action,
                values
            };
            deferred.restart();
            return true;
        }
        operation = action;
        request = JSON.stringify(Object.assign({
            action
        }, values || {})) + "\n";
        worker.running = true;
        return true;
    }
    function refresh() {
        return run("query");
    }
    function test(layout) {
        return run("apply", {
            outputs: layout
        });
    }
    function keep() {
        return run("keep", {
            token: pending?.token ?? ""
        });
    }
    function revert() {
        return run("revert");
    }

    // Only a change of connected screens restores a saved layout (below). A restore at
    // start moved a lone screen while Shale kept its windows at the old position.
    Component.onCompleted: run("query")
    Process {
        id: worker
        command: ["python3", Qt.resolvedUrl("../scripts/displays.py").toString().replace("file://", "")]
        stdinEnabled: true
        onStarted: write(root.request)
        stdout: StdioCollector {
            onStreamFinished: {
                // A repeated query answer changes nothing; skip re-assigning.
                if (root.operation === "query" && text === root.lastResponse)
                    return;
                root.lastResponse = text;
                try {
                    const response = JSON.parse(text);
                    root.error = response.error || "";
                    if (!response.outputs)
                        return;
                    const changed = root.topology !== "" && root.topology !== response.signature;
                    root.topology = response.signature;
                    root.outputs = response.outputs;
                    root.pending = response.pending;
                    root.hasSaved = response.hasSaved;
                    if (root.operation !== "query")
                        root.applied();
                    if (changed && !response.pending)
                        reconnect.restart();
                } catch (e) {
                    root.error = "Could not read display information: " + e;
                }
            }
        }
        stderr: StdioCollector {
            id: workerErrors
        }
        onExited: (code, status) => {
            if (code !== 0 && !root.error)
                root.error = workerErrors.text.trim() || "Display operation failed";
        }
    }
    Timer {
        id: deferred
        interval: 50
        onTriggered: {
            if (worker.running) {
                restart();
                return;
            }
            const next = root.queued;
            root.queued = null;
            if (next)
                root.run(next.action, next.values);
        }
    }
    Timer {
        id: reconnect
        interval: 500
        onTriggered: {
            if (!root.run("restore"))
                restart();
        }
    }
    // While a test layout awaits confirmation, tick the countdown and
    // follow the helper's state every second.
    Timer {
        interval: 1000
        running: root.pending !== null
        repeat: true
        onTriggered: {
            root.now = Date.now() / 1000;
            root.refresh();
        }
    }
    onPendingChanged: now = Date.now() / 1000
    // Otherwise only re-query when Shale's output list changes (hotplug,
    // mode or position change), which Shale.qml already polls cheaply, plus
    // a slow fallback for anything Shale's query does not show. This used
    // to start a Python helper every 4 seconds.
    Connections {
        target: Shale
        function onOutputsChanged() {
            if (!root.refresh())
                deferredRefresh.restart();
        }
    }
    Timer {
        id: deferredRefresh
        interval: 300
        onTriggered: if (!root.refresh())
            restart()
    }
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
