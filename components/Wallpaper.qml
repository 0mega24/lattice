pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services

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
        readonly property string source: Config.ready && Config.wallpaper ? "file://" + Config.wallpaper : ""
        // Two image slots: `front` is on screen, the other loads the next
        // wallpaper. A shader transition, chosen per wallpaper, then switches
        // to it. Picks made mid-transition wait for it to finish, then jump
        // straight to the latest one.
        property Image front: a
        readonly property Image back: front === a ? b : a
        onSourceChanged: sync()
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
            if (mapImg.source.toString() === want && mapImg.status !== Image.Error)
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
            const path = url.toString().replace("file://", "");
            const own = Config.wallpaperTransitions[path] || Config.wallpaperTransitions[path.split("/").pop()] || {};
            return Object.assign({
                shader: "liquid",
                duration: 1800,
                softness: 0.15,
                push: 0
            }, Config.wallpaperTransition, own, Wallpapers.once ? {
                shader: Wallpapers.once
            } : {});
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
        // The part of an image the screen shows under PreserveAspectCrop, as
        // offset and scale in texture coordinates. A shader gets the whole texture.
        function crop(image) {
            const ia = image.implicitWidth / Math.max(1, image.implicitHeight);
            const sa = win.width / Math.max(1, win.height);
            const sx = ia > sa ? sa / ia : 1, sy = ia > sa ? 1 : ia / sa;
            return Qt.vector4d((1 - sx) / 2, (1 - sy) / 2, sx, sy);
        }
        // True when the picker's preview already shows this image.
        function previewed(image) {
            return Wallpapers.preview !== "" && image.source.toString() === "file://" + Wallpapers.preview;
        }
        function reveal(next) {
            const t = transitionFor(next.source);
            // Applied from the picker: the preview shows it already, so swap
            // under the preview at once; playing a transition would first jump back.
            if (previewed(next)) {
                t.shader = "crossfade";
                t.duration = 1;
            }
            if (t.shader === "outline") {
                if (mapImg.status === Image.Ready) {
                    ripple.mapCrop = crop(mapImg);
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
        // The picker's preview, over the real wallpaper. On apply it fades out
        // while the real wallpaper plays its transition underneath.
        Image {
            anchors.fill: parent
            source: Wallpapers.preview ? "file://" + Wallpapers.preview : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            // Shows the last preview until the next one is decoded: no flash of the real wallpaper.
            retainWhileLoading: true
            sourceSize.width: win.width
            sourceSize.height: win.height
            opacity: Wallpapers.preview && status !== Image.Null ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Motion.fast2
                }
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
                // The real wallpaper now matches the preview: drop the preview.
                if (win.previewed(ripple.to))
                    Wallpapers.preview = "";
                win.front = ripple.to;
                ripple.from = win.front;
                Qt.callLater(win.sync);
            }
        }
    }
    component Layer: Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: win.width
        sourceSize.height: win.height
        visible: false
    }
}
