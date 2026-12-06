pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.theme

// Features that run small Wayland tools through Shale's protocols:
// night light (wlsunset, gamma control), screen off (wlopm, output power)
// and the on-screen keyboard (wtype, virtual keyboard). Each is offered
// only when its tool is installed.
Singleton {
    id: root
    property bool hasWlsunset: false
    property bool hasWlopm: false
    property bool hasWtype: false
    property bool keyboard: false
    property bool screensOff: false

    Process {
        running: true
        command: ["sh", "-c", "for t in wlsunset wlopm wtype; do command -v $t >/dev/null && echo $t; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.hasWlsunset = text.includes("wlsunset");
                root.hasWlopm = text.includes("wlopm");
                root.hasWtype = text.includes("wtype");
            }
        }
    }

    // wlsunset only warms between its two temperatures over the day, so a
    // 1K-wide range keeps it at the chosen temperature all the time.
    Process {
        running: Config.ready && Config.nightLight && root.hasWlsunset
        command: ["wlsunset", "-t", String(Config.nightLightTemp), "-T", String(Config.nightLightTemp + 1)]
    }

    function screenOff() {
        if (!hasWlopm)
            return;
        screensOff = true;
        Quickshell.execDetached(["wlopm", "--off", "*"]);
    }
    // Any input after "screen off" wakes the displays.
    IdleMonitor {
        enabled: root.screensOff
        timeout: 1
        onIsIdleChanged: {
            if (!isIdle && root.screensOff) {
                root.screensOff = false;
                Quickshell.execDetached(["wlopm", "--on", "*"]);
            }
        }
    }

    // Keys for the on-screen keyboard: text, or a key name with -k.
    function type(text) {
        if (hasWtype)
            Quickshell.execDetached(["wtype", text]);
    }
    function press(key, modifiers) {
        if (!hasWtype)
            return;
        let args = ["wtype"];
        for (const m of modifiers || [])
            args.push("-M", m);
        args.push("-k", key);
        for (const m of modifiers || [])
            args.push("-m", m);
        Quickshell.execDetached(args);
    }
}
