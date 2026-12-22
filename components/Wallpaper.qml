pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import "frame.js" as Frame

Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "quickshell-wallpaper"
        color: Colors.ground
        // Empty until settings.json loads, so the built-in default never shows.
        // The picker's preview plays like a real change, with its transition;
        // applying it then changes nothing on screen.
        // On a spanned screen, neither the picker preview nor the saved wallpaper shows: the
        // screen keeps its picture until the new span is ready, then plays straight to it.
        readonly property string source: Wallpapers.multi && !Shale.isPrimary(screen.name) ? (Wallpapers.spans[screen.name] ? "file://" + Wallpapers.spans[screen.name] : "") : Wallpapers.preview ? "file://" + Wallpapers.preview : Config.ready && Config.wallpaper ? "file://" + Config.wallpaper : ""
        // Two image slots: `front` is on screen, the other loads the next
        // wallpaper. A shader transition, chosen per wallpaper, then switches
        // to it. Picks made mid-transition wait for it to finish, then jump
        // straight to the latest one.
        property Image front: a
        readonly property Image back: front === a ? b : a
        onSourceChanged: {
            // A missing map may have been built since: try it again for this change only.
            if (mapImg.status === Image.Error)
                mapImg.source = "";
            sync();
        }
        Component.onCompleted: sync()
        function sync() {
            if (!source || sweep.running || front.source.toString() === source)
                return;
            // The first wallpaper appears without a transition.
            if (front.source.toString() === "") {
                front.source = source;
                return;
            }
            if (back.source.toString() !== source)
                back.source = source;
            loadMap(source);
            // A cached image can already be Ready, which emits no statusChanged.
            if (back.status === Image.Ready && mapImg.status !== Image.Loading)
                reveal(back);
        }
        // The "outline" shader needs the incoming wallpaper's flip map.
        function loadMap(url) {
            const want = transitionFor(url).shader === "outline" ? Wallpapers.mapUrl(url.toString().replace("file://", "")) : "";
            if (mapImg.source.toString() === want)
                return;
            mapImg.source = "";
            mapImg.source = want;
        }
        Layer {
            id: a
            onStatusChanged: if (status === Image.Ready)
                win.sync()
        }
        Layer {
            id: b
            onStatusChanged: if (status === Image.Ready)
                win.sync()
        }
        // Loaded at full size: the shader crops it like the wallpaper.
        Image {
            id: mapImg
            asynchronous: true
            cache: false
            visible: false
            onStatusChanged: if (status === Image.Ready || status === Image.Error)
                win.sync()
        }
        readonly property var directions: ({
                "left": [-1, 0],
                "right": [1, 0],
                "up": [0, -1],
                "down": [0, 1],
                "up-left": [-1, -1],
                "up-right": [1, -1],
                "down-left": [-1, 1],
                "down-right": [1, 1]
            })
        // Settings for the incoming wallpaper: its own entry by full path or
        // file name, over the default.
        function transitionFor(url) {
            const path = Wallpapers.baseOf(url.toString().replace("file://", ""));
            const own = Config.wallpaperTransitions[path] || Config.wallpaperTransitions[path.split("/").pop()] || {};
            const t = Object.assign({
                shader: "liquid",
                duration: 1800,
                softness: 0.15,
                push: 0
            }, Config.wallpaperTransition, own, Wallpapers.once ? {
                shader: Wallpapers.once
            } : {});
            // A span has no subject for the outline map.
            if (path !== url.toString().replace("file://", "") && t.shader === "outline")
                t.shader = t.fallback || "liquid";
            return t;
        }
        // Unit travel direction in screen space (y down), or (0, 0) if unset.
        function directionVector(direction) {
            let v = [0, 0];
            if (typeof direction === "number") {
                const r = direction * Math.PI / 180;
                v = [Math.cos(r), -Math.sin(r)];
            } else if (direction === "random") {
                const names = Object.keys(directions);
                v = directions[names[Math.floor(Math.random() * names.length)]];
            } else if (directions[direction]) {
                v = directions[direction];
            }
            const len = Math.hypot(v[0], v[1]);
            return len > 0 ? Qt.vector2d(v[0] / len, v[1] / len) : Qt.vector2d(0, 0);
        }
        // The part of an image the screen shows, at the wallpaper's saved frame, as
        // offset and scale in texture coordinates. A shader gets the whole texture.
        // The map has its own size but the frame of the wallpaper it belongs to: `path`.
        function crop(image, path) {
            const c = Frame.crop(image.implicitWidth, image.implicitHeight, win.width, win.height, Wallpapers.frameFor(path ?? image.source.toString().replace("file://", "")));
            return Qt.vector4d(c[0], c[1], c[2], c[3]);
        }
        function reveal(next) {
            const t = transitionFor(next.source);
            if (t.shader === "outline") {
                if (mapImg.status === Image.Ready) {
                    ripple.mapCrop = crop(mapImg, next.source.toString().replace("file://", ""));
                    ripple.mapScale = win.width / Math.max(1, mapImg.implicitWidth * ripple.mapCrop.z);
                } else {
                    // No map yet, or no clear subject: build it for next time.
                    Wallpapers.ensureMap(next.source.toString().replace("file://", ""));
                    t.shader = t.fallback || "liquid";
                    t.duration = t.fallbackDuration || 1800;
                }
            }
            const dir = directionVector(t.direction);
            const edge = Math.max(Math.abs(dir.x), Math.abs(dir.y));
            ripple.fragmentShader = Qt.resolvedUrl("shaders/" + t.shader + ".frag.qsb");
            // A wipe with no direction runs left to right; a reveal starts on
            // the edge opposite its direction, or the centre.
            ripple.dir = edge > 0 ? dir : Qt.vector2d(1, 0);
            ripple.origin = edge > 0 ? Qt.point(0.5 - dir.x / edge * 0.5, 0.5 - dir.y / edge * 0.5) : Qt.point(0.5, 0.5);
            ripple.softness = t.softness;
            ripple.push = t.push;
            sweep.duration = t.duration;
            // These shaders ease their own phases.
            sweep.easing.type = ["outline", "colonies"].includes(t.shader) ? Easing.Linear : Easing.OutCubic;
            ripple.from = front;
            ripple.to = next;
            ripple.seed = Math.floor(Math.random() * 1000);
            sweep.restart();
        }
        ShaderEffect {
            id: ripple
            anchors.fill: parent
            visible: win.front.status === Image.Ready
            property Item from: a
            property Item to: a
            property real progress: 1
            property real aspect: width / Math.max(1, height)
            property real time: progress * sweep.duration / 1000
            property size res: Qt.size(width, height)
            property real reveal: 0
            property real seed: 0
            property vector2d dir: Qt.vector2d(1, 0)
            property point origin: Qt.point(0.5, 0.5)
            property real softness: 0.15
            property real push: 0
            property Item map: mapImg
            property vector4d mapCrop: Qt.vector4d(0, 0, 1, 1)
            property real mapScale: 1
            property vector4d fromCrop: win.crop(from)
            property vector4d toCrop: win.crop(to)
            property color accent: Colors.accent
            fragmentShader: Qt.resolvedUrl("shaders/glitch.frag.qsb")
        }
        // The picture that spans the screens: its edge on the primary, its grain elsewhere.
        ShaderEffect {
            id: spanEdge
            readonly property bool primary: Shale.isPrimary(win.screen.name)
            readonly property string source: primary && Wallpapers.spans[win.screen.name] ? "file://" + Wallpapers.spans[win.screen.name] : ""
            // Two slots, as for the wallpaper: a new picture fades in once it is loaded.
            property Image first: Layer {
                id: firstSlot
                parent: spanEdge
                onStatusChanged: spanEdge.show(firstSlot, 0)
            }
            property Image second: Layer {
                id: secondSlot
                parent: spanEdge
                onStatusChanged: spanEdge.show(secondSlot, 1)
            }
            property real turn: 0
            property real feather: primary ? Math.min(res.x, res.y) * 0.22 : 0
            property real grain: 0.12
            property vector4d edges: Qt.vector4d(...Wallpapers.edges)
            property vector2d res: Qt.vector2d(width * win.screen.devicePixelRatio, height * win.screen.devicePixelRatio)
            property bool ready: false
            anchors.fill: parent
            visible: Wallpapers.multi && (primary ? ready : ripple.visible)
            fragmentShader: Qt.resolvedUrl("shaders/span.frag.qsb")
            onSourceChanged: {
                if (source)
                    (turn > 0.5 ? first : second).source = source;
            }
            function show(slot, side) {
                if (slot.status !== Image.Ready || slot.source.toString() !== source)
                    return;
                turn = side;
                ready = true;
            }
            Behavior on turn {
                NumberAnimation {
                    duration: Config.wallpaperTransition.duration || 1800
                    easing.type: Easing.InOutSine
                }
            }
        }
        // Frame times of each transition, in the log: a change that stutters is
        // worse than none, so it is measured on the real screen.
        FrameAnimation {
            property int frames: 0
            property real worst: 0
            running: sweep.running
            onRunningChanged: {
                if (running) {
                    frames = 0;
                    worst = 0;
                } else if (frames > 0) {
                    console.info(`wallpaper: ${ripple.fragmentShader.toString().split("/").pop()} ${frames} frames in ${sweep.duration} ms, worst ${Math.round(worst * 1000)} ms`);
                }
            }
            onTriggered: {
                frames++;
                // The first frames include the upload of the new image.
                if (frames > 2)
                    worst = Math.max(worst, frameTime);
            }
        }
        NumberAnimation {
            id: sweep
            target: ripple
            property: "progress"
            from: 0
            to: 1
            duration: 1400
            easing.type: Easing.OutCubic
            onFinished: {
                Wallpapers.once = "";
                win.front = ripple.to;
                ripple.from = win.front;
                Qt.callLater(win.sync);
            }
        }
    }
    component Layer: Image {
        // shortcut: a zoomed wallpaper decodes at twice the screen size, so past zoom 2 it softens; decode at the zoom if that shows.
        readonly property real decode: (Wallpapers.frameFor(source.toString().replace("file://", ""))?.zoom ?? 1) > 1 ? 2 : 1
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: win.width * decode
        sourceSize.height: win.height * decode
        visible: false
    }
}
