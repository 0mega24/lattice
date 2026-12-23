import QtQuick
import Quickshell
import qs.services

// The store alone, for tests/shale.mjs: it prints each change of a part, and runs the commands it is told to.
ShellRoot {
    id: root
    function say(what, value) {
        console.log("SAY " + JSON.stringify([what, value]));
    }
    Connections {
        target: Shale
        function onMonitorsChanged() {
            root.say("monitors", Shale.monitors);
        }
        function onSubspacesChanged() {
            root.say("subspaces", Shale.subspaces);
        }
        function onWindowsChanged() {
            root.say("windows", Shale.windows);
            if ("private" in (Shale.windows[7] ?? {}))
                root.say("written", Shale.titleOf(Shale.windows[7]));
            const title = Shale.windows[7]?.title ?? "";
            if (title.startsWith("run "))
                Shale.run(title.slice(4).split(" "), answer => root.say("answer", answer));
        }
        function onUsedChanged() {
            root.say("used", Shale.used);
        }
        function onCoveredChanged() {
            root.say("covered", Shale.covered);
        }
        function onFocusedScreenChanged() {
            root.say("focused", Shale.focusedScreen);
        }
        function onAwayChanged() {
            root.say("away", Shale.away);
        }
    }
}
