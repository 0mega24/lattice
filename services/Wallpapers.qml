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
    // With two or more screens on, one wallforge picture spans them all, in the colours of
    // the saved wallpaper: screen name -> file. Empty with one screen. Shale's primary shows
    // the saved wallpaper, which fades into the picture at `edges`. A new layout or new colours draw a new
    // picture in the same look (Span.look).
    property var spans: ({})
    readonly property var layoutSpecs: Shale.primaryOutput ? Span.monitors(Displays.outputs, Shale.primaryOutput) : null
    readonly property bool multi: layoutSpecs !== null
    readonly property var edges: Span.edges(Displays.outputs, Shale.primaryOutput)
    // The saved wallpaper the shown span was made from: its transition plays the span in.
    property string spanBase: ""
    function baseOf(path) {
        return path.startsWith(spanDir) ? spanBase : path;
    }
    property var candidates: []
    property var spanning: null
    property bool spanPending: false
    readonly property string spanDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/lattice/span/"
    onCandidatesChanged: span()
    onLayoutSpecsChanged: span()
    function span() {
        const m = layoutSpecs;
        const hex = Span.colours(candidates, 8);
        if (!m || !hex.length) {
            spans = {};
            spanning = null;
            return;
        }
        const key = m.names.join(" ") + m.specs.join(" ") + hex.join(" ");
        if (spanning && spanning.key === key)
            return;
        if (spanner.running) {
            spanPending = true;
            return;
        }
        const seed = String(Math.floor(Math.random() * 1000000));
        const dir = spanDir + Qt.md5(key + seed);
        spanning = {
            key,
            names: m.names,
            dir,
            base: path
        };
        // Written in a temporary folder, then moved: a folder that exists is complete.
        // The second run is for a wallforge without --gradient. Only the new picture and the
        // one before it are kept.
        spanner.command = ["sh", "-c", 'd=$1; c=$2; shift 2; r=${d%/*}; mkdir -p "$r" && t=$(mktemp -d "$d.XXXXXX") || exit 1; { wallforge --gradient radial --center "$c" "$@" -o "$t/wall.png" >/dev/null || wallforge "$@" -o "$t/wall.png" >/dev/null; } && mv "$t" "$d" || { rm -rf -- "$t"; exit 1; }; ls -1dt "$r"/*/ | tail -n +3 | while IFS= read -r old; do rm -rf -- "$old"; done', "sh", dir, m.center, "--sort", "--seed", seed].concat(Span.look(m.width, m.height), hex, ["-m"], m.specs);
        spanner.running = true;
    }
    Process {
        id: spanner
        onExited: code => {
            const done = root.spanning;
            if (code === 0 && done) { // null: the screens went down to one meanwhile
                const next = {};
                done.names.forEach((n, i) => next[n] = done.dir + "/wall-" + (i + 1) + ".png");
                root.spanBase = done.base;
                root.spans = next;
            } else {
                root.spanning = null; // try again on the next change
            }
            if (root.spanPending) {
                root.spanPending = false;
                root.span();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text)
                console.warn("wallforge:", text)
        }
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
        extractor.command = ["sh", "-c", '"$1" apply --mode "$5" -- "$2" >/dev/null && { "$4"; "$6" >/dev/null 2>&1 & cat "$3"; }', "sh", gowall, path, gowallColors, ghosttyReload, mode, nvimReload];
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
                try {
                    root.candidates = JSON.parse(text).candidates || [];
                } catch (e) {}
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
