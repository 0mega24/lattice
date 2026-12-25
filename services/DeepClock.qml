pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme
import "../components/frame.js" as Frame
import "../components/place.js" as Place

// The big clock behind the wallpaper's subject, on the primary. The subject comes from the map of
// scripts/wallmap, so any wallpaper with a clear one gets it, whatever its transition is. The place
// is worked out for each picture, or it is the one in Config.clockPlaces: { x, y, size, layer, outline, feather, style } by
// file name, where x and y are the middle and size the height of the digits, as parts of the screen.
Singleton {
    id: root
    readonly property var screen: Widgets.screens[0] ?? null
    readonly property string picture: Wallpapers.shown
    readonly property string name: picture.split("/").pop()
    readonly property var own: Config.clockPlaces[name] ?? {}
    // auto: behind the subject. front: over all of it. off: only the small clock.
    readonly property string layer: ["auto", "front", "off"].includes(own.layer) ? own.layer : "auto"

    // How far the subject's outline is moved out, in pixels.
    readonly property real outline: own.outline ?? Config.clockOutline
    // How far inwards its edge is soft, and whether line art covers with its body or only with its lines.
    readonly property real feather: own.feather ?? Config.subjectFeather
    readonly property string style: own.style ?? Config.subjectStyle
    // The map as a small picture, { w, h, on }, for the picture `of`; null without a subject.
    property var small: null
    property string of: ""
    readonly property bool hasMap: small !== null && of === picture
    onStyleChanged: read()
    readonly property string map: hasMap ? Wallpapers.mapUrl(picture) : ""

    // The width of the time against the height of its digits, and that height against the font size.
    readonly property real cap: digits.tightBoundingRect.height / 100
    readonly property real aspect: metrics.advanceWidth / Math.max(1, digits.tightBoundingRect.height)
    readonly property string text: Qt.formatTime(Clock.date, Config.use24Hour ? "HH:mm" : "h:mm ap").split(" ")[0]
    readonly property font face: ({
            family: Theme.faces.clock.family,
            weight: Theme.faces.clock.weight,
            variableAxes: Theme.faces.clock.axes,
            features: Theme.faces.clock.features,
            letterSpacing: 100 * Config.clockSpacing,
            pixelSize: 100
        })
    TextMetrics {
        id: metrics
        font: root.face
        text: "00:00"
    }
    TextMetrics {
        id: digits
        font: root.face
        text: "0"
    }

    readonly property var found: {
        if (!hasMap || !screen)
            return null;
        const w = 96, h = Math.max(1, Math.round(w * screen.height / screen.width));
        const c = Frame.crop(small.w, small.h, screen.width, screen.height, Wallpapers.frameFor(picture));
        const on = [];
        for (let y = 0; y < h; y++)
            for (let x = 0; x < w; x++)
                on.push(small.on[Math.min(small.h - 1, Math.floor((c[1] + (y + 0.5) / h * c[3]) * small.h)) * small.w + Math.min(small.w - 1, Math.floor((c[0] + (x + 0.5) / w * c[2]) * small.w))]);
        return Place.best({
            w,
            h,
            on
        }, aspect, screen.width / screen.height, Config.clockCover, Config.clockSize);
    }
    readonly property var place: ({
            x: own.x ?? found?.x ?? 0.5,
            y: own.y ?? found?.y ?? 0.3,
            size: own.size ?? found?.size ?? Config.clockSize
        })
    readonly property bool masked: layer === "auto" && hasMap
    readonly property bool wanted: Config.deepClock && screen !== null && Widgets.list.some(w => w.item === "clock" && Widgets.screenFor(w.screen)?.name === screen.name)
    readonly property bool on: wanted && (layer === "front" || masked && (found !== null || own.x !== undefined))
    // The lock screen and the load graph use the subject without the clock.
    readonly property bool needed: wanted || Config.loadLayer === "behind" || Config.lockBackdrop === "wallpaper"
    // What the edit bar says about this picture.
    readonly property string why: layer === "off" ? Tr.t("clock.off") : layer === "front" ? Tr.t("clock.front") : !hasMap ? Tr.t("clock.noSubject") : on ? Tr.t("clock.behind") : Tr.t("clock.noRoom")

    // The digits' box on the screen, moved by a number of pixels.
    function rect(dx, dy) {
        if (!screen)
            return Qt.rect(0, 0, 0, 0);
        const h = place.size * screen.height, w = h * aspect;
        return Qt.rect(place.x * screen.width - w / 2 + (dx ?? 0), place.y * screen.height - h / 2 + (dy ?? 0), w, h);
    }
    function set(change) {
        const all = Object.assign({}, Config.clockPlaces), round = v => Math.round(v * 1000) / 1000;
        const next = Object.assign({}, own, change);
        for (const k of ["x", "y", "size"])
            if (next[k] !== undefined)
                next[k] = round(next[k]);
        if (next.layer === "auto")
            delete next.layer;
        delete all[name];
        if (Object.keys(next).length)
            all[name] = next;
        Config.clockPlaces = all;
    }
    function move(dx, dy) {
        const within = v => Math.max(0.05, Math.min(0.95, v));
        set({
            x: within(place.x + dx / screen.width),
            y: within(place.y + dy / screen.height)
        });
    }
    function grow(by) {
        set({
            x: place.x,
            y: place.y,
            size: Math.max(0.06, Math.min(0.6, place.size * by))
        });
    }
    // The map holds the distance to the outline this far.
    function widen(by) {
        set({
            outline: Math.max(-12, Math.min(20, outline + by))
        });
    }
    function cycle() {
        set({
            layer: ({
                    auto: "front",
                    front: "off",
                    off: "auto"
                })[layer]
        });
    }
    // Back to the place the shell finds.
    function reset() {
        const all = Object.assign({}, Config.clockPlaces);
        delete all[name];
        Config.clockPlaces = all;
    }

    onPictureChanged: read()
    onNeededChanged: read()
    function read() {
        if (!needed || !picture || of === picture && small?.style === style)
            return;
        reader.running = false;
        reader.path = picture;
        reader.style = style;
        reader.running = true;
    }
    Connections {
        target: Wallpapers
        function onMapReady() {
            root.read();
        }
    }
    // Small: the distance channel of the map, where the subject is under the middle value, or what covers of line art.
    Process {
        id: reader
        property string path: ""
        property string style: ""
        readonly property bool lines: style === "lines"
        // One try to build a missing map for each picture.
        property string asked: ""
        command: ["magick", Wallpapers.mapUrl(path).replace("file://", "").replace(/png$/, lines ? "cut.png" : "png"), "-channel", lines ? "G" : "B", "-separate", "+channel", "-resize", "192x192", "-depth", "8", "-compress", "none", "pgm:-"]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = text.trim().split(/\s+/);
                if (n[0] === "P2") {
                    root.small = {
                        w: Number(n[1]),
                        h: Number(n[2]),
                        on: n.slice(4).map(v => v < 128 === reader.lines ? 0 : 1),
                        style: reader.style
                    };
                    root.of = reader.path;
                } else if (reader.asked !== reader.path) {
                    reader.asked = reader.path;
                    Wallpapers.ensureMap(reader.path, true);
                }
            }
        }
    }
}
