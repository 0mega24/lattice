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
import qs.widgets

ShellRoot {
    id: root
    // Referencing these services starts them with the shell.
    Component.onCompleted: {
        Notifs.count;
        Agenda.reminders;
        Audio.volume;
        Changes.settled;
        Brightness.percent;
        Wallpapers.path;
        ShellState.polkit = polkitAgent;
    }
    Connections {
        target: Shale
        function onFocusedScreenChanged() {
            ShellState.focusedScreen = Quickshell.screens.find(s => s.name === Shale.focusedScreen) || null;
        }
        function onXwaylandEnded() {
            Notifs.tell({
                key: "xwayland",
                appName: "Lattice",
                sign: "app-window",
                summary: Tr.t("told.xwayland"),
                body: Tr.t("told.xwayland.why")
            });
        }
    }
    // Quickshell reloads at the first changed file, so a `git pull` could load a shell with files
    // missing: no launcher results, no wallpaper. In a clone, reload once, after git has written its
    // log, which it does last. A worktree or a copy has no such file and reloads on every edit.
    FileView {
        path: Qt.resolvedUrl(".git/logs/HEAD").toString().replace("file://", "")
        printErrors: false
        onLoaded: {
            watchChanges = true;
            Quickshell.watchFiles = false;
        }
        onFileChanged: checkedOut.restart()
    }
    Timer {
        id: checkedOut
        interval: 300
        onTriggered: Quickshell.reload(false)
    }
    PolkitAgent {
        id: polkitAgent
        path: "/org/quickshell/PolicyKit1/AuthenticationAgent"
    }
    // Another workspace or another window: what was open closes, as with a click beside it. Opening a panel takes the keyboard from
    // the window, which is no change of window.
    Scope {
        id: elsewhere
        readonly property string spaces: Quickshell.screens.map(s => s.name + ":" + (Shale.shownOn(s.name)?.workspace ?? "")).join()
        readonly property var window: ToplevelManager.activeToplevel
        property var before: null
        // A layout on trial may turn a display on or off: the question whether to keep it stays.
        onSpacesChanged: if (!Displays.pending && !Displays.busy)
            ShellState.leave()
        onWindowChanged: {
            if (window && before && window !== before)
                ShellState.leave();
            if (window)
                before = window;
        }
    }
    // What the lock and other programs, such as a Stream Deck, know of the desktop: they read the state file.
    Binding {
        target: Store
        property: "desktop"
        when: Store.ready
        restoreMode: Binding.RestoreNone
        value: ({
                picture: DeepClock.picture,
                outline: DeepClock.outline,
                feather: DeepClock.feather,
                lines: DeepClock.style === "lines",
                map: DeepClock.masked && (DeepClock.found !== null || DeepClock.own.x !== undefined) ? DeepClock.map : "",
                place: DeepClock.found !== null || DeepClock.own.x !== undefined ? DeepClock.place : null,
                weather: Weather.ready ? Math.round(Weather.temperature) + "° " + Weather.summary : "",
                waiting: Notifs.count,
                apps: Notifs.apps,
                awake: ShellState.caffeine
            })
    }
    // Apps and the lock follow the palette: resolved colors go to the state
    // file, Spotify and Vesktop get theirs from the colors helper.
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
                bright: Colors.glassBright.toString(),
                chosen: Colors.glassChosen.toString(),
                border: Colors.rule.toString(),
                red: Colors.red.toString(),
                green: Colors.green.toString(),
                yellow: Colors.yellow.toString()
            };
            Store.palette = p;
            Quickshell.execDetached([Config.ctl, "run", "colours", Colors.light ? "light" : "dark", JSON.stringify(p), Config.vesktopTheme, Config.spotifyTheme]);
        }
    }
    Connections {
        target: Config
        function onVesktopThemeChanged() {
            paletteSync.restart();
        }
        function onSpotifyThemeChanged() {
            paletteSync.restart();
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
    // One for each time: a monitor whose timeout changes later never reports again (Quickshell 0.3.2).
    Variants {
        model: Config.ready && Config.idleLock ? [Math.max(30, Config.lockTimeout)] : []
        IdleMonitor {
            required property int modelData
            timeout: modelData
            respectInhibitors: true
            onIsIdleChanged: if (isIdle)
                Session.lock()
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
        function setMode(mode: string): void {
            if (mode === "light" || mode === "dark")
                Config.mode = mode;
        }
        // "tomorrow 15:00 call Ana", "in 20 min tea". Answers when it will be.
        function remind(text: string): string {
            const one = Agenda.add(text, 0);
            return one ? (one.at ? new Date(one.at).toString() : "note") : "nothing to remind of";
        }
        function dnd(): void {
            Config.doNotDisturb = !Config.doNotDisturb;
        }
        // Drops the notifications of one app, by the name that state.json has.
        function clearApp(name: string): void {
            Notifs.clearApp(name);
        }
        function caffeine(): void {
            ShellState.caffeine = !ShellState.caffeine;
        }
        function track(): void {
            ShellState.trackPeekSerial++;
        }
        // The song with its controls, open or closed.
        function island(): void {
            ShellState.islandSerial++;
        }
        function media(action: string): void {
            Media.command(action);
        }
        // Open the dashboard on a piece, by its index in Config.dashboardTabs (0 is the first).
        function dashboard(tab: int): void {
            ShellState.dash = Config.dashboardTabs[tab] ?? ShellState.dash;
            if (ShellState.panel !== "dashboard")
                ShellState.open("dashboard");
        }
        // Open settings on a section, or close them there: 0 general, 1 appearance, 2 displays, 3 bar, 4 keys, 5 lock.
        function settings(tab: int): void {
            const there = ShellState.panel === "settings" && ShellState.settingsTab === tab;
            ShellState.settingsTab = tab;
            if (there || ShellState.panel !== "settings")
                ShellState.open("settings");
        }
        // Sets the wallpaper; a non-empty shader (liquid, wipe, glitch,
        // crossfade, outline, colonies) is used for this change only.
        function wallpaper(path: string, shader: string): string {
            Wallpapers.once = shader;
            Config.wallpaper = path;
            return "ok";
        }
        // After a change by hand in masks/ (scripts/wallmap edit): cuts the layers of the wallpaper again.
        function layers(): void {
            DeepClock.redo();
        }
        function wallpapers(): void {
            ShellState.open("wallpapers");
        }
        function overview(): void {
            ShellState.close();
            ShellState.toggleOverview();
        }
        // A key on every window that shows. The action is a command of Shale with {} for the window; empty
        // goes to the window. A second call closes them.
        function labels(action: string): void {
            const next = ShellState.labels ? "" : action || "node {} -f";
            ShellState.close();
            ShellState.labels = next;
        }
        function screenshot(mode: string): void {
            ShellState.screenshot(mode);
        }
        // A finished capture (the screenshot helper): kind is saved, copied or recorded. Answers "card"
        // when the card shows it.
        function shot(file: string, kind: string): string {
            return Shots.show(file, kind) ? "card" : "";
        }
        // A picture on top of the windows, with its upper left corner there (global logical pixels) and that wide.
        function pin(file: string, x: int, y: int, w: int): void {
            Shots.pin(file, x, y, w);
        }
        // The keyboard to the card of the last capture.
        function shotKeys(): void {
            Shots.keys = Shots.card !== null;
        }
        // Stop a running recording, or open the capture tool with record on.
        function record(): void {
            if (Recorder.recording)
                Recorder.stop();
            else
                Quickshell.execDetached([Config.ctl, "screenshot", "record"]);
        }
        // The capture tool's recording: an area in global logical pixels.
        // sound: none, system, mic or both. format: mp4 or gif.
        function recordRect(x: int, y: int, w: int, h: int, sound: string, format: string): void {
            Recorder.start(x, y, w, h, sound, format);
        }
        function lock(): void {
            Session.lock();
        }
        // The machine woke from sleep (the sleep-lock helper).
        function wake(): void {
            Clock.wake();
        }
        function state(): string {
            return JSON.stringify({
                panel: ShellState.panel,
                screen: ShellState.screen?.name ?? null,
                focused: ShellState.focusedScreen?.name ?? null,
                screens: Quickshell.screens.map(s => s.name),
                mode: Config.mode,
                awake: ShellState.caffeine,
                accent: Colors.accent.toString()
            });
        }
    }
    // Authenticator (authix CLI). Codes and passphrases never pass through IPC:
    // unlock happens in the page, and `copy` puts the code on the clipboard.
    IpcHandler {
        target: "authix"
        function toggle(): void {
            Authix.toggle();
        }
        function open(): void {
            if (!ShellState.shows("authix"))
                Authix.toggle();
        }
        function close(): void {
            if (ShellState.shows("authix"))
                ShellState.close();
        }
        // Open the page with the search field filled in.
        function search(query: string): void {
            ShellState.authixQuery = query;
            if (ShellState.shows("authix"))
                ShellState.close();
            Authix.toggle();
        }
        // Copy one account's code to the clipboard. Opens the page on failure
        // (locked, no match, ambiguous match).
        function copy(name: string): void {
            Authix.copyFromIpc(name);
        }
        function lock(): void {
            Authix.lock();
        }
        // Add from "clipboard" or "screen" (QR region selection).
        function add(source: string): string {
            if (source === "screen")
                Authix.scan();
            else if (source === "clipboard")
                Authix.add("clipboard");
            else
                return "use clipboard or screen";
            return "";
        }
        // Cached state, refreshed in the background on each call.
        function status(): string {
            Authix.refresh();
            return JSON.stringify({
                available: Authix.available,
                initialized: Authix.initialized,
                locked: Authix.locked,
                expires_in: Authix.expiresIn < 0 ? null : Authix.expiresIn,
                accounts: Authix.locked ? null : Authix.accountCount,
                error: Authix.error || null,
                message: Authix.message || null,
                busy: Authix.busy
            });
        }
        // Account metadata only (no secrets, no codes), as from `authix list --json`.
        function accounts(): string {
            if (!Authix.locked)
                Authix.refreshAccounts();
            return JSON.stringify(Authix.locked ? [] : Authix.accounts);
        }
    }

    Capture {}
    ShotCard {}
    WhichKey {}
    ConfigErrors {}
    WindowLabels {}
    MoveKeys {}
    OverviewTitles {}
    TabTitles {}
    Variants {
        model: Shots.pins
        ShotPin {}
    }
    Wallpaper {}
    GlassRule {}
    Variants {
        model: Quickshell.screens
        ShellWindow {}
    }
    // Before the clock, which lies on top of it.
    Variants {
        model: Quickshell.screens.filter(s => Stage.on(Config.loadScreens, s.name))
        LoadWindow {}
    }
    DeepClockWindow {}
    Variants {
        model: Widgets.ids
        WidgetWindow {}
    }
    Variants {
        model: Quickshell.screens
        SelectBox {}
    }
}
