import Quickshell
import Quickshell.Io
import qs.config

// Tells Shale how to blur below the windows of the shell. Apart from the state of Shale, which it does not read.
Scope {
    id: root
    // What the blur below our glass shows. Shale keeps rules it got from outside through its own reload, so those of
    // an earlier run are taken away first. The names have no such rule in the user's file: the first one wins.
    readonly property string glassRule: Config.ready ? `blur_xray=${Config.glassShows === "wallpaper" ? "true" : "auto"} blur_strength=${Config.glassBlur}` : ""
    onGlassRuleChanged: {
        if (!glassRule)
            return;
        glass.running = false;
        glass.command = glass.start.concat([Config.ctl, glassRule, "quickshell-main", "quickshell-launcher", "quickshell-dock", "quickshell-shot", "quickshell-keyboard"]);
        glass.running = true;
    }
    Process {
        id: glass
        readonly property var start: ["sh", "-c", `ctl=$1 new=$2; shift 2
            "$ctl" run shalec rule -l | while IFS=': ' read -r id name rest; do
                case "$rest" in blur_xray=true* | blur_xray=auto*) ;; *) continue ;; esac
                for own; do [ "$name" = "$own" ] && "$ctl" run shalec rule -r "$id"; done
            done
            for own; do "$ctl" run shalec rule -a "$own" $new; done`, "sh"]
        stderr: StdioCollector {
            onStreamFinished: if (text)
                console.warn("glass:", text)
        }
    }
}
