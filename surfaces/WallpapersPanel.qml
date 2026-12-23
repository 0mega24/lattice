pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme
import qs.services
import qs.components
import "../components/frame.js" as Frame
import "../components/picture.js" as Picture

// Wallpapers: an upright strip of slanted pictures on the right edge, which slide under a fixed
// middle, so the desktop stays in view. The desktop does not
// change while browsing. Enter closes the panel and then sets the picture, so the transition has
// the whole screen; space sets it and stays. e opens the frame editor: which part of the picture
// the screen shows.
Item {
    id: root
    // The screen the frame is for.
    property real screenW: 1920
    property real screenH: 1080

    // The pictures grow with the screen, the words do not; the least width holds two actions.
    implicitWidth: Math.round(Math.min(Math.max(412 * Math.max(0.9, Math.min(1.3, screenH / 900)), 400 * Config.textScale), screenW - 2 * Theme.barInset))
    implicitHeight: screenH - Theme.barHeight - 2 * Theme.barInset
    readonly property real s: implicitWidth / 412
    readonly property int side: 18

    readonly property string thumbDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/lattice/slats"
    readonly property var shaders: ["", "outline", "colonies", "liquid", "wipe", "glitch", "crossfade"]

    // Every picture of the folder by name, and what scripts/thumbs says of each: { w, h, family, leads }.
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
    readonly property string lead: Wallpapers.leadFor(selected) || (info?.leads[0] ?? "")
    // Set after the panel has gone.
    property string pending: ""
    property bool more: false

    // The frame being edited, or null.
    property var frame: null
    readonly property bool editing: frame !== null

    function name(path) {
        return path.split("/").pop();
    }
    function title(path) {
        const words = name(path).replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ");
        return words.charAt(0).toUpperCase() + words.slice(1);
    }

    // A strip with enough pictures to fill both sides is a circle: `row.at` counts on past the ends,
    // so it turns the short way round. A short one is a line.
    readonly property bool circle: order.length > 6
    function move(by) {
        const n = order.length, i = ((row.at + by) % n + n) % n;
        if (!n)
            return;
        row.at = circle ? row.at + by : i;
        selected = order[i];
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
    // Moves the view by a part of its own size, so a step looks the same at any zoom.
    function nudge(dx, dy) {
        const c = Frame.crop(info.w, info.h, screenW, screenH, frame);
        setFrame(frame.x + dx * c[2], frame.y + dy * c[3], frame.zoom);
    }
    // Saves the frame; a centred one is just removed.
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
    function toggleMode() {
        Config.mode = Config.mode === "dark" ? "light" : "dark";
    }
    function random() {
        if (order.length > 1)
            move(steps((places[selected] + 1 + Math.floor(Math.random() * (order.length - 1))) % order.length));
    }

    function handleKey(event) {
        const k = event.key, shift = event.modifiers & Qt.ShiftModifier;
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
            filter.focusInput();
        else
            return false;
        return true;
    }
    Keys.onEscapePressed: event => {
        if (editing)
            frame = null;
        else
            event.accepted = false;
    }

    // The names come at once; the pictures and their facts as scripts/thumbs has them ready.
    FolderListModel {
        id: files
        folder: "file://" + Config.wallpaperDirectory
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.avif"]
        caseSensitive: false
        showDirs: false
        sortField: FolderListModel.Name
        onCountChanged: Qt.callLater(root.list)
        onStatusChanged: Qt.callLater(root.list)
    }
    function list() {
        if (files.status !== FolderListModel.Ready)
            return;
        const next = [];
        for (let i = 0; i < files.count; i++)
            next.push(files.get(i, "filePath"));
        const first = !paths.includes(selected);
        if (first && next.includes(Config.wallpaper))
            selected = Config.wallpaper;
        paths = next;
        if (next.some(p => !facts[p])) {
            thumbs.running = false;
            thumbs.running = true;
        }
    }
    Process {
        id: thumbs
        command: [Qt.resolvedUrl("../scripts/thumbs").toString().replace("file://", ""), root.thumbDir, Config.wallpaperDirectory]
        // Lines that come together are taken together.
        property var fresh: ({})
        function take() {
            root.facts = Object.assign({}, root.facts, fresh);
            fresh = {};
        }
        stdout: SplitParser {
            onRead: line => {
                const [size, colors, path] = line.split("\t");
                if (!path)
                    return;
                const [w, h] = size.split(" ").map(Number);
                const counted = colors.split(" ").map(c => ({
                            count: parseInt(c),
                            hex: c.slice(c.indexOf("#"))
                        }));
                thumbs.fresh[path] = {
                    w,
                    h,
                    family: Picture.family(counted),
                    leads: Picture.leads(counted)
                };
                Qt.callLater(thumbs.take);
            }
        }
    }

    WheelHandler {
        // A touchpad sends many small steps: one picture per full notch.
        property real turned: 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: w => {
            const d = w.angleDelta.y || w.angleDelta.x;
            if (root.editing) {
                root.setFrame(root.frame.x, root.frame.y, root.frame.zoom * Math.pow(1.05, d / 120));
                return;
            }
            turned += d;
            const n = Math.trunc(turned / 120);
            turned -= n * 120;
            if (n)
                root.move(-n);
        }
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.topMargin: 12
        anchors.bottomMargin: 14
        spacing: 0

        // The name and the filter; the folder takes their place while it is typed.
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.side
            Layout.rightMargin: root.side
            Layout.preferredHeight: 36
            Layout.fillHeight: false
            spacing: 8
            Label {
                text: root.editing ? "Edit frame" : "Wallpapers"
                visible: !folder.visible
                font.pixelSize: Theme.textLarge
                font.weight: Font.DemiBold
                Layout.rightMargin: 10
            }
            Item {
                Layout.fillWidth: true
                visible: !folder.visible
            }
            Field {
                id: folder
                property bool asked: false
                // What the field does not take (enter, backspace when empty) must not act on the row.
                visible: asked && !root.editing
                Layout.fillWidth: true
                implicitHeight: 32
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
                visible: !root.editing && !folder.visible
                Layout.preferredWidth: 170
                implicitHeight: 32
                prompt: "/"
                placeholder: "filter"
                onAccepted: root.forceActiveFocus()
                Keys.onPressed: event => event.accepted = event.key !== Qt.Key_Alt
                Keys.onEscapePressed: {
                    text = "";
                    root.forceActiveFocus();
                }
            }
        }

        // The colour families.
        RowLayout {
            Layout.leftMargin: root.side - 4
            Layout.preferredHeight: 28
            Layout.fillHeight: false
            visible: !root.editing
            spacing: 6
            Repeater {
                model: [["all", "", 0]].concat(Picture.families)
                Rectangle {
                    id: square
                    required property int index
                    required property var modelData
                    readonly property bool on: root.family === index - 1
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: Theme.radiusRow
                    color: "transparent"
                    border.width: on ? 1.5 : 0
                    border.color: Colors.ink
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: Theme.radiusChip
                        color: square.modelData[1] || "transparent"
                        opacity: square.on || squareMouse.containsMouse ? 1 : 0.8
                        // All: a corner of each family.
                        Grid {
                            visible: square.index === 0
                            anchors.fill: parent
                            columns: 2
                            spacing: 2
                            Repeater {
                                model: [0, 1, 3, 2]
                                Rectangle {
                                    required property int modelData
                                    width: 7
                                    height: 7
                                    radius: 2
                                    color: Picture.families[modelData][1]
                                }
                            }
                        }
                    }
                    MouseArea {
                        id: squareMouse
                        anchors.fill: parent
                        onContainsMouseChanged: familyText.hovered = containsMouse ? square.index : familyText.hovered === square.index ? -1 : familyText.hovered
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.family = square.index - 1
                    }
                }
            }
            // What the squares do: the one under the pointer, else the chosen one.
            Label {
                id: familyText
                Layout.leftMargin: 8
                readonly property int at: hovered >= 0 ? hovered : root.family + 1
                readonly property int count: root.paths.filter(p => root.facts[p]?.family === at - 1).length
                text: at === 0 ? "every main colour" : `mainly ${Picture.families[at - 1][0]}, ${count}`
                font.pixelSize: Theme.textSmall
                color: Colors.dim
                property int hovered: -1
            }
        }

        Item {
            id: stage
            clip: true
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 8

            // Slats placed by hand above and below a moving position. Widths, heights and places are given
            // for whole steps from the middle and mixed in between.
            Item {
                id: row
                anchors.fill: parent
                visible: !root.editing
                property int at: 0
                property real pos: at
                property bool slide: false
                Behavior on pos {
                    enabled: row.slide
                    NumberAnimation {
                        duration: Motion.slow1
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.enter
                    }
                }
                readonly property var widths: [368, 344, 330, 322, 322, 322]
                readonly property var heights: [214, 104, 84, 70, 70, 70]
                readonly property var middles: heights.map((h, i) => heights.slice(0, i).reduce((y, v, n) => y + (v + heights[n + 1]) / 2 + 10, 0))
                function between(list, d) {
                    const i = Math.min(list.length - 2, Math.floor(d));
                    return (list[i] + (list[i + 1] - list[i]) * (d - i)) * root.s;
                }
                // Where the strip ends: no picture shows on both sides at once.
                readonly property real reach: root.circle ? Math.min(4.5, root.order.length / 2) : 4.5
                Repeater {
                    model: root.paths
                    Item {
                        id: slot
                        required property string modelData
                        readonly property int place: root.places[modelData] ?? -1
                        // Steps from the middle.
                        readonly property real d: {
                            const n = root.order.length;
                            return place < 0 ? 99 : !root.circle ? place - row.pos : ((place - row.pos + n / 2) % n + n) % n - n / 2;
                        }
                        readonly property real ad: Math.abs(d)
                        readonly property real lift: Math.max(0, 1 - ad)
                        visible: ad < row.reach
                        opacity: Math.min(1, (row.reach - ad) * 2)
                        width: visible ? row.between(row.widths, ad) : 0
                        height: visible ? row.between(row.heights, ad) : 0
                        x: (row.width - width) / 2
                        y: row.height / 2 + (visible ? Math.sign(d) * row.between(row.middles, ad) : 0) - height / 2
                        z: 10 - ad
                        Image {
                            id: picture
                            visible: false
                            asynchronous: true
                            // Far slats load nothing; a picture comes when its facts say it is built.
                            source: slot.ad < 6 && root.facts[slot.modelData] ? "file://" + root.thumbDir + "/" + Qt.md5(slot.modelData) + ".jpg" : ""
                        }
                        ShaderEffect {
                            readonly property real scale0: Math.max(row.widths[0] * root.s / 960, (row.heights[0] * root.s + slant) / 600)
                            property real margin: 40 * root.s
                            property real slant: slot.width * Math.tan(5 * Math.PI / 180)
                            property vector2d full: Qt.vector2d(width, height)
                            property vector2d body: Qt.vector2d(slot.width, slot.height)
                            property vector2d drawn: Qt.vector2d(960 * scale0, 600 * scale0)
                            property real corner: Theme.inner(Theme.radiusPanel, 4)
                            property real lift: slot.lift
                            property real hover: slotMouse.containsMouse ? 1 : 0
                            property real place: slot.y + y
                            property real span: stage.height
                            property var source: picture
                            Behavior on hover {
                                NumberAnimation {
                                    duration: Motion.fast2
                                }
                            }
                            visible: picture.status === Image.Ready
                            anchors.centerIn: parent
                            width: slot.width + 2 * margin
                            height: slot.height + slant + 2 * margin
                            fragmentShader: Qt.resolvedUrl("../components/shaders/strip.frag.qsb")
                        }
                        Rectangle {
                            visible: slot.modelData === Config.wallpaper
                            opacity: Math.max(0, Math.min(1, slot.y / stage.height / 0.14, (stage.height - slot.y - slot.height) / stage.height / 0.14))
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 14
                            anchors.bottomMargin: 8
                            width: used.implicitWidth + 16
                            height: 22
                            radius: Theme.radiusChip
                            color: Qt.rgba(0, 0, 0, 0.6)
                            Label {
                                id: used
                                anchors.centerIn: parent
                                text: "In use"
                                font.pixelSize: Theme.textSmall
                                color: "white"
                            }
                        }
                        MouseArea {
                            id: slotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: slot.modelData === root.selected ? root.set(false) : root.move(root.steps(slot.place))
                        }
                    }
                }
                Label {
                    anchors.centerIn: parent
                    visible: !root.order.length
                    text: root.paths.length ? "no picture matches" : "no images in " + Config.wallpaperDirectory
                    color: Colors.dim
                }
            }

            // The whole picture; the bright part is what the screen shows.
            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: root.side
                anchors.rightMargin: root.side
                visible: root.editing
                spacing: 16
                Image {
                    id: whole
                    readonly property real aspect: root.info ? root.info.w / root.info.h : 1.6
                    readonly property var crop: root.editing ? Frame.crop(root.info.w, root.info.h, root.screenW, root.screenH, root.frame) : [0, 0, 1, 1]
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredHeight: Math.min(stage.height * 0.7, (stage.width - 2 * root.side) / aspect)
                    Layout.preferredWidth: Layout.preferredHeight * aspect
                    source: root.editing ? "file://" + root.selected : ""
                    sourceSize.width: Math.round(root.width * 1.5)
                    asynchronous: true
                    clip: true
                    // One border wide enough to cover the rest of the picture.
                    Rectangle {
                        readonly property real wide: whole.width + whole.height
                        x: whole.crop[0] * whole.width - wide
                        y: whole.crop[1] * whole.height - wide
                        width: whole.crop[2] * whole.width + 2 * wide
                        height: whole.crop[3] * whole.height + 2 * wide
                        color: "transparent"
                        border.width: wide
                        border.color: Qt.rgba(0, 0, 0, 0.62)
                    }
                    Rectangle {
                        x: whole.crop[0] * whole.width
                        y: whole.crop[1] * whole.height
                        width: whole.crop[2] * whole.width
                        height: whole.crop[3] * whole.height
                        radius: Theme.mini
                        color: "transparent"
                        border.width: Theme.focusWidth
                        border.color: Colors.accent
                    }
                    MouseArea {
                        anchors.fill: parent
                        property point last
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: m => last = Qt.point(m.x, m.y)
                        // The bright part follows the pointer.
                        onPositionChanged: m => {
                            root.setFrame(root.frame.x + (m.x - last.x) / width, root.frame.y + (m.y - last.y) / height, root.frame.zoom);
                            last = Qt.point(m.x, m.y);
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                        Layout.fillWidth: true
                        text: "The bright part is what the screen shows. Drag it, scroll to zoom, or use the keys below."
                        wrapMode: Text.Wrap
                        color: Colors.dim
                    }
                    Label {
                        Layout.fillWidth: true
                        text: root.editing ? `Across ${Math.round(root.frame.x * 100)} %, down ${Math.round(root.frame.y * 100)} %, zoom ${root.frame.zoom.toFixed(2)}` : ""
                        color: Colors.faint
                    }
                }
            }

            // The fixed middle that the pictures slide under.
            Rectangle {
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: 44
                radius: 1.5
                color: Colors.accent
                visible: !root.editing && root.order.length > 0
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.side
            Layout.rightMargin: root.side
            Layout.topMargin: 12
            Layout.preferredHeight: 48
            Layout.fillHeight: false
            spacing: 2
            ColumnLayout {
                spacing: 0
                Label {
                    Layout.fillWidth: true
                    text: root.selected ? root.title(root.selected) : "No picture"
                    font.pixelSize: Theme.textTitle
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    text: !root.selected ? "" : [`${root.places[root.selected] + 1} of ${root.order.length}`, root.info ? `${root.info.w} × ${root.info.h}` : "", root.inUse ? "in use" : ""].filter(t => t).join(", ")
                    font.pixelSize: Theme.textSmall
                    color: Colors.faint
                }
            }
            // The colours that can lead the palette.
            Row {
                spacing: 5
                visible: !root.editing
                Repeater {
                    model: root.info?.leads ?? []
                    Rectangle {
                        id: swatch
                        required property int index
                        required property string modelData
                        width: 34
                        height: 26
                        radius: Theme.radiusRow
                        color: "transparent"
                        border.width: modelData === root.lead ? 1.5 : 0
                        border.color: Colors.ink
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 3
                            radius: Theme.radiusChip
                            // The accent it gives, not the raw colour of the picture.
                            color: Colors.accentFor(Qt.color(swatch.modelData))
                            border.width: 1
                            border.color: Colors.alpha(Colors.ink, 0.12)
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setLead(swatch.index)
                        }
                    }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.side - 8
            Layout.rightMargin: root.side - 8
            Layout.topMargin: 6
            Layout.fillHeight: false
            columns: 2
            uniformCellWidths: true
            columnSpacing: 0
            rowSpacing: 0
            Action {
                Layout.fillWidth: true
                visible: !root.editing
                enabled: root.selected !== ""
                key: "t"
                words: "Transition"
                value: root.ownShader || "auto"
                reserve: "crossfade"
                onRun: root.cycleShader(1)
            }
            Action {
                Layout.fillWidth: true
                visible: !root.editing
                enabled: root.selected !== ""
                key: "a"
                words: "Accent"
                value: root.info?.leads.length ? `${root.info.leads.indexOf(root.lead) + 1} of ${root.info.leads.length}` : ""
                onRun: root.setLead((root.info?.leads.indexOf(root.lead) ?? 0) + 1)
            }
            Action {
                Layout.fillWidth: true
                visible: !root.editing
                enabled: root.selected !== ""
                key: "e"
                words: "Edit frame"
                onRun: root.edit()
            }
            Action {
                Layout.fillWidth: true
                visible: !root.editing
                enabled: root.selected !== ""
                key: "r"
                words: "Random"
                onRun: root.random()
            }
            Action {
                Layout.fillWidth: true
                visible: !root.editing
                key: "m"
                words: "Mode"
                value: Config.mode
                reserve: "light"
                onRun: root.toggleMode()
            }
            Action {
                Layout.fillWidth: true
                visible: !root.editing
                key: "f"
                words: "Folder"
                onRun: root.openFolder()
            }
            Action {
                Layout.fillWidth: true
                visible: root.editing
                key: "0"
                words: "Centre"
                onRun: root.setFrame(0.5, 0.5, 1)
            }
            Action {
                Layout.fillWidth: true
                visible: root.editing
                key: "esc"
                words: "Back"
                onRun: root.frame = null
            }
        }

        Button {
            Layout.fillWidth: true
            Layout.leftMargin: root.side
            Layout.rightMargin: root.side
            Layout.topMargin: 8
            kind: "primary"
            text: root.editing ? "Keep this frame" : root.inUse ? "Close" : "Set wallpaper"
            enabled: root.selected !== ""
            onClicked: root.editing ? root.keepFrame() : root.set(false)
        }

        KeyHints {
            Layout.fillWidth: true
            Layout.leftMargin: root.side
            Layout.rightMargin: root.side
            Layout.topMargin: 12
            keys: root.editing ? [["h j k l", "move"], ["shift", "further"], ["+ −", "zoom"], ["0", "centre"], ["enter", "keep"], ["esc", "back"]] : root.more ? [["j k", "browse"], ["g G", "first, last"], ["enter", "set and close"], ["space", "set, stay here"], ["1-7", "colour family"], ["/", "filter"], ["f", "folder"], ["t a e r m", "as lit above"], ["?", "fewer"], ["esc", "close"]] : [["enter", "set"], ["space", "set, stay here"], ["?", "all keys"], ["esc", "close"]]
            run: ({
                    "enter": () => root.editing ? root.keepFrame() : root.set(false),
                    "space": () => root.set(true),
                    "?": () => root.more = !root.more,
                    "/": () => filter.focusInput(),
                    "f": () => root.openFolder(),
                    "esc": () => root.editing ? root.frame = null : ShellState.close()
                })
        }
    }

    // A word that does something, with its key lit in it and the present value after it.
    component Action: Rectangle {
        id: act
        property string key
        property string words
        property string value: ""
        property string reserve: ""
        signal run
        implicitWidth: content.implicitWidth + 16
        implicitHeight: 32
        radius: Theme.radiusRow
        opacity: enabled ? 1 : 0.45
        color: actMouse.containsMouse ? Colors.layer2 : "transparent"
        Row {
            id: content
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7
            KeyChip {
                anchors.verticalCenter: parent.verticalCenter
                visible: !label.has
                key: act.key
            }
            KeyText {
                id: label
                words: act.words
                key: act.key
                color: actMouse.containsMouse ? Colors.ink : Colors.dim
            }
            Label {
                visible: act.value !== ""
                text: act.value
                color: Colors.faint
                reserve: act.reserve
                horizontalAlignment: Text.AlignLeft
            }
        }
        MouseArea {
            id: actMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: act.run()
        }
    }
}
