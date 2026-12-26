pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config
import qs.theme
import "../components/picture.js" as Picture
import "../components/span.js" as Span

Singleton {
    id: root
    readonly property string path: clip ? "" : Config.wallpaper

    // A video is a wallpaper by its first frame: everything else (colors, layers, transitions, the lock) works with that picture, and
    // components/WallpaperVideo.qml plays over it. The video of a picture is the one beside it with the same name (city.jpg, city.mp4).
    // One without a picture gets it in `stills`: clip.mp4.png, next to a link clip.mp4 to the video.
    readonly property string stills: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/lattice/stills/"
    readonly property var videoKinds: ["mp4", "webm", "mkv", "mov"]
    function isVideo(path) {
        return videoKinds.includes(path.split(".").pop().toLowerCase());
    }
    function stillOf(video) {
        return stills + video.split("/").pop() + ".png";
    }
    // The setting names a video: its picture takes its place there.
    readonly property string clip: Config.ready && isVideo(Config.wallpaper) ? Config.wallpaper : ""
    onClipChanged: useStill()
    function useStill() {
        if (clip && made.includes(clip))
            Config.wallpaper = stillOf(clip);
        else if (clip)
            makeStills([clip]);
    }
    // The videos whose picture is there, and all that were asked for: one that cannot be read is not tried again.
    property var made: []
    property var tried: []
    property var stillQueue: []
    function makeStills(videos) {
        const fresh = videos.filter(v => !tried.includes(v));
        tried = tried.concat(fresh);
        stillQueue = stillQueue.concat(fresh);
        if (!stiller.running && stillQueue.length) {
            stiller.asked = stillQueue;
            stillQueue = [];
            stiller.running = true;
        }
    }
    Process {
        id: stiller
        property var asked: []
        // A video without a color matrix in it has the usual one of its size, as players take it.
        command: ["sh", "-c", `mkdir -p "$1" && cd "$1" && shift || exit 1
            for v; do
                n=\${v##*/}
                [ -e "$n.png" ] && [ "$(readlink "$n")" = "$v" ] && echo "$v" && continue
                case $(ffprobe -v error -select_streams v:0 -show_entries stream=height,color_space -of csv=p=0 "$v") in
                    *bt*|*smpte*) m=auto ;; [1-6]??,*|??,*) m=bt601 ;; *) m=bt709 ;;
                esac
                nice ffmpeg -nostdin -v error -y -i "$v" -frames:v 1 -vf "scale=in_color_matrix=$m" "$n.part.png" && mv "$n.part.png" "$n.png" && ln -sfn "$v" "$n" && echo "$v"
            done`, "sh", root.stills].concat(asked)
        stderr: StdioCollector {
            onStreamFinished: if (text)
                console.warn("wallpaper video:", text)
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.made = root.made.concat(text.split("\n").filter(v => v));
                root.useStill();
            }
        }
        onExited: Qt.callLater(root.makeStills, [])
    }
    // The video of the picture at rest, or "".
    property string video: ""
    readonly property bool videoOn: video !== "" && !Motion.reduced && (Config.wallpaperVideo === "always" || Config.wallpaperVideo === "plugged" && !UPower.onBattery)
    onShownChanged: {
        video = "";
        finder.running = false;
        // Here and not bound: a binding can come after this start.
        finder.command = ["sh", "-c", 'for f; do [ -f "$f" ] && { echo "$f"; break; }; done', "sh"].concat(videosFor(shown));
        finder.running = shown !== "";
    }
    Process {
        id: finder
        stdout: StdioCollector {
            onStreamFinished: root.video = text.trim()
        }
    }
    function videosFor(picture) {
        const stem = picture.replace(/\.[^./]+$/, "");
        return (isVideo(stem) ? [stem] : []).concat(videoKinds.map(k => stem + "." + k));
    }
    // A transition for the next change only (IPC `wallpaper PATH SHADER`).
    property string once: ""
    // The saved frame of a wallpaper, by full path or file name, or null for a centered crop.
    function frameFor(path) {
        const all = Config.wallpaperFrames;
        return all[path] ?? all[path.split("/").pop()] ?? null;
    }
    // The frame as it is drawn: a new one of the wallpaper in use is reached in one move, not at once.
    function viewFor(path) {
        const f = frameFor(path);
        if (path !== moving || glided === 1)
            return f;
        const a = leaves, b = whole(f), mix = (from, to) => from + (to - from) * glided;
        // The size of the part, not the zoom, goes evenly, so its edges move in straight lines.
        return {
            x: mix(a.x, b.x),
            y: mix(a.y, b.y),
            zoom: 1 / mix(1 / a.zoom, 1 / b.zoom)
        };
    }
    function whole(f) {
        return {
            x: f?.x ?? 0.5,
            y: f?.y ?? 0.5,
            zoom: f?.zoom ?? 1
        };
    }
    property string moving: ""
    property var leaves: null
    property real glided: 1
    // What is in place: the wallpaper and its saved frame.
    property var placed: null
    readonly property string place: Config.ready && path ? JSON.stringify([path, whole(frameFor(path))]) : ""
    onPlaceChanged: {
        const next = place ? JSON.parse(place) : null;
        if (next && placed && next[0] === placed[0]) {
            // From where it is now, also in the middle of a move.
            const f = placed[1], g = glided, a = leaves;
            leaves = moving === path && g < 1 ? {
                x: a.x + (f.x - a.x) * g,
                y: a.y + (f.y - a.y) * g,
                zoom: 1 / (1 / a.zoom + (1 / f.zoom - 1 / a.zoom) * g)
            } : f;
            moving = path;
            glided = 0;
            glide.restart();
        }
        placed = next;
    }
    NumberAnimation {
        id: glide
        target: root
        property: "glided"
        from: 0
        to: 1
        duration: Motion.reduced ? 0 : Motion.at(Config.wallpaperGlide)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.standard
    }
    // gowall turns the wallpaper into colors: it rewrites Ghostty's palette (reloaded over
    // D-Bus by the gowall helper) and writes its base tone, which the layers take.
    // The terminal follows the shell's light/dark mode (gowall's own "auto" would follow the
    // desktop portal instead). One config ($HOME/.config/gowall) serves both modes.
    // gowall also writes Neovim's "gowall" colorscheme, reloaded in running instances.
    readonly property string gowall: "gowall" // from PATH: the AUR package on Artix, the gowall flake on NixOS
    readonly property string mode: Config.mode
    // Must match the quickshell template's target (gowall targets allow only $HOME there).
    readonly property string gowallColors: Quickshell.env("HOME") + "/.local/state/gowall/quickshell.json"

    // A color chosen in the picker leads the palette in place of the first one of the picture ("" for
    // the first again). Kept by file name, like the frames.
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
            Store.seedColor = hex;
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
    // With two or more screens on, the side screens follow the primary's wallpaper in the look
    // Config.sideWallpaper. Some looks need a drawn picture: screen name -> file, empty with one
    // screen. the spans helper draws them: the saved wallpaper's first, then the rest of the
    // picker's folder.
    property var spans: ({})
    // Drawn pictures of the folder for `spanKey`: wallpaper -> folder of its files. A side screen
    // then has its picture at once, without a run of the script.
    property var drawn: ({})
    readonly property var layout: Span.layout(Displays.outputs, Shale.primaryScreen)
    readonly property bool multi: layout !== null
    // The saved wallpaper the shown span was made from: its transition plays the span in.
    property string spanBase: ""
    function baseOf(path) {
        return path.startsWith(spanDir) ? spanBase : path;
    }
    readonly property string spanDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/lattice/span/"
    // The look to draw, or "" when every screen shows the wallpaper itself.
    readonly property string spanLook: {
        if (!multi || Config.sideWallpaper === "same")
            return "";
        if (Config.sideWallpaper !== "place")
            return Config.sideWallpaper;
        return layout.screens.some((s, i) => Span.beside(layout, i)) ? "horizon" : "";
    }
    // Compared as text: a refresh of the same layout draws nothing.
    readonly property string spanKey: spanLook ? JSON.stringify([layout, Config.wallpaperFrames, spanLook]) : ""
    // The picture of a side screen: the wallpaper itself or its drawn one, "" while there is none.
    function sidePicture(name) {
        const i = layout ? layout.names.indexOf(name) : -1;
        if (i < 0)
            return "";
        const whole = Config.sideWallpaper === "same" || Config.sideWallpaper === "place" && !Span.beside(layout, i);
        return whole ? (Config.ready ? path : "") : spans[name] ?? "";
    }

    // A new wallpaper crosses the screens as one movement on one clock. The primary plays its own
    // transition from 0 and waits for nothing. The others start at `lead` of the whole change, when
    // the primary's front nears its edge; one whose picture is late keeps the old one, then fades.
    readonly property bool crossing: multi && Config.wallpaperCrossing !== "separate"
    readonly property bool together: Config.wallpaperCrossing === "together" || Config.wallpaperCrossing === "match" && Config.sideWallpaper === "same"
    readonly property real primaryPart: 0.68
    readonly property real lead: 0.42
    readonly property real grace: 0.08 // a side screen this far behind still joins
    // The primary's transition plays: the desktop's clock and readout step out.
    property bool changing: false
    // The picture at rest on the primary, and the one the clock runs for.
    property string shown: ""
    property string target: ""
    // How the primary plays it: shader, duration, dir, origin, softness, push, seed.
    property var played: ({})
    property real clock: 0 // 0 to 1 over the whole change
    readonly property bool crossingNow: change.running
    // The primary has not started on the saved wallpaper yet.
    readonly property bool due: crossing && path !== "" && shown !== path && !(change.running && target === path)
    // The progress of a side screen.
    readonly property real sideProgress: together ? clock : Math.max(0, (clock - lead) / (1 - lead))
    readonly property bool joinable: due || change.running && target === path && sideProgress <= grace
    signal started
    signal crossed
    function begin(how) {
        target = path;
        played = how;
        change.duration = together ? how.duration : how.duration / primaryPart;
        change.restart();
        started();
    }
    // When the other screens play, from the start of the primary's transition: start and duration in ms. Null: at the same time.
    function othersPlay(duration) {
        const whole = duration / primaryPart;
        return crossing && !together ? [whole * lead, whole * (1 - lead)] : null;
    }
    function crossingFor(name) {
        if (Config.wallpaperCrossing !== "match")
            return Config.wallpaperCrossing;
        const i = layout.names.indexOf(name);
        if (Config.sideWallpaper === "place")
            return i >= 0 && Span.beside(layout, i) ? "stretch" : "fade";
        return ({
                horizon: "stretch",
                facets: "shards",
                mist: "wave",
                same: "together"
            })[Config.sideWallpaper] ?? "fade";
    }
    NumberAnimation {
        id: change
        target: root
        property: "clock"
        from: 0
        to: 1
        onFinished: root.crossed()
    }
    function spanCommand(target) {
        return [Config.ctl, "run", "spans", spanDir, JSON.stringify(layout), JSON.stringify(Config.wallpaperFrames), spanLook, target];
    }
    property bool spanPending: false
    onSpanKeyChanged: {
        drawn = {};
        span();
    }
    function useSpan(base, names, dir) {
        const next = {};
        names.forEach((n, i) => next[n] = dir + "/wall-" + (i + 1) + ".png");
        spanBase = base;
        spans = next;
    }
    function span() {
        if (!spanLook) {
            spans = {};
            return;
        }
        if (!path || !Config.ready)
            return;
        // The script still runs: the file can have changed since.
        if (drawn[path])
            useSpan(path, layout.names, drawn[path]);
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
        if (!spanLook || !Config.wallpaperDirectory || warmer.running)
            return;
        warmer.key = spanKey + Config.wallpaperDirectory;
        warmer.run = ["nice", "-n", "19"].concat(spanCommand(Config.wallpaperDirectory));
        warmer.running = true;
    }
    Process {
        id: spanner
        property var names: []
        property string base: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const dir = text.trim();
                // The screens, the look or the wallpaper can change meanwhile.
                if (dir && root.spanLook && spanner.base === root.path)
                    root.useSpan(spanner.base, spanner.names, dir);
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
    Child {
        id: warmer
        property string key: ""
        // The folder, the layout or the look changed during the run: do it again for the new one.
        onExited: if (root.spanLook && key !== root.spanKey + Config.wallpaperDirectory)
            root.warmSpans()
        stdout: SplitParser {
            onRead: line => {
                const [image, dir] = line.split("\t");
                if (dir && warmer.key === root.spanKey + Config.wallpaperDirectory)
                    root.drawn[image] = dir;
            }
        }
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
        extractor.command = [Config.ctl, "run", "gowall", gowall, path, mode, gowallColors];
        extractor.running = true;
        if (!leadFor(path))
            counter.count();
    }
    // The small pictures of the picker, with what their colors are.
    readonly property string thumbDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/lattice/slats"
    // A line of the thumbs helper: { path, w, h, family, leads }, or null.
    function facts(line) {
        const [size, colors, path] = line.split("\t");
        if (!path)
            return null;
        const [w, h] = size.split(" ").map(Number);
        const counted = colors.split(" ").map(c => ({
                    count: parseInt(c),
                    hex: c.slice(c.indexOf("#"))
                }));
        return {
            path,
            w,
            h,
            family: Picture.family(counted),
            leads: Picture.leads(counted)
        };
    }
    // The accent of a wallpaper without a chosen color is the first square of its card in the picker.
    Process {
        id: counter
        function count() {
            // One for another picture still runs: this one follows it.
            if (running)
                return;
            command = [Config.ctl, "run", "thumbs", root.thumbDir, root.path];
            running = true;
        }
        stdout: SplitParser {
            onRead: line => {
                const f = root.facts(line);
                if (f?.path === root.path && !root.leadFor(f.path) && f.leads.length)
                    Store.seedColor = f.leads[0];
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text)
                console.warn(text)
        }
        onExited: if (command[4] !== root.path && !root.leadFor(root.path))
            Qt.callLater(count)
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
    readonly property string mapDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/wallmap/3/"
    property var mapQueue: []
    // A map was built, or the picture has no clear subject.
    signal mapReady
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
            mapper.run = ["nice", "-n", "19", wallmap, mapQueue[0]];
            mapper.running = true;
        }
    }
    function warmMaps() {
        const outline = Config.wallpaperTransition.shader === "outline" || Object.keys(Config.wallpaperTransitions).some(k => Config.wallpaperTransitions[k].shader === "outline");
        if (outline && Config.wallpaperDirectory)
            ensureMap(Config.wallpaperDirectory);
    }
    Child {
        id: mapper
        onRunningChanged: {
            if (running)
                return;
            root.mapQueue = root.mapQueue.slice(1);
            root.ensureMap("");
            root.mapReady();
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
                if (lead)
                    Store.seedColor = lead;
                const base = root.base(text);
                if (base)
                    Store.baseColor = base;
            }
        }
    }
}
