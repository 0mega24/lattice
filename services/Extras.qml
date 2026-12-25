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
    property bool hasHc: false
    // power-profiles-daemon owns this bus name while it runs.
    property bool hasPowerProfiles: false
    property bool keyboard: false
    // What it takes of the foot of the screen.
    readonly property int keyboardTall: 268 + Config.pieceGap
    property bool screensOff: false

    Process {
        running: true
        command: ["sh", "-c", "for t in wlsunset wlopm wtype hc; do command -v $t >/dev/null && echo $t; done; busctl --system status org.freedesktop.UPower.PowerProfiles >/dev/null 2>&1 && echo power-profiles"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.hasWlsunset = text.includes("wlsunset");
                root.hasWlopm = text.includes("wlopm");
                root.hasWtype = text.includes("wtype");
                root.hasHc = /^hc$/m.test(text);
                root.hasPowerProfiles = text.includes("power-profiles");
            }
        }
    }

    // Shale turns them on again itself at the next input. One that does not know the command, or another compositor, gets wlopm.
    readonly property bool canScreenOff: hasWlopm || Shale.live
    function screenOff() {
        if (Shale.live)
            Shale.run(["monitor", "all", "--awake", "false"], answer => answer.ok || powerOff());
        else
            powerOff();
    }
    function powerOff() {
        if (!hasWlopm)
            return;
        screensOff = true;
        Quickshell.execDetached(["wlopm", "--off", "*"]);
    }
    // Any input after "screen off" wakes the displays.
    IdleMonitor {
        enabled: root.screensOff
        timeout: 1
        // Keep awake must not hide the input that turns them on again.
        respectInhibitors: false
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
