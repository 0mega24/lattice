pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root
    readonly property string path: Config.wallpaper
    // A transition for the next change only (IPC `wallpaper PATH SHADER`).
    property string once: ""
    // The wallpaper the picker is browsing: drawn over the real one, with no
    // recolour, until it is applied or the picker closes.
    property string preview: ""
    // gowall turns the wallpaper into colors: it rewrites Ghostty's palette (reloaded over
    // D-Bus by scripts/ghostty-reload) and writes its candidate colors for the seed below.
    // The terminal follows the shell's light/dark mode (gowall's own "auto" would pick by
    // the image's brightness). Light mode has its own config: gowall has no per-mode keys,
    // and its light white slots need overriding to stay readable.
    readonly property string ghosttyReload: Qt.resolvedUrl("../scripts/ghostty-reload").toString().replace("file://", "")
    // gowall also writes Neovim's "gowall" colorscheme; this reloads it in running instances.
    readonly property string nvimReload: Qt.resolvedUrl("../scripts/nvim-reload").toString().replace("file://", "")
    readonly property string gowall: Quickshell.env("HOME") + "/.local/bin/gowall2"
    readonly property string mode: Config.mode
    readonly property string gowallDir: Quickshell.env("HOME") + "/.config/gowall2/"
    readonly property string gowallColors: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/gowall/quickshell.json"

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
    onPathChanged: extract()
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
        // Chosen here, not in a binding: onModeChanged can run before a binding on `mode`
        // has updated, which would run the light mode with the dark config.
        const config = gowallDir + (mode === "light" ? "config-light.toml" : "config.toml");
        extractor.command = ["sh", "-c", 'GOWALL_CONFIG="$1" "$2" apply --mode "$6" -- "$3" >/dev/null && { "$5"; "$7" >/dev/null 2>&1 & cat "$4"; }', "sh", config, gowall, path, gowallColors, ghosttyReload, mode, nvimReload];
        extractor.running = true;
    }
    property Connections ready: Connections {
        target: Config
        function onReadyChanged() {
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
    function ensureMap(path) {
        if (path && mapQueue.indexOf(path) < 0)
            mapQueue = mapQueue.concat([path]);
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
                const seed = root.pick(text);
                if (seed)
                    Store.seedColor = seed;
                const light = root.pickLight(text);
                if (light)
                    Store.seedLight = light;
                const base = root.base(text);
                if (base)
                    Store.baseColor = base;
            }
        }
    }
}
