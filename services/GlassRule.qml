import Quickshell
import qs.config

// Tells Shale how to blur below the windows of the shell: at each connection and when the setting changes. Shale keeps
// rules it got from outside through its own reload, so those of an earlier run are taken away first. The names have
// no such rule in the user's file: the first one wins.
Scope {
    id: root
    readonly property var names: ["main", "launcher", "dock", "shot", "keyboard", "labels", "move", "whichkey", "config-errors", "overview-titles"].map(name => "quickshell-" + name)
    // Empty while there is nobody to tell.
    readonly property string glassRule: Config.ready && Shale.live ? `blur_xray=${Config.glassShows === "wallpaper" ? "true" : "auto"} blur_strength=${Config.glassBlur}` : ""
    // A list is on its way. A change until then goes with its answer, so two changes never leave two rules.
    property bool asking: false
    onGlassRuleChanged: {
        if (!glassRule || asking)
            return;
        asking = true;
        Shale.run(["rule", "-l"], answer => {
            asking = false;
            if (!answer.ok || !glassRule)
                return;
            for (const line of answer.output.split("\n")) {
                const [, id, name] = line.match(/^(\d+): (\S+) blur_xray=(?:true|auto)\b/) ?? [];
                if (names.includes(name))
                    Shale.run(["rule", "-r", id]);
            }
            for (const name of names)
                Shale.run(["rule", "-a", name, ...glassRule.split(" ")]);
        });
    }
}
