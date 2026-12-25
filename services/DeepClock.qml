pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme
import "../components/frame.js" as Frame
import "../components/place.js" as Place

// The big clock behind the wallpaper's subject, or behind what is nearer than a step in its depth, on the primary. Both
// come from the maps of scripts/wallmap, so any wallpaper with a clear one gets it, whatever its transition is. The place
// is worked out for each picture, or it is the one in Config.clockPlaces: { x, y, size, layer, outline, feather, style } by
// file name, where x and y are the middle and size the height of the digits, as parts of the screen.
Singleton {
    id: root
    readonly property var screen: Widgets.screens[0] ?? null
    readonly property string picture: Wallpapers.shown
    readonly property string name: picture.split("/").pop()
    readonly property var own: Config.clockPlaces[name] ?? {}
    // auto: behind the subject, or the layer with room. near, middle, far: behind that one. front: over all of it. off: only
    // the small clock.
    readonly property var names: ["near", "middle", "far"]
    readonly property string layer: ["front", "off"].includes(own.layer) || cuts[own.layer] ? own.layer : "auto"

    // How far the subject's outline is moved out, in pixels.
    readonly property real outline: own.outline ?? Config.clockOutline
    // How far inwards its edge is soft, and whether line art covers with its body or only with its lines.
    readonly property real feather: own.feather ?? Config.subjectFeather
    readonly property string style: own.style ?? Config.subjectStyle
    // What covers, as small pictures { w, h, on }: `subject`, its `lines`, and the layers in depth; for the picture `of`.
    property var read: ({})
    property string of: ""
    readonly property var cuts: of === picture ? read : {}
    readonly property string behind: names.includes(layer) ? layer : cuts.subject ? "subject" : names.slice().reverse().find(n => places[n]) ?? names.slice().reverse().find(n => cuts[n]) ?? ""
    readonly property bool hasMap: behind !== ""
    readonly property string map: mapOf(behind)
    // The map for something that is behind `name`: the clock's own when the picture has no such layer.
    function mapOf(name) {
        const cut = cuts[name] ? name : behind;
        return !cut ? "" : Wallpapers.mapUrl(picture).replace(/png$/, cut === "subject" ? "png" : cut + ".png");
    }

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

    // Where it fits behind each of them, or null.
    readonly property var places: {
        const all = {};
        for (const name in cuts)
            all[name] = screen ? fit(cuts[name]) : null;
        return all;
    }
    function fit(small) {
        return Place.best(gridOn(small, screen), aspect, screen.width / screen.height, Config.clockCover, Config.clockSize);
    }
    // A screen shows this picture, so what is on it can go behind its layers.
    function shownOn(name) {
        return Shale.isPrimary(name) || Wallpapers.sidePicture(name) === picture;
    }
    // By layer: how much of a box, in parts of the screen, it covers there. Worked out once for each picture, frame and size of a screen.
    readonly property var known: ({})
    function covers(screen) {
        const key = [picture, of, fresh, screen.width, screen.height, JSON.stringify(Wallpapers.frameFor(picture))].join(" ");
        if (known[screen.name]?.key !== key) {
            const all = {};
            for (const name of ["subject"].concat(names).filter(n => cuts[n]))
                all[name] = Place.shares(gridOn(cuts[name], screen));
            known[screen.name] = {
                key,
                all
            };
        }
        return known[screen.name].all;
    }
    // What a screen shows of a small picture, as 96 cells from left to right.
    function gridOn(small, screen) {
        const w = 96, h = Math.max(1, Math.round(w * screen.height / screen.width));
        const c = Frame.crop(small.w, small.h, screen.width, screen.height, Wallpapers.frameFor(picture));
        const on = [];
        for (let y = 0; y < h; y++)
            for (let x = 0; x < w; x++)
                on.push(small.on[Math.min(small.h - 1, Math.floor((c[1] + (y + 0.5) / h * c[3]) * small.h)) * small.w + Math.min(small.w - 1, Math.floor((c[0] + (x + 0.5) / w * c[2]) * small.w))]);
        return {
            w,
            h,
            on
        };
    }
    readonly property var found: places[behind === "subject" && style === "lines" ? "lines" : behind] ?? null
    readonly property var place: ({
            x: own.x ?? found?.x ?? 0.5,
            y: own.y ?? found?.y ?? 0.3,
            size: own.size ?? found?.size ?? Config.clockSize
        })
    readonly property bool masked: layer !== "front" && layer !== "off" && hasMap
    readonly property bool wanted: Config.deepClock && screen !== null && Widgets.list.some(w => w.item === "clock" && Widgets.screenFor(w.screen)?.name === screen.name)
    readonly property bool on: wanted && (layer === "front" || masked && (found !== null || own.x !== undefined))
    // The lock screen and the load graph use the subject without the clock.
    readonly property bool needed: wanted || !["off", "front"].includes(Config.loadLayer) || Config.lockBackdrop === "wallpaper" || Config.widgetDepth !== "front" || Widgets.list.some(w => w.layer) || Config.wallpaperEffect !== "off" || Object.keys(Config.wallpaperEffects).length > 0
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
    // What this picture offers, in the order of the key.
    readonly property var choices: ["auto"].concat(names.filter(n => cuts[n]), ["front", "off"])
    function cycle() {
        set({
            layer: choices[(choices.indexOf(layer) + 1) % choices.length]
        });
    }
    // Back to the place the shell finds.
    function reset() {
        const all = Object.assign({}, Config.clockPlaces);
        delete all[name];
        Config.clockPlaces = all;
    }

    onPictureChanged: load()
    onNeededChanged: load()
    function load() {
        if (!needed || !picture || of === picture)
            return;
        reader.running = false;
        reader.path = picture;
        reader.running = true;
    }
    // The masks of this picture were changed by hand: its maps are made and read again. `fresh` goes behind their address, or Qt shows the
    // ones that it has.
    property string fresh: ""
    property bool again: false
    function redo() {
        again = true;
        Wallpapers.ensureMap(picture, true);
    }
    Connections {
        target: Wallpapers
        function onMapReady() {
            if (root.again && !Wallpapers.mapQueue.includes(root.picture)) {
                root.again = false;
                root.fresh = "#" + Date.now();
                root.of = "";
            }
            root.load();
        }
    }
    // Each file small: in the distance channel of a map what covers is under the middle value, in a cut above it.
    Process {
        id: reader
        property string path: ""
        // One try to build a missing map for each picture.
        property string asked: ""
        command: ["sh", "-c", `small() { [ ! -e "$2" ] || { echo "$1"; magick "$2" -channel "$3" -separate +channel -resize 192x192 -depth 8 -compress none pgm:-; }; }
            small subject "$1.png" B; small lines "$1.cut.png" G
            for n in near middle far; do small $n "$1.$n.png" B; done
            [ ! -e "$1.none" ] || echo none`, "sh", Wallpapers.mapUrl(path).replace(/^file:\/\/|\.png$/g, "")]
        stdout: StdioCollector {
            onStreamFinished: {
                const all = {}, parts = text.split(/^([a-z]+)$/m);
                for (let i = 1; i < parts.length; i += 2) {
                    const n = parts[i + 1].trim().split(/\s+/), lines = parts[i] === "lines";
                    if (n[0] === "P2")
                        all[parts[i]] = {
                            w: Number(n[1]),
                            h: Number(n[2]),
                            on: n.slice(4).map(v => v < 128 === lines ? 0 : 1)
                        };
                }
                if (parts.length > 1) {
                    root.read = all;
                    root.of = reader.path;
                } else if (reader.asked !== reader.path) {
                    reader.asked = reader.path;
                    Wallpapers.ensureMap(reader.path, true);
                }
            }
        }
    }
}
