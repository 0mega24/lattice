pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme
import qs.services
import qs.components
import "../components/frame.js" as Frame
import "../components/picture.js" as Picture

// Wallpapers: one ribbon from the top of the screen to its bottom, off the right edge. The chosen picture is
// open, clear and hardly slanted, its words are on a piece of glass below it; the others are folded above and
// below with steeper cuts. The desktop does not change while browsing. Enter closes the ribbon and then sets the picture, so the transition has
// the whole screen; space sets it and stays. e opens the picture to all of it,
// to move the part the screen shows.
Item {
    id: root
    // The screen the frame is for.
    property real screenW: 1920
    property real screenH: 1080

    // How far the ribbon is in, 0 to 1, from the panel host.
    property real shown: 1

    // The pictures, and beside them the gap to the edge of the screen with the scroll bar.
    readonly property real ribbon: Math.round(Math.min(Math.max(540 * screenH / 1200 * Config.pickerSize, 460 * Config.textScale), screenW * 0.7))
    implicitWidth: ribbon + Config.pickerGap
    implicitHeight: screenH
    readonly property int side: Math.round(ribbon * 0.055)

    readonly property var shaders: ["", "outline", "colonies", "liquid", "wipe", "glitch", "crossfade"]
    readonly property var effects: ["", "weather", "rain", "snow", "mist", "motes", "aurora", "off"]

    // Every picture of the folder by name, and what the thumbs helper says of each: { w, h, family, leads }.
    property var paths: []
    property var facts: ({})
    property int family: -1 // -1: all
    readonly property var order: {
        const text = filter.text.toLowerCase();
        return paths.filter(p => name(p).toLowerCase().includes(text) && (family < 0 || facts[p]?.family === family));
    }
    readonly property var places: order.reduce((all, p, i) => {
        all[p] = i;
        return all;
    }, {})

    property string selected: ""
    readonly property var info: facts[selected] ?? null
    readonly property bool inUse: selected !== "" && selected === Config.wallpaper
    // The selected image's own transition, or "" for the default.
    readonly property string ownShader: (Config.wallpaperTransitions[name(selected)] ?? Config.wallpaperTransitions[selected] ?? {}).shader ?? ""
    // The same for what moves over it.
    readonly property string ownEffect: (Config.wallpaperEffects[name(selected)] ?? {}).effect ?? ""
    readonly property string lead: Picture.nearest(info?.leads ?? [], Wallpapers.leadFor(selected))
    // Set after the panel has gone.
    property string pending: ""
    property bool more: false

    // The frame being edited, or null.
    property var frame: null
    readonly property bool editing: frame !== null
    // The last frame that was edited, shown until the ribbon has folded back.
    property var lastFrame: null
    onFrameChanged: if (frame)
        lastFrame = frame

    function name(path) {
        return path.split("/").pop();
    }
    function title(path) {
        const words = name(path).replace(/(\.(mp4|webm|mkv|mov))?\.[^.]+$/i, "").replace(/[-_]+/g, " ");
        return words.charAt(0).toUpperCase() + words.slice(1);
    }

    // A ribbon with enough pictures to fill the screen is a circle: `row.at` counts on past the ends,
    // so it turns the short way round. A short one is a line.
    readonly property bool circle: order.length >= 2 * Config.pickerReach + 3
    function move(by) {
        const n = order.length, i = ((row.at + by) % n + n) % n;
        if (!n)
            return;
        row.at = circle ? row.at + by : i;
        row.goal = row.at;
        selected = order[i];
    }
    // Alt with a digit goes to a picture in view, counted from the top; the open one is in the middle.
    readonly property int middle: 1 + Math.min(4, Math.floor(Config.pickerReach))
    function jump(digit) {
        const by = digit - middle;
        if (editing || Math.abs(by) >= middle || !circle && !order[row.at + by])
            return false;
        move(by);
        return true;
    }
    // How a picture lies on the ribbon: the width of all of it, and the point that is in the middle. It is the
    // part that the screen will show, cut only at its sides.
    function lies(path) {
        const i = facts[path], f = i ? Wallpapers.frameFor(path) : null, aspect = i ? i.w / i.h : 1.6;
        if (!f)
            return [Math.max(960, 600 * aspect) * row.scaled, 0.5, 0.5];
        const c = Frame.crop(i.w, i.h, screenW, screenH, f);
        return [Math.max(960 / c[2], 600 * aspect / c[3]) * row.scaled, c[0] + c[2] / 2, c[1] + c[3] / 2];
    }
    // Any part of a step, for a wheel, fingers or the bar; the nearest picture is the chosen one.
    function scroll(by) {
        const n = order.length;
        if (!n)
            return;
        row.goal = circle ? row.goal + by : Math.max(0, Math.min(n - 1, row.goal + by));
        row.at = Math.round(row.goal);
        selected = order[(row.at % n + n) % n];
    }
    // Let go: on to the nearest one.
    function rest() {
        row.goal = row.at;
    }
    // The steps from the selected picture to place i.
    function steps(i) {
        const n = order.length, d = ((i - row.at) % n + n) % n;
        return !circle ? i - row.at : d > n / 2 ? d - n : d;
    }
    // Keeps the selection through a change of the list, else takes the first; no slide.
    function settle() {
        if (!order.length) {
            selected = "";
            return;
        }
        if (!order.includes(selected))
            selected = order[0];
        row.slide = false;
        row.at = order.indexOf(selected);
        row.goal = row.at;
        row.slide = true;
    }
    onOrderChanged: settle()

    function set(stay) {
        if (!selected)
            return;
        if (ownShader === "outline" || (!ownShader && Config.wallpaperTransition.shader === "outline"))
            Wallpapers.ensureMap(selected, true);
        if (stay) {
            Config.wallpaper = selected;
            return;
        }
        pending = selected;
        ShellState.close();
    }
    Component.onDestruction: if (pending)
        Config.wallpaper = pending

    function cycleShader(by) {
        const next = shaders[(shaders.indexOf(ownShader) + by + shaders.length) % shaders.length];
        const all = Object.assign({}, Config.wallpaperTransitions);
        const own = Object.assign({}, all[name(selected)] ?? all[selected] ?? {});
        delete all[selected];
        delete all[name(selected)];
        delete own.shader;
        if (next)
            own.shader = next;
        if (Object.keys(own).length)
            all[name(selected)] = own;
        Config.wallpaperTransitions = all;
        // Its outline map, built now if missing, so the change to it can use it.
        if (next === "outline")
            Wallpapers.ensureMap(selected, true);
    }
    function cycleEffect(by) {
        const next = effects[(effects.indexOf(ownEffect) + by + effects.length) % effects.length];
        const all = Object.assign({}, Config.wallpaperEffects), own = Object.assign({}, all[name(selected)]);
        delete all[name(selected)];
        delete own.effect;
        if (next)
            own.effect = next;
        if (Object.keys(own).length)
            all[name(selected)] = own;
        Config.wallpaperEffects = all;
    }
    // The first swatch is the shell's own pick, so choosing it only forgets the choice.
    function setLead(i) {
        if (info?.leads.length)
            Wallpapers.setLead(selected, i > 0 ? info.leads[i % info.leads.length] : "");
    }

    function edit() {
        if (!info)
            return;
        const saved = Wallpapers.frameFor(selected) ?? {};
        setFrame(saved.x ?? 0.5, saved.y ?? 0.5, saved.zoom ?? 1);
        rest();
        // Escape has to reach this item before the window, which would close the panel.
        root.forceActiveFocus();
    }
    function setFrame(x, y, zoom) {
        frame = Frame.clamp(info.w, info.h, screenW, screenH, {
            x,
            y,
            zoom
        });
    }
    function zoom(turn) {
        if (frame)
            setFrame(frame.x, frame.y, frame.zoom * Math.pow(1.05, turn / 120));
    }
    // Moves the view by a part of its own size, so a step looks the same at any zoom.
    function nudge(dx, dy) {
        const c = Frame.crop(info.w, info.h, screenW, screenH, frame);
        setFrame(frame.x + dx * c[2], frame.y + dy * c[3], frame.zoom);
    }
    // Saves the frame; a centered one is just removed.
    function keepFrame() {
        const all = Object.assign({}, Config.wallpaperFrames);
        const f = frame, round = v => Math.round(v * 1000) / 1000;
        delete all[selected];
        delete all[name(selected)];
        if (f.zoom !== 1 || Math.abs(f.x - 0.5) > 1e-6 || Math.abs(f.y - 0.5) > 1e-6)
            all[name(selected)] = {
                x: round(f.x),
                y: round(f.y),
                zoom: round(f.zoom)
            };
        Config.wallpaperFrames = all;
        frame = null;
    }

    function openFolder() {
        folder.asked = true;
        // Once it shows: a hidden field drops the focus again.
        Qt.callLater(folder.focusInput);
    }
    function find() {
        filter.asked = true;
        Qt.callLater(filter.focusInput);
    }
    function toggleMode() {
        Config.mode = Config.mode === "dark" ? "light" : "dark";
    }
    function random() {
        if (order.length > 1)
            move(steps((places[selected] + 1 + Math.floor(Math.random() * (order.length - 1))) % order.length));
    }

    function handleKey(event) {
        const k = event.key, shift = event.modifiers & Qt.ShiftModifier;
        if (event.modifiers & Qt.AltModifier && k >= Qt.Key_1 && k <= Qt.Key_9)
            return jump(k - Qt.Key_0);
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return false;
        const left = k === Qt.Key_Left || k === Qt.Key_H, right = k === Qt.Key_Right || k === Qt.Key_L;
        const up = k === Qt.Key_Up || k === Qt.Key_K, down = k === Qt.Key_Down || k === Qt.Key_J;
        const enter = k === Qt.Key_Return || k === Qt.Key_Enter;
        if (editing) {
            const step = shift ? 0.25 : 0.05;
            if (left || right)
                nudge(right ? step : -step, 0);
            else if (up)
                nudge(0, -step);
            else if (down)
                nudge(0, step);
            else if (k === Qt.Key_Plus || k === Qt.Key_Equal)
                setFrame(frame.x, frame.y, frame.zoom * 1.1);
            else if (k === Qt.Key_Minus)
                setFrame(frame.x, frame.y, frame.zoom / 1.1);
            else if (k === Qt.Key_0)
                setFrame(0.5, 0.5, 1);
            else if (enter)
                keepFrame();
            else if (k === Qt.Key_Backspace)
                frame = null;
            else
                return false;
            return true;
        }
        if (up || down || left || right)
            move(down || right ? 1 : -1);
        else if (k === Qt.Key_Home || k === Qt.Key_G && !shift)
            move(steps(0));
        else if (k === Qt.Key_End || k === Qt.Key_G)
            move(steps(order.length - 1));
        else if (enter)
            set(false);
        else if (k === Qt.Key_Space)
            set(true);
        else if (k === Qt.Key_E)
            edit();
        else if (k === Qt.Key_T)
            cycleShader(shift ? -1 : 1);
        else if (k === Qt.Key_X)
            cycleEffect(shift ? -1 : 1);
        else if (k === Qt.Key_A || k === Qt.Key_C)
            setLead((info?.leads.indexOf(lead) ?? 0) + 1);
        else if (k === Qt.Key_M)
            toggleMode();
        else if (k === Qt.Key_R)
            random();
        else if (k === Qt.Key_F)
            openFolder();
        else if (k >= Qt.Key_1 && k <= Qt.Key_7)
            family = k - Qt.Key_2;
        else if (event.text === "?")
            more = !more;
        else if (event.text === "/")
            find();
        else
            return false;
        return true;
    }
    // The next color family that has a picture, then all again.
    function nextFamily() {
        for (let i = family + 1; i < Picture.families.length; i++)
            if (paths.some(p => facts[p]?.family === i)) {
                family = i;
                return;
            }
        family = -1;
    }
    Keys.onEscapePressed: event => {
        if (editing)
            frame = null;
        else
            event.accepted = false;
    }

    // The names come at once; the pictures and their facts as the thumbs helper has them ready.
    FolderListModel {
        id: files
        folder: "file://" + Config.wallpaperDirectory
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.avif"].concat(Wallpapers.videoKinds.map(k => "*." + k))
        caseSensitive: false
        showDirs: false
        sortField: FolderListModel.Name
        onCountChanged: Qt.callLater(root.list)
        onStatusChanged: Qt.callLater(root.list)
    }
    property var videos: []
    Connections {
        target: Wallpapers
        function onMadeChanged() {
            root.list();
        }
    }
    function moving(path) {
        return Wallpapers.videosFor(path).some(v => videos.includes(v)) || path.startsWith(Wallpapers.stills);
    }
    function list() {
        if (files.status !== FolderListModel.Ready)
            return;
        const next = [];
        for (let i = 0; i < files.count; i++)
            next.push(files.get(i, "filePath"));
        // A video is listed by its picture: the one beside it, or its first frame.
        const stem = p => p.replace(/\.[^./]+$/, ""), pictures = next.filter(p => !Wallpapers.isVideo(p)), stems = pictures.map(stem);
        videos = next.filter(p => Wallpapers.isVideo(p));
        const lone = videos.filter(v => !stems.includes(stem(v)));
        Wallpapers.makeStills(lone);
        next.splice(0, next.length, ...pictures.concat(Wallpapers.made.filter(v => lone.includes(v)).map(Wallpapers.stillOf)));
        next.sort((a, b) => name(a).localeCompare(name(b)));
        const first = !paths.includes(selected);
        if (first && next.includes(Config.wallpaper))
            selected = Config.wallpaper;
        paths = next;
        if (next.some(p => !facts[p])) {
            thumbs.running = false;
            thumbs.running = true;
        }
    }
    Child {
        id: thumbs
        run: [Config.ctl, "run", "thumbs", Wallpapers.thumbDir, Config.wallpaperDirectory, Wallpapers.stills]
        // Lines that come together are taken together.
        property var fresh: ({})
        function take() {
            root.facts = Object.assign({}, root.facts, fresh);
            fresh = {};
        }
        stdout: SplitParser {
            onRead: line => {
                const f = Wallpapers.facts(line);
                if (!f)
                    return;
                thumbs.fresh[f.path] = f;
                Qt.callLater(thumbs.take);
            }
        }
    }

    WheelHandler {
        // One notch is one picture; the small steps of a touchpad move it as far as the fingers go.
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: w => {
            const d = w.angleDelta.y || w.angleDelta.x;
            if (root.editing) {
                root.zoom(d);
                return;
            }
            // Fingers take the folded pictures along as if they lay under them.
            const px = w.phase !== Qt.NoScrollPhase ? w.pixelDelta.y || w.pixelDelta.x : 0;
            root.scroll(px ? -px / row.heights[1] : -d / 120);
        }
        onActiveChanged: if (!active)
            root.rest()
    }
    Swipe {
        enabled: !root.editing
        onMoved: (dx, dy) => root.scroll(-dy / row.heights[1])
        onEnded: root.rest()
    }

    // Beside the pictures is outside.
    MouseArea {
        x: root.ribbon
        width: Config.pickerGap
        height: parent.height
        onClicked: ShellState.close()
    }
    Item {
        id: row
        width: root.ribbon
        height: parent.height
        property int at: 0
        // Where it goes: a whole place at rest, anywhere while it is scrolled.
        property real goal: 0
        readonly property real pos: chase.value
        property bool slide: false
        Follow {
            id: chase
            goal: row.goal
            slide: row.slide
        }
        // 1 while a frame is edited: all of the open picture shows.
        property real wide: root.editing && whole.status === Image.Ready ? 1 : 0
        Behavior on wide {
            NumberAnimation {
                duration: Motion.slow1
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.expressive
            }
        }
        // The straight picture of the frame edit needs this much more room at the end of a slanted cut.
        readonly property real lift: Theme.tanChosen * Math.min(view.most, width) / 2 * wide
        readonly property real drop: Math.max(0, lift - rail.height - seam)
        // How far the right end of the cut that is `e` steps from the middle is above its left end.
        function cut(e) {
            return Theme.cut(e) * width;
        }
        readonly property real seam: Config.pieceGap
        // The open picture and the piece with its words below it.
        readonly property real photo: (height - plaque.height - rail.height) * 0.46
        readonly property real photoY: (height - openHeight + seam) / 2
        // From the 960 x 600 of a small picture to its size on the ribbon.
        // A little more than the open picture has, as one on its way is taller for a moment.
        readonly property real scaled: Math.max(width / 960, (photo * 1.04 + width * Theme.tanChosen) / 600)
        readonly property real openHeight: photo + rail.height + plaque.height + 3 * seam
        // Each slice is thinner than the one before; `pickerReach` of them fill the space on a side.
        readonly property real thinner: 0.86
        readonly property int count: Math.ceil(Config.pickerReach) + 4
        readonly property var heights: {
            const first = (height - openHeight) / 2 * (1 - thinner) / (1 - Math.pow(thinner, Config.pickerReach));
            return [openHeight].concat(Array.from({
                length: count
            }, (_, i) => first * Math.pow(thinner, i)));
        }
        readonly property var middles: heights.reduce((all, h, i) => all.concat([i ? all[i - 1] + (heights[i - 1] + h) / 2 : 0]), [])
        // Heights and places are given for whole steps from the middle and mixed in between.
        function between(list, d) {
            const i = Math.min(list.length - 2, Math.floor(d));
            return list[i] + (list[i + 1] - list[i]) * (d - i);
        }
        Repeater {
            model: root.paths
            Item {
                id: slice
                required property string modelData
                readonly property int place: root.places[modelData] ?? -1
                // Steps from the middle.
                readonly property real d: {
                    const n = root.order.length;
                    return place < 0 ? 99 : !root.circle ? place - row.pos : ((place - row.pos + n / 2) % n + n) % n - n / 2;
                }
                readonly property real ad: Math.abs(d)
                readonly property real open: Math.max(0, 1 - ad)
                // The part of its place that the picture fills: the words have the rest. On the way it soon takes all, and goes
                // by behind the words, so no hole opens between two pictures.
                readonly property real tall: Math.max(1, height - open * open * open * (rail.height + plaque.height + 2 * row.seam))
                visible: ad < row.count
                // A steep cut never runs over a picture nearer to the chosen one.
                z: -ad
                width: row.width
                height: visible ? Math.max(1, row.between(row.heights, ad) - row.seam) : 1
                // Slices farther from the middle come in later.
                x: (1 - root.shown) * ad * 60
                y: row.height / 2 + (visible ? Math.sign(d) * row.between(row.middles, ad) : 0) - height / 2 + (d < 0 ? -row.lift : row.drop) * Math.min(1, ad)
                Image {
                    id: picture
                    visible: false
                    asynchronous: true
                    // Far slices load nothing; a picture comes when its facts say it is built.
                    source: slice.ad < row.count + 1 && root.facts[slice.modelData] ? "file://" + Wallpapers.thumbDir + "/" + Qt.md5(slice.modelData) + ".jpg" : ""
                }
                // One with its own frame is drawn from the file: the small picture has only its middle.
                readonly property var lies: root.lies(modelData)
                readonly property var fact: root.facts[modelData] ?? null
                Image {
                    id: own
                    visible: false
                    asynchronous: true
                    cache: false
                    sourceSize.width: slice.fact ? Math.min(slice.fact.w, Math.round(slice.lies[0])) : 0
                    source: slice.ad < row.count + 1 && slice.fact && Wallpapers.frameFor(slice.modelData) ? "file://" + slice.modelData : ""
                }
                readonly property bool framed: own.status === Image.Ready
                ShaderEffect {
                    id: shape
                    property real upper: row.cut(slice.d - 0.5)
                    property real lower: row.cut(slice.d + 0.5)
                    property vector2d full: Qt.vector2d(width, height)
                    property vector2d body: Qt.vector2d(slice.width, slice.tall)
                    property vector2d drawn: slice.framed ? Qt.vector2d(slice.lies[0], slice.lies[0] * slice.fact.h / slice.fact.w) : Qt.vector2d(960 * row.scaled, 600 * row.scaled)
                    property vector2d centre: slice.framed ? Qt.vector2d(slice.lies[1], slice.lies[2]) : Qt.vector2d(0.5, 0.5)
                    property real hover: sliceMouse.containsMouse ? 1 : 0
                    property real light: 0.7 + 0.15 * hover * (1 - slice.open) + 0.3 * slice.open
                    property real colour: 0.8 + 0.2 * Math.max(hover, slice.open)
                    property real radius: Theme.radiusPiece
                    property var source: slice.framed ? own : picture
                    Behavior on hover {
                        NumberAnimation {
                            duration: Motion.fast2
                        }
                    }
                    visible: (slice.framed || picture.status === Image.Ready) && !(view.visible && slice.modelData === root.selected)
                    y: (slice.tall - height) / 2
                    width: slice.width
                    height: slice.tall + Math.max(upper, lower)
                    fragmentShader: Qt.resolvedUrl("../components/shaders/pleat.frag.qsb")
                }
                MouseArea {
                    id: sliceMouse
                    y: shape.y
                    width: parent.width
                    height: shape.height
                    // The pointer is on the picture it sees, also at a slanted cut.
                    containmentMask: QtObject {
                        function contains(point: point): bool {
                            const x = point.x / sliceMouse.width - 0.5, y = point.y - sliceMouse.height / 2;
                            return Math.abs(x) <= 0.5 && y + shape.upper * x > -slice.tall / 2 && y + shape.lower * x < slice.tall / 2;
                        }
                    }
                    enabled: !root.editing
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: slice.modelData === root.selected ? root.set(false) : root.move(root.steps(slice.place))
                }
                // Its digit while alt is held, beside the picture: at the right where the gap has room, else at the left.
                Piece {
                    readonly property int digit: Math.round(slice.d) + root.middle
                    readonly property bool beside: Config.pickerGap >= width + 12
                    width: Math.round(28 * Config.textScale)
                    height: width
                    x: beside ? slice.width + (Config.pickerGap - width) / 2 : -width - 8
                    // Those at the ends of the screen stand one after the other, not on each other.
                    y: Math.max(8 + (digit - 1) * (height + 4) - slice.y, Math.min(row.height - 8 - height - (2 * root.middle - 1 - digit) * (height + 4) - slice.y, (slice.tall - height) / 2 - (shape.upper + shape.lower) / 4 * (beside ? 1 : -1)))
                    radius: Theme.radiusChip
                    color: Colors.glass
                    visible: opacity > 0
                    opacity: ShellState.altHeld && !root.editing && slice.ad > 0.5 && digit > 0 && digit < 2 * root.middle ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Motion.fast1
                        }
                    }
                    Label {
                        use: "key"
                        anchors.centerIn: parent
                        text: parent.digit
                        color: Colors.glassBright
                    }
                }
            }
        }

        // While a frame is moved: the open picture straightens and grows out to the left until all of it shows, as tall as
        // before. The others and the words keep their slant and make a little room.
        // The bright part is what the screen shows.
        Image {
            id: whole
            readonly property real aspect: root.info ? root.info.w / root.info.h : 1.6
            visible: false
            source: root.editing || row.wide > 0 ? "file://" + root.selected : ""
            sourceSize.width: Math.round(root.ribbon * 2)
            asynchronous: true
            cache: false
        }
        ShaderEffect {
            id: view
            function mix(a, b) {
                return a + (b - a) * row.wide;
            }
            readonly property real most: Math.min(row.photo * whole.aspect, root.screenW - Config.pickerGap - 48)
            // The same part and size as in the ribbon, to begin with.
            readonly property var lies: root.lies(root.selected)
            readonly property real k: lies[0]
            property vector2d centre: Qt.vector2d(mix(lies[1], 0.5), mix(lies[2], 0.5))
            property vector2d drawn: Qt.vector2d(mix(k, most), mix(k, most) / whole.aspect)
            property vector2d body: Qt.vector2d(mix(row.width, most), mix(row.photo, most / whole.aspect))
            property vector2d full: Qt.vector2d(width, height)
            readonly property var crop: root.info && root.lastFrame ? Frame.crop(root.info.w, root.info.h, root.screenW, root.screenH, root.lastFrame) : [0, 0, 1, 1]
            property vector4d shows: Qt.vector4d(crop[0], crop[1], crop[2], crop[3])
            property real upper: Theme.tanChosen * width * (1 - row.wide)
            property real lower: upper
            property real amount: row.wide
            property real radius: Theme.radiusPiece
            property var source: whole
            visible: row.wide > 0
            width: body.x
            height: body.y + upper
            // A wide one keeps its right end, a narrow one its middle.
            x: Math.min(row.width - width, (row.width - width) / 2)
            y: row.photoY + (row.photo - height) / 2 + (row.width / 2 - x - width / 2) * Theme.tanChosen * (1 - row.wide)
            fragmentShader: Qt.resolvedUrl("../components/shaders/crop.frag.qsb")
            MouseArea {
                anchors.fill: parent
                enabled: root.editing
                property point last
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: m => last = Qt.point(m.x, m.y)
                // The bright part follows the pointer.
                onPositionChanged: m => {
                    const dx = m.x - last.x, dy = m.y - last.y;
                    root.setFrame(root.frame.x + dx / view.drawn.x, root.frame.y + dy / view.drawn.y, root.frame.zoom);
                    last = Qt.point(m.x, m.y);
                }
                // The part beside the ribbon is outside of the panel's own wheel handler.
                onWheel: w => root.zoom(w.angleDelta.y || w.angleDelta.x)
            }
        }

        // Where the chosen picture is among them all: a slim piece between the picture and its words.
        Item {
            id: rail
            readonly property int many: root.order.length
            readonly property int thick: 10
            // Above the piece with the words, whose upright box reaches over the lower end of the bar.
            z: 1
            width: row.width
            height: thick
            y: row.photoY + row.photo + row.seam
            visible: many > 0
            opacity: 1 - row.wide
            Rail {
                // On its side, the first one at the right: that end is the upper one, as the first picture is.
                anchors.centerIn: parent
                width: rail.thick
                height: rail.width
                rotation: 90
                slant: -Theme.tanChosen
                enabled: !root.editing
                share: 1 / Math.max(1, rail.many)
                // From the last one on to the first it goes back over the whole way.
                at: {
                    const n = rail.many, p = n ? (row.pos % n + n) % n : 0;
                    return p > n - 1 ? n - p : p / Math.max(1, n - 1);
                }
                onAsked: t => {
                    const n = rail.many, d = t * (n - 1) - (row.goal % n + n) % n;
                    // The short way round.
                    root.scroll(!root.circle || Math.abs(d) <= n / 2 ? d : d - Math.sign(d) * n);
                }
                onReleased: root.rest()
            }
        }

        // The words of the chosen picture, on their own piece: nothing lies on the picture.
        Item {
            id: plaque
            readonly property real slant: Theme.tanChosen
            // The words lean with the piece, or stand level in it.
            readonly property real lean: Config.pickerLean ? slant : 0
            // How far a cut is from its middle at the ends of the piece.
            readonly property real rise: slant * width / 2
            y: (row.height + row.openHeight - row.seam) / 2 - height + row.drop
            width: row.width
            height: words.height + 34 + (lean ? 0 : rise * 1.3)
            Behavior on height {
                enabled: row.slide
                Glide {}
            }
            Piece {
                // On its side: its slanted ends are the upper and the lower one.
                anchors.centerIn: parent
                width: parent.height
                height: parent.width
                rotation: 90
                before: -plaque.slant
                // Dense while pictures go by behind it.
                color: Colors.alpha(Colors.glass, Math.min(1, Colors.glass.a + Math.abs(row.pos - Math.round(row.pos)) * 2))
            }
            MouseArea {
                anchors.fill: parent
            }
        }
        Column {
            id: words
            x: root.side
            width: row.width - 2 * root.side
            // Level words stand lower, as both cuts do at the side where the lines begin.
            y: plaque.y + (plaque.height - height + (plaque.lean ? -4 : plaque.rise)) / 2
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(1, 0, 0, 0, -plaque.lean, 1, 0, plaque.lean * words.width / 2, 0, 0, 1, 0, 0, 0, 0, 1)
            }
            spacing: 6
            Field {
                id: folder
                property bool asked: false
                // What the field does not take (enter, backspace when empty) must not act on the ribbon.
                visible: asked && !root.editing
                width: parent.width
                implicitHeight: 34
                prompt: "f"
                text: Config.wallpaperDirectory
                // Hidden with the focus in it, it would leave the panel without keys.
                input.onActiveFocusChanged: if (!input.activeFocus && asked) {
                    asked = false;
                    Qt.callLater(root.forceActiveFocus);
                }
                onAccepted: {
                    root.facts = {};
                    Config.wallpaperDirectory = text;
                    Wallpapers.warmMaps();
                    root.forceActiveFocus();
                }
                Keys.onPressed: event => event.accepted = event.key !== Qt.Key_Alt
                Keys.onEscapePressed: {
                    text = Config.wallpaperDirectory;
                    root.forceActiveFocus();
                }
            }
            Field {
                id: filter
                property bool asked: false
                visible: (asked || text !== "") && !root.editing && !folder.visible
                width: parent.width
                implicitHeight: 34
                prompt: "/"
                altKeys: root.handleKey
                input.onActiveFocusChanged: if (!input.activeFocus)
                    asked = false
                onAccepted: root.forceActiveFocus()
                // The arrows browse while a name is typed.
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Down || event.key === Qt.Key_Up)
                        root.move(event.key === Qt.Key_Down ? 1 : -1);
                    event.accepted = event.key !== Qt.Key_Alt;
                }
                Keys.onEscapePressed: {
                    text = "";
                    root.forceActiveFocus();
                }
            }
            Item {
                width: parent.width
                height: heading.height
                Label {
                    id: heading
                    width: parent.width - swatches.width - 16
                    text: root.selected ? root.title(root.selected) : root.paths.length ? Tr.t("wallpaper.noMatch") : Tr.t("wallpaper.none")
                    font.pixelSize: Math.round(28 * Config.textScale)
                    weight: Font.Bold
                    font.letterSpacing: -0.5
                    color: Colors.glassInk
                }
                // The colors that can lead the palette.
                Row {
                    id: swatches
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    visible: !root.editing
                    Repeater {
                        model: root.info?.leads ?? []
                        Rectangle {
                            id: swatch
                            required property int index
                            required property string modelData
                            readonly property bool on: modelData === root.lead
                            width: on ? 34 : 16
                            height: 16
                            radius: Theme.radiusChip
                            // The accent it gives, not the raw color of the picture.
                            color: Colors.accentFor(Qt.color(modelData))
                            border.width: 1
                            border.color: Colors.alpha(Colors.glassInk, on ? 0.75 : 0.25)
                            Behavior on width {
                                NumberAnimation {
                                    duration: Motion.moderate1
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.standard
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setLead(swatch.index)
                            }
                        }
                    }
                }
            }
            // Each fact has its own place, so only its text changes from picture to picture.
            Item {
                width: parent.width
                height: factRow.height
                Row {
                    id: factRow
                    visible: !root.editing
                    Repeater {
                        model: [!root.selected ? "" : Tr.t("count.of", {
                                n: root.places[root.selected] + 1,
                                all: root.order.length
                            }) + (root.family < 0 ? "" : " " + Tr.t("wallpaper.family." + Picture.families[root.family][0])), root.info ? `${root.info.w} × ${root.info.h}` : "", root.moving(root.selected) ? Tr.t("wallpaper.video") : "", !root.selected ? "" : root.ownShader ? Tr.t("wallpaper.how." + root.ownShader) : Tr.t("wallpaper.usual"), root.ownEffect ? Tr.t("wallpaper.moves." + root.ownEffect) : "", root.inUse ? Tr.t("state.inUse") : ""]
                        Label {
                            required property int index
                            required property string modelData
                            width: words.width * [0.25, 0.24, 0.23, 0.28][index]
                            // The last one ends below the colors.
                            horizontalAlignment: index === 3 ? Text.AlignRight : Text.AlignLeft
                            text: modelData || " "
                            color: Colors.glassDim
                        }
                    }
                }
                Label {
                    width: parent.width
                    visible: root.editing || !root.selected
                    text: root.editing ? Tr.t("wallpaper.frame", {
                        x: Math.round(root.frame.x * 100),
                        y: Math.round(root.frame.y * 100),
                        zoom: root.frame.zoom.toFixed(2)
                    }) : Config.wallpaperDirectory
                    color: Colors.glassDim
                }
            }
            // These words never change with the picture, so they keep their places. What changes is above.
            Flow {
                width: parent.width
                // Between the lines; WordKey keeps its neighbors apart.
                spacing: 8
                topPadding: 6
                Repeater {
                    model: root.editing ? [["h j k l", Tr.t("wallpaper.move")], ["shift", Tr.t("key.further")], ["+ −", Tr.t("wallpaper.zoom")], ["0", Tr.t("wallpaper.center"), () => root.setFrame(0.5, 0.5, 1)], ["enter", Tr.t("key.keep"), () => root.keepFrame()], ["esc", Tr.t("key.back"), () => root.frame = null]] : [["enter", Tr.t("wallpaper.set"), () => root.set(false)], ["space", Tr.t("wallpaper.setStay"), () => root.set(true)], ["e", Tr.t("wallpaper.adjust"), () => root.edit()], ["a", Tr.t("wallpaper.color"), () => root.setLead((root.info?.leads.indexOf(root.lead) ?? 0) + 1)], ["t", Tr.t("wallpaper.transition"), () => root.cycleShader(1)], ["x", Tr.t("wallpaper.effect"), () => root.cycleEffect(1)], ["/", Tr.t("key.find"), () => root.find()], ["1-7", Tr.t("wallpaper.byColor"), () => root.nextFamily()], ["?", root.more ? Tr.t("key.less") : Tr.t("key.more"), () => root.more = !root.more]].concat(root.more ? [["j k", Tr.t("key.browse")], ["alt 1-9", Tr.t("key.goTo")], ["g G", Tr.t("key.ends")], ["r", Tr.t("key.random"), () => root.random()], ["m", Tr.t("wallpaper.mode"), () => root.toggleMode()], ["f", Tr.t("wallpaper.folder"), () => root.openFolder()], ["esc", Tr.t("key.close"), () => ShellState.close()]] : [])
                    WordKey {
                        required property var modelData
                        key: modelData[0]
                        words: modelData[1]
                        run: modelData[2] ?? null
                        rightPadding: 6
                    }
                }
            }
        }
    }
}
