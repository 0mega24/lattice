import QtQuick
import Quickshell
import qs.config
import qs.services

// The store and the glass rule, for tests/shale.mjs: it prints each change of a part, and runs the commands it is
// told to. The glass rule starts with the first blur it is told.
ShellRoot {
    id: root
    function say(what, value) {
        console.log("SAY " + JSON.stringify([what, value]));
    }
    GlassRule {}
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
            if (title.startsWith("called "))
                root.say("called", Spaces.nameOf(Shale.windows[7].app_id));
            if (title.startsWith("run "))
                Shale.run(title.slice(4).split(" "), answer => root.say("answer", answer));
            if (title.startsWith("blur ")) {
                Config.glassBlur = Number(title.slice(5));
                Config.ready = true;
            }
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
        function onXwaylandEnded() {
            root.say("ended", Shale.session.xwayland_hangs);
        }
    }
}
