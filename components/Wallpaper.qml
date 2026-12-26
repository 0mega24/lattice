pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import "frame.js" as Frame
import "span.js" as Span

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
        function fileOf(url) {
            return url.toString().replace("file://", "");
        }
        SelectArea {
            anchors.fill: parent
            z: 1
            screen: win.screen
        }
        // Files, folders and links that are dropped on it become shortcuts.
        DropArea {
            id: drop
            anchors.fill: parent
            keys: ["text/uri-list"]
            onDropped: d => {
                Shortcuts.add(d.urls.map(u => u.toString()), win.screen, Qt.point(d.x - 60, d.y - 60));
                d.accept(Qt.CopyAction);
            }
        }
        // Right-click on the empty desktop opens the desktop menu at the pointer.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: m => ShellState.open("desktop", win.screen, Qt.rect(m.x, m.y, 0, 0))
        }
        // Empty until settings.json loads, so the built-in default never shows.
        // A side screen keeps its picture until the new one is ready.
        // An unplugged screen is null for a moment: its name stays, and so does the picture.
        readonly property var kept: ({})
        readonly property string output: kept.name = screen?.name ?? kept.name ?? ""
        readonly property bool primary: screen !== null && Shale.isPrimary(output)
        readonly property bool side: Wallpapers.multi && !primary
        readonly property string source: {
            const path = side ? Wallpapers.sidePicture(output) : Config.ready ? Wallpapers.path : "";
            return path ? "file://" + path : "";
        }
        // The primary's picture at rest, for the side screens that wait for its change.
        readonly property string rest: primary ? win.fileOf(front.source) : ""
        onRestChanged: report()
        function report() {
            if (rest)
                Wallpapers.shown = rest;
        }
        // This side screen moves with the shared clock, in the crossing `crossing`.
        property bool joined: false
        readonly property string crossing: side && Wallpapers.crossing ? Wallpapers.crossingFor(output) : ""
        // A screen that turns into the primary, or stops being it, can get its new source first: ask
        // again, or it waits for itself and the others for it.
        onCrossingChanged: Qt.callLater(sync)
        Connections {
            target: Wallpapers
            function onStarted() {
                win.sync();
            }
            // Screens came or went: one that left can have reported last.
            function onLayoutChanged() {
                win.report();
            }
            function onShownChanged() {
                win.sync();
            }
            function onCrossed() {
                if (win.joined)
                    win.settle();
                // Last, so the next change finds every screen at rest.
                Qt.callLater(win.sync);
            }
        }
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
            if (!source || sweep.running || joined || (!side && Wallpapers.crossingNow) || front.source.toString() === source)
                return;
            // The first wallpaper appears without a transition.
            if (front.source.toString() === "") {
                front.source = source;
                return;
            }
            if (back.source.toString() !== source)
                back.source = source;
            loadMap(source);
            const edge = crossing === "stretch" && Wallpapers.joinable ? "file://" + Wallpapers.path : "";
            if (edgeImg.source.toString() !== edge)
                edgeImg.source = edge;
            // A cached image can already be Ready, which emits no statusChanged.
            if (back.status !== Image.Ready || mapImg.status === Image.Loading || edgeImg.status === Image.Loading)
                return;
            if (!crossing)
                reveal(back);
            else if (!Wallpapers.joinable)
                fadeIn(back);
            else if (!Wallpapers.due)
                join(back);
        }
        // The "outline" shader needs the incoming wallpaper's flip map.
        function loadMap(url) {
            const own = !crossing || crossing === "together";
            const want = own && transitionFor(url).shader === "outline" ? Wallpapers.mapUrl(win.fileOf(url)) : "";
            if (mapImg.source.toString() === want)
                return;
            mapImg.source = "";
            mapImg.source = want;
        }
        Layer {
            id: a
        }
        Layer {
            id: b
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
        // The primary's new wallpaper, for the light the "stretch" crossing pulls out of its edge:
        // a smear, so half the size is enough. Loaded for the change only.
        Image {
            id: edgeImg
            readonly property var prim: Wallpapers.layout?.primary ?? [0, 0, 2, 2]
            asynchronous: true
            cache: false
            visible: false
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: prim[2] / 2
            sourceSize.height: prim[3] / 2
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
            const path = Wallpapers.baseOf(win.fileOf(url));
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
            if (path !== win.fileOf(url) && t.shader === "outline")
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
        function crop(image, path, screen) {
            const c = Frame.crop(image.implicitWidth, image.implicitHeight, screen?.[2] ?? win.width, screen?.[3] ?? win.height, Wallpapers.viewFor(win.fileOf(path ?? image.source)));
            return Qt.vector4d(c[0], c[1], c[2], c[3]);
        }
        function frameMap(next) {
            ripple.mapCrop = crop(mapImg, win.fileOf(next.source));
            ripple.mapScale = win.width / Math.max(1, mapImg.implicitWidth * ripple.mapCrop.z);
        }
        function play(next, how) {
            ripple.fragmentShader = Qt.resolvedUrl("shaders/" + how.shader + ".frag.qsb");
            ripple.dir = how.dir;
            ripple.origin = how.origin;
            ripple.softness = how.softness;
            ripple.push = how.push;
            ripple.seed = how.seed;
            ripple.from = front;
            ripple.to = next;
            sweep.duration = how.duration;
        }
        // These shaders ease their own phases.
        function linear(shader) {
            return ["outline", "colonies"].includes(shader);
        }
        // The change is over: the new picture is the one at rest.
        function settle() {
            front = ripple.to;
            ripple.from = front;
            joined = false;
            // The old picture, the map and the edge are large textures: free them.
            back.source = "";
            mapImg.source = "";
            edgeImg.source = "";
        }
        // A side screen joins the change that crosses the screens.
        function join(next) {
            const how = Object.assign({}, Wallpapers.played);
            ripple.cells = how.shader === "colonies" ? 1 : 0;
            ripple.rough = how.shader === "liquid" ? 0.55 : 0.22;
            if (crossing !== "together") {
                how.shader = crossing === "fade" ? "crossfade" : crossing;
            } else if (how.shader === "outline") {
                // Only the wallpaper itself has a map.
                if (mapImg.status === Image.Ready)
                    frameMap(next);
                else
                    how.shader = "liquid";
            }
            if (edgeImg.status === Image.Ready)
                ripple.edgeCrop = crop(edgeImg, Wallpapers.path, edgeImg.prim);
            ripple.eased = crossing === "together" && !linear(how.shader);
            play(next, how);
            joined = true;
        }
        // A side screen on its own: its picture came late, or only its look changed.
        function fadeIn(next) {
            play(next, {
                shader: "crossfade",
                duration: Motion.slow2,
                dir: ripple.dir,
                origin: ripple.origin,
                softness: 0,
                push: 0,
                seed: 0
            });
            sweep.easing.type = Easing.Linear;
            sweep.restart();
        }
        function reveal(next) {
            const t = transitionFor(next.source);
            if (t.shader === "outline") {
                if (mapImg.status === Image.Ready) {
                    frameMap(next);
                } else {
                    // No map yet, or no clear subject: build it for next time.
                    Wallpapers.ensureMap(win.fileOf(next.source));
                    t.shader = t.fallback || "liquid";
                    t.duration = t.fallbackDuration || 1800;
                }
            }
            const dir = directionVector(t.direction);
            const edge = Math.max(Math.abs(dir.x), Math.abs(dir.y));
            const how = {
                shader: t.shader,
                duration: t.duration,
                softness: t.softness,
                push: t.push,
                seed: Math.floor(Math.random() * 1000),
                // A wipe with no direction runs left to right; a reveal starts on
                // the edge opposite its direction, or the center.
                dir: edge > 0 ? dir : Qt.vector2d(1, 0),
                origin: edge > 0 ? Qt.point(0.5 - dir.x / edge * 0.5, 0.5 - dir.y / edge * 0.5) : Qt.point(0.5, 0.5)
            };
            play(next, how);
            sweep.easing.type = linear(t.shader) ? Easing.Linear : Easing.OutCubic;
            sweep.restart();
            if (!side)
                Store.announce({
                    picture: win.fileOf(next.source),
                    at: Date.now(),
                    shader: how.shader,
                    duration: how.duration,
                    softness: how.softness,
                    seed: how.seed,
                    dir: [how.dir.x, how.dir.y],
                    size: [width, height],
                    map: how.shader === "outline" ? win.fileOf(mapImg.source) : "",
                    others: Wallpapers.othersPlay(how.duration)
                });
            // Not for an older pick that finished loading late.
            if (Wallpapers.crossing && !side && next.source.toString() === "file://" + Wallpapers.path)
                Wallpapers.begin(how);
        }
        ShaderEffect {
            id: ripple
            anchors.fill: parent
            // Also while the picture at rest is read again, larger, for a new zoom.
            visible: win.front.status === Image.Ready || win.front.implicitWidth > 0
            property Item from: a
            property Item to: a
            property real swept: 1
            property bool eased: false
            property real progress: !win.joined ? swept : eased ? 1 - Math.pow(1 - Wallpapers.sideProgress, 3) : Wallpapers.sideProgress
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
            // For the crossings: this screen, the primary and the way to go, on the desktop.
            readonly property var layout: Wallpapers.layout
            readonly property var box: win.side && layout ? layout.screens[layout.names.indexOf(win.output)] ?? layout.primary : [0, 0, width, height]
            property vector4d rect: Qt.vector4d(box[0], box[1], box[2], box[3])
            property vector4d prim: Qt.vector4d(edgeImg.prim[0], edgeImg.prim[1], edgeImg.prim[2], edgeImg.prim[3])
            property real reach: layout ? Span.reach(layout) : 1
            property Item edge: edgeImg
            property vector4d edgeCrop: Qt.vector4d(0, 0, 1, 1)
            property real cells: 0
            property real rough: 0
            fragmentShader: Qt.resolvedUrl("shaders/glitch.frag.qsb")
        }
        // Grain over a drawn picture; the wallpaper itself stays as it is.
        ShaderEffect {
            property real grain: 0.12
            property vector2d res: Qt.vector2d(width, height).times(win.screen?.devicePixelRatio ?? 1)
            anchors.fill: parent
            visible: opacity > 0 && ripple.visible
            opacity: win.source.startsWith("file://" + Wallpapers.spanDir) ? 1 : 0
            Behavior on opacity {
                Anim {}
            }
            fragmentShader: Qt.resolvedUrl("shaders/span.frag.qsb")
        }
        // The picture stands still: what moves over it can show.
        readonly property bool calm: ripple.visible && !sweep.running && !joined && !Wallpapers.changing
        readonly property bool seen: !Shale.away && !Shale.session.locked && !Shale.coveredOn(output)
        // The program of its own that plays videos is not always installed: then the picture stays.
        Loader {
            id: video
            anchors.fill: parent
            readonly property string file: Wallpapers.videoOn && Stage.on(Config.videoScreens, win.output) && win.fileOf(win.front.source) === Wallpapers.shown ? Wallpapers.video : ""
            onFileChanged: file ? setSource("WallpaperVideo.qml", {
                file: file
            }) : source = ""
            onStatusChanged: if (status === Loader.Error)
                console.warn("wallpaper video: Qt Multimedia is not installed, so the picture stays still")
            Binding {
                target: video.item
                when: video.item !== null
                property: "part"
                value: Frame.crop(win.front.implicitWidth, win.front.implicitHeight, win.width, win.height, Wallpapers.viewFor(Wallpapers.shown))
            }
            Binding {
                target: video.item
                when: video.item !== null
                property: "calm"
                value: win.calm
            }
            Binding {
                target: video.item
                when: video.item !== null
                property: "moves"
                value: win.seen
            }
        }
        WallpaperEffect {
            id: effect
            anchors.fill: parent
            picture: win.fileOf(win.front.source)
            calm: win.calm
            seen: win.seen
            screen: win.screen
        }
        // Where the pointer is, for what it moves. Widgets let it through.
        Item {
            anchors.fill: parent
            z: 2
            HoverHandler {
                enabled: Stage.most > 0 || effect.stirs
                onPointChanged: if (hovered)
                    Stage.point(win.screen, point.position.x, point.position.y)
            }
        }
        // Frame times of each transition, in the log: a change that stutters is
        // worse than none, so it is measured on the real screen.
        FrameAnimation {
            property int frames: 0
            property real worst: 0
            property real spent: 0
            running: sweep.running || (win.joined && ripple.progress > 0 && ripple.progress < 1)
            onRunningChanged: {
                if (running) {
                    frames = 0;
                    worst = 0;
                    spent = 0;
                } else if (frames > 0) {
                    console.info(`wallpaper: ${ripple.fragmentShader.toString().split("/").pop()} ${frames} frames in ${Math.round(spent * 1000)} ms, worst ${Math.round(worst * 1000)} ms, ${win.screen.name}`);
                }
            }
            onTriggered: {
                frames++;
                spent += frameTime;
                // The first frames include the upload of the new image.
                if (frames > 2)
                    worst = Math.max(worst, frameTime);
            }
        }
        NumberAnimation {
            id: sweep
            target: ripple
            property: "swept"
            from: 0
            to: 1
            duration: 1400
            easing.type: Easing.OutCubic
            onRunningChanged: if (win.primary)
                Wallpapers.changing = running
            onFinished: {
                if (!win.side)
                    Wallpapers.once = "";
                win.settle();
                Qt.callLater(win.sync);
            }
        }
        Component.onDestruction: if (sweep.running)
            Wallpapers.changing = false
    }
    component Layer: Image {
        // shortcut: a zoomed wallpaper decodes at twice the screen size, so past zoom 2 it softens; decode at the zoom if that shows.
        readonly property real decode: (Wallpapers.frameFor(win.fileOf(source))?.zoom ?? 1) > 1 ? 2 : 1
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: win.width * decode
        sourceSize.height: win.height * decode
        visible: false
        retainWhileLoading: true
        onStatusChanged: {
            if (status === Image.Ready)
                win.sync();
            else if (status === Image.Error && win.primary && source.toString() === win.source)
                // The primary keeps its picture: the side screens must not wait for it.
                Wallpapers.shown = win.source.replace("file://", "");
        }
    }
}
