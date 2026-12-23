pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "../components/span.js" as Span

Singleton {
    id: root
    readonly property string path: Config.wallpaper
    // A transition for the next change only (IPC `wallpaper PATH SHADER`).
    property string once: ""
    // The wallpaper the picker is browsing: drawn over the real one, with no
    // recolour, until it is applied or the picker closes.
    property string preview: ""
    // The frame being tuned in the picker ({ path, x, y, zoom }): shown live, saved on enter.
    property var tuning: null
    // The saved frame of a wallpaper, by full path or file name, or null for a centred crop.
    function frameFor(path) {
        if (tuning && tuning.path === path)
            return tuning;
        const all = Config.wallpaperFrames;
        return all[path] ?? all[path.split("/").pop()] ?? null;
    }
    // gowall turns the wallpaper into colors: it rewrites Ghostty's palette (reloaded over
    // D-Bus by scripts/ghostty-reload) and writes its candidate colors for the seed below.
    // The terminal follows the shell's light/dark mode (gowall's own "auto" would follow the
    // desktop portal instead). One config ($HOME/.config/gowall) serves both modes.
    readonly property string ghosttyReload: Qt.resolvedUrl("../scripts/ghostty-reload").toString().replace("file://", "")
    // gowall also writes Neovim's "gowall" colorscheme; this reloads it in running instances.
    readonly property string nvimReload: Qt.resolvedUrl("../scripts/nvim-reload").toString().replace("file://", "")
    readonly property string gowall: "gowall" // from PATH: the AUR package on Artix, the gowall flake on NixOS
    readonly property string mode: Config.mode
    // Must match the quickshell template's target (gowall targets allow only $HOME there).
    readonly property string gowallColors: Quickshell.env("HOME") + "/.local/state/gowall/quickshell.json"

    function pick(text) {
        let colors;
        try {
            colors = JSON.parse(text).candidates || [];
        } catch (e) {
            console.warn("gowall output unreadable:", e);
            return null;
        }
        let best = null, bestScore = -1;
        for (const cand of colors) {
            const c = Qt.color(cand.hex);
            const l = c.hslLightness, s = c.hslSaturation;
            const usable = l > 0.12 && l < 0.88 ? 1 : 0.15;
            const score = cand.share * (0.15 + s * s) * usable * (1 - Math.abs(l - 0.5));
            if (score > bestScore) {
                bestScore = score;
                best = cand.hex;
            }
        }
        return best;
    }
    // A colour chosen in the picker leads the palette in place of the pick above ("" for the
    // pick again). Kept by file name, like the frames.
    function leadFor(path) {
        return Store.wallpaperLeads[path.split("/").pop()] ?? "";
    }
    function setLead(target, hex) {
        const all = Object.assign({}, Store.wallpaperLeads);
        const name = target.split("/").pop();
        if (hex)
            all[name] = hex;
        else
            delete all[name];
        Store.wallpaperLeads = all;
        if (target !== path)
            return;
        if (hex)
            Store.seedColor = Store.seedLight = hex;
        else
            extract();
    }
    function base(text) {
        try {
            return JSON.parse(text).background || null;
        } catch (e) {
            return null;
        }
    }
    // Darkening a light pastel for the light theme turns it muddy (peach becomes rust),
    // so the light accent is picked separately: the most colourful wallpaper colour
    // near reading-text lightness.
    function pickLight(text) {
        let colors;
        try {
            colors = JSON.parse(text).candidates || [];
        } catch (e) {
            return null;
        }
        let best = null, bestScore = -1;
        for (const cand of colors) {
            const c = Qt.color(cand.hex);
            const chroma = Math.max(c.r, c.g, c.b) - Math.min(c.r, c.g, c.b);
            const d = (c.hslLightness - 0.45) / 0.18;
            const score = cand.share * (0.005 + chroma * chroma) * Math.exp(-d * d);
            if (score > bestScore) {
                bestScore = score;
                best = cand.hex;
            }
        }
        return best;
    }
    // With two or more screens on, the side screens continue the primary's wallpaper in the
    // look Config.sideWallpaper: screen name -> file. Empty with one screen. scripts/spans
    // draws the pictures: the saved wallpaper's first, then the rest of the picker's folder.
    property var spans: ({})
    readonly property var layout: Span.layout(Displays.outputs, Shale.primaryOutput)
    readonly property bool multi: layout !== null
    // The saved wallpaper the shown span was made from: its transition plays the span in.
    property string spanBase: ""
    function baseOf(path) {
        return path.startsWith(spanDir) ? spanBase : path;
    }
    readonly property string spanDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/lattice/span/"
    readonly property string spansScript: Qt.resolvedUrl("../scripts/spans").toString().replace("file://", "")
    // Compared as text: a refresh of the same layout draws nothing.
    readonly property string spanKey: multi ? JSON.stringify([layout, Config.wallpaperFrames, Config.sideWallpaper]) : ""
    function spanCommand(target) {
        return [spansScript, spanDir, JSON.stringify(layout), JSON.stringify(Config.wallpaperFrames), Config.sideWallpaper, target];
    }
    property bool spanPending: false
    onSpanKeyChanged: span()
    function span() {
        if (!multi) {
            spans = {};
            return;
        }
        if (!path || !Config.ready)
            return;
        if (spanner.running) {
            spanPending = true;
            return;
        }
        spanner.names = layout.names;
        spanner.base = path;
        spanner.command = spanCommand(path);
        spanner.running = true;
    }
    function warmSpans() {
        if (!multi || !Config.wallpaperDirectory || warmer.running)
            return;
        warmer.key = spanKey + Config.wallpaperDirectory;
        warmer.command = ["nice", "-n", "19"].concat(spanCommand(Config.wallpaperDirectory));
        warmer.running = true;
    }
    Process {
        id: spanner
        property var names: []
        property string base: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const dir = text.trim();
                if (!dir || !root.multi) // the screens can go down to one meanwhile
                    return;
                const next = {};
                spanner.names.forEach((n, i) => next[n] = dir + "/wall-" + (i + 1) + ".png");
                root.spanBase = spanner.base;
                root.spans = next;
            }
        }
        onExited: {
            if (root.spanPending) {
                root.spanPending = false;
                root.span();
            } else {
                root.warmSpans();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text)
                console.warn(text)
        }
    }
    Process {
        id: warmer
        property string key: ""
        // The folder, the layout or the look changed during the run: do it again for the new one.
        onExited: if (root.multi && key !== root.spanKey + Config.wallpaperDirectory)
            root.warmSpans()
        stderr: StdioCollector {
            onStreamFinished: if (text)
                console.warn(text)
        }
    }
    Connections {
        target: Config
        function onWallpaperDirectoryChanged() {
            root.warmSpans();
        }
    }
    // New files in the folder get their picture when the picker opens.
    Connections {
        target: ShellState
        function onWallpapersChanged() {
            if (ShellState.wallpapers)
                root.warmSpans();
        }
    }
    onPathChanged: {
        span();
        extract();
    }
    onModeChanged: extract()
    // A pick made while gowall is still running would otherwise be dropped (setting
    // `running` on a running Process does nothing), leaving the colors one wallpaper behind.
    property bool pending: false
    function extract() {
        if (!path || !Config.ready)
            return;
        if (extractor.running) {
            pending = true;
            return;
        }
        extractor.command = ["sh", "-c", '"$1" apply --mode "$5" -- "$2" >/dev/null && { "$4"; "$6" >/dev/null 2>&1 & cat "$3"; }', "sh", gowall, path, gowallColors, ghosttyReload, mode, nvimReload];
        extractor.running = true;
    }
    property Connections ready: Connections {
        target: Config
        function onReadyChanged() {
            root.span();
            root.extract();
            root.warmMaps();
        }
    }
    // Flip maps for the "outline" transition (scripts/wallmap), cached by the
    // md5 of the image path. A missing map is built in the background, so the
    // next change to that wallpaper can use it.
    readonly property string wallmap: Qt.resolvedUrl("../scripts/wallmap").toString().replace("file://", "")
    readonly property string mapDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/wallmap/"
    property var mapQueue: []
    function mapUrl(path) {
        return "file://" + mapDir + Qt.md5(path) + ".png";
    }
    // `urgent`: the picker wants this map now, so it goes next in the queue.
    function ensureMap(path, urgent) {
        if (urgent && path && mapQueue[0] !== path) {
            const rest = mapQueue.filter(p => p !== path);
            mapQueue = rest.length ? [rest[0], path].concat(rest.slice(1)) : [path];
            // A folder warm-up takes minutes: stop it, and run it again after this map.
            // It skips the maps it already built, and each map is written whole or not at all.
            if (mapper.running && rest[0] === Config.wallpaperDirectory) {
                mapQueue = mapQueue.concat([rest[0]]);
                mapper.running = false;
                return;
            }
        } else if (path && mapQueue.indexOf(path) < 0) {
            mapQueue = mapQueue.concat([path]);
        }
        if (!mapper.running && mapQueue.length) {
            mapper.command = ["nice", "-n", "19", wallmap, mapQueue[0]];
            mapper.running = true;
        }
    }
    function warmMaps() {
        const outline = Config.wallpaperTransition.shader === "outline" || Object.keys(Config.wallpaperTransitions).some(k => Config.wallpaperTransitions[k].shader === "outline");
        if (outline && Config.wallpaperDirectory)
            ensureMap(Config.wallpaperDirectory);
    }
    Process {
        id: mapper
        onRunningChanged: {
            if (running)
                return;
            root.mapQueue = root.mapQueue.slice(1);
            root.ensureMap("");
        }
        stderr: StdioCollector {
            onStreamFinished: if (text)
                console.warn("wallmap:", text)
        }
    }
    Process {
        id: extractor
        onRunningChanged: {
            if (!running && root.pending) {
                root.pending = false;
                root.extract();
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const lead = root.leadFor(root.path);
                const seed = lead || root.pick(text);
                if (seed)
                    Store.seedColor = seed;
                const light = lead || root.pickLight(text);
                if (light)
                    Store.seedLight = light;
                const base = root.base(text);
                if (base)
                    Store.baseColor = base;
            }
        }
    }
}
