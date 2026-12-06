//@ pragma UseQApplication
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.config
import qs.theme
import qs.services
import qs.components
import qs.surfaces

ShellRoot {
    id: root
    // Referencing these services starts them with the shell.
    Component.onCompleted: {
        Notifs.count;
        Audio.volume;
        Brightness.percent;
        Wallpapers.path;
        ShellState.polkit = polkitAgent;
    }
    Connections {
        target: Shale
        function onFocusedOutputChanged() {
            ShellState.focusedScreen = Quickshell.screens.find(s => s.name === Shale.focusedOutput) || null;
        }
    }
    PolkitAgent {
        id: polkitAgent
        path: "/org/quickshell/PolicyKit1/AuthenticationAgent"
    }
    // Apps and the lock follow the palette: resolved colours go to the state
    // file, Spotify and Vesktop get theirs from the theme scripts.
    Timer {
        id: paletteSync
        interval: 800
        onTriggered: {
            const p = {
                background: Colors.ground.toString(),
                surface: Colors.layer1.toString(),
                raised: Colors.layer2.toString(),
                container: Colors.selected.toString(),
                foreground: Colors.ink.toString(),
                muted: Colors.dim.toString(),
                accent: Colors.accent.toString(),
                onAccent: Colors.onAccent.toString(),
                border: Colors.rule.toString(),
                red: Colors.red.toString(),
                green: Colors.green.toString(),
                yellow: Colors.yellow.toString()
            };
            Store.palette = p;
            const script = name => Qt.resolvedUrl("scripts/" + name).toString().replace("file://", "");
            Quickshell.execDetached([script("spicetify-colors"), p.background, p.surface, p.raised, p.foreground, p.muted, p.accent, p.onAccent, p.container, p.border, p.red]);
            Quickshell.execDetached([script("vesktop-colors"), p.background, p.surface, p.raised, p.foreground, p.muted, p.accent, p.onAccent, p.container, p.border, p.red, p.green, p.yellow]);
            Quickshell.execDetached([script("color-scheme"), Colors.light ? "light" : "dark"]);
        }
    }
    Connections {
        target: Colors
        function onAccentChanged() {
            paletteSync.restart();
        }
        function onGroundChanged() {
            paletteSync.restart();
        }
    }
    IdleMonitor {
        enabled: Config.idleLock
        timeout: Math.max(30, Config.lockTimeout)
        respectInhibitors: true
        onIsIdleChanged: {
            if (isIdle)
                Session.lock();
        }
    }
    IpcHandler {
        target: "lattice"
        function open(panel: string): void {
            ShellState.open(panel);
        }
        function close(): void {
            ShellState.close();
        }
        function launcher(query: string): void {
            // With a query, an open launcher takes the new query instead of closing.
            if (!query || ShellState.panel !== "launcher")
                ShellState.open("launcher");
            ShellState.launcherQuery = query;
        }
        function mode(): void {
            Config.mode = Config.mode === "light" ? "dark" : "light";
        }
        function dnd(): void {
            Config.doNotDisturb = !Config.doNotDisturb;
        }
        function caffeine(): void {
            ShellState.caffeine = !ShellState.caffeine;
        }
        function track(): void {
            ShellState.trackPeekSerial++;
        }
        function media(action: string): void {
            Media.command(action);
        }
        function screenshot(mode: string): void {
            ShellState.screenshot(mode);
        }
        // Stop a running recording, or open the capture picker in record mode.
        function record(): void {
            if (Recorder.recording)
                Recorder.stop();
            else
                ShellState.screenshot("record");
        }
        function lock(): void {
            Session.lock();
        }
        function state(): string {
            return JSON.stringify({
                panel: ShellState.panel,
                screen: ShellState.screen?.name ?? null,
                focused: ShellState.focusedScreen?.name ?? null,
                screens: Quickshell.screens.map(s => s.name),
                mode: Config.mode,
                accent: Colors.accent.toString()
            });
        }
    }
    Capture {}
    Wallpaper {}
    Variants {
        model: Quickshell.screens
        ShellWindow {}
    }
}
