pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.theme
import qs.services
import qs.components
import "../components/frame.js" as Frame

// Wallpapers, picked on the desktop itself: pick, tune, done. The cards float
// near the middle of the screen with no panel, and the desktop behind them
// changes to the selected wallpaper with its transition (no recolour until
// applied). Enter applies and closes, space applies and stays, e tunes where
// the image sits on screen (enter saves, applies and closes), esc puts back
// the one in use. f, /, t, m and ? show the folder, filter and details.
PanelWindow {
    id: root
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    // Not "quickshell-…": Shale blurs those, and the preview must stay sharp.
    WlrLayershell.namespace: "lattice-wallpapers"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    readonly property string thumbDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/lattice/thumbs/"
    readonly property var exts: ["png", "jpg", "jpeg", "webp", "avif"]
    readonly property var shaders: ["", "outline", "colonies", "liquid", "wipe", "glitch", "crossfade"]
    readonly property real cardW: Math.min(420, width * 0.2)
    readonly property real cardH: cardW * 10 / 16
    // Neighbours are this size of the selected card, at one gap from each other.
    readonly property real small: 0.6
    readonly property real cardGap: 16
    readonly property string selected: carousel.currentIndex >= 0 && carousel.currentIndex < files.count ? files.get(carousel.currentIndex, "filePath") : ""
    readonly property string selectedName: selected.split("/").pop()
    // The selected image's own transition, or "" for the default.
    readonly property string ownShader: (Config.wallpaperTransitions[selectedName] ?? Config.wallpaperTransitions[selected] ?? {}).shader ?? ""
    readonly property bool outline: (ownShader || Config.wallpaperTransition.shader) === "outline"
    // The dark edge around text on the wallpaper, as on the desktop widgets.
    readonly property color edge: Qt.rgba(0, 0, 0, 0.7)
    // The probe's result for `path`: size and dominant colours.
    property var info: ({
            size: "",
            colors: [],
            w: 0,
            h: 0,
            path: ""
        })
    property bool thumbsReady: false
    // Palette, transition, mode and size under the name (? t m).
    property bool details: false
    property bool tuning: false
    readonly property var frame: Wallpapers.tuning

    function close() {
        Wallpapers.tuning = null;
        Wallpapers.preview = "";
        ShellState.wallpapers = false;
        if (ShellState.wallpapersFrom) {
            ShellState.open(ShellState.wallpapersFrom);
            ShellState.wallpapersFrom = "";
        }
    }
    function apply(stay) {
        if (!selected)
            return;
        // The preview is already on screen with its transition: this only makes it stick.
        Config.wallpaper = selected;
        if (!stay)
            close();
    }
    function cycleShader() {
        const next = shaders[(shaders.indexOf(ownShader) + 1) % shaders.length];
        const all = Object.assign({}, Config.wallpaperTransitions);
        delete all[selected];
        if (next)
            all[selectedName] = Object.assign({}, all[selectedName] ?? {}, {
                shader: next
            });
        else
            delete all[selectedName];
        Config.wallpaperTransitions = all;
        if (next === "outline")
            Wallpapers.ensureMap(selected, true);
    }
    function placeOnCurrent() {
        let at = 0;
        for (let i = 0; i < files.count; i++)
            if (files.get(i, "filePath") === Config.wallpaper)
                at = i;
        carousel.jump(at);
    }

    // Tuning starts from the saved frame and shows each change live on the desktop.
    function startTune() {
        if (!selected)
            return;
        if (settle.running) {
            settle.stop();
            settle.triggered();
        }
        const saved = Wallpapers.frameFor(selected) ?? {};
        Wallpapers.tuning = {
            path: selected,
            x: saved.x ?? 0.5,
            y: saved.y ?? 0.5,
            zoom: saved.zoom ?? 1
        };
        tuning = true;
    }
    function setFrame(x, y, zoom) {
        // Until the probe has the image size, nothing can be kept inside it.
        if (info.path !== selected)
            return;
        const f = Frame.clamp(info.w, info.h, width, height, {
            x,
            y,
            zoom
        });
        Wallpapers.tuning = {
            path: selected,
            x: f.x,
            y: f.y,
            zoom: f.zoom
        };
    }
    // Moves the view by a part of its own size, so a step looks the same at any zoom.
    function nudge(dx, dy) {
        if (info.path !== selected)
            return;
        const c = Frame.crop(info.w, info.h, width, height, frame);
        setFrame(frame.x + dx * c[2], frame.y + dy * c[3], frame.zoom);
    }
    // Saves the frame (a centred one is just removed), applies and closes.
    function finishTune() {
        const all = Object.assign({}, Config.wallpaperFrames);
        delete all[selected];
        const f = frame;
        if (f.zoom === 1 && Math.abs(f.x - 0.5) < 1e-6 && Math.abs(f.y - 0.5) < 1e-6)
            delete all[selectedName];
        else
            all[selectedName] = {
                x: Math.round(f.x * 1000) / 1000,
                y: Math.round(f.y * 1000) / 1000,
                zoom: Math.round(f.zoom * 1000) / 1000
            };
        Config.wallpaperFrames = all;
        apply(false);
    }
    function cancelTune() {
        Wallpapers.tuning = null;
        tuning = false;
    }

    onSelectedChanged: settle.restart()
    // Closed any way (the bind again, IPC): never leave a preview behind.
    Component.onDestruction: {
        Wallpapers.tuning = null;
        Wallpapers.preview = "";
    }
    // Browsing fast must not decode every image it passes.
    Timer {
        id: settle
        interval: 300
        onTriggered: {
            Wallpapers.preview = root.selected === Config.wallpaper ? "" : root.selected;
            if (!root.selected)
                return;
            // Its outline map, built now if missing, so the next change to it can use it.
            if (root.outline)
                Wallpapers.ensureMap(root.selected, true);
            probe.path = root.selected;
            probe.command = ["magick", root.selected, "-format", "%w %h\n", "-write", "info:-", "-resize", "96x96", "+dither", "-colors", "6", "-format", "%c", "histogram:info:-"];
            probe.running = true;
        }
    }
    // Size and the dominant colours of the selected image.
    Process {
        id: probe
        property string path: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const [w, h] = (lines.shift() ?? "").split(" ");
                const colors = lines.map(l => {
                    const m = l.match(/^\s*(\d+):.*(#[0-9A-Fa-f]{6})/);
                    return m ? {
                        count: Number(m[1]),
                        hex: m[2]
                    } : null;
                }).filter(c => c).sort((a, b) => b.count - a.count).map(c => c.hex);
                root.info = {
                    size: w && h ? w + " × " + h : "",
                    colors,
                    w: Number(w) || 0,
                    h: Number(h) || 0,
                    path: w && h ? probe.path : ""
                };
            }
        }
    }
    // 640 px thumbnails, keyed by the md5 of the image path, built once per image.
    Process {
        id: thumbs
        running: true
        command: ["sh", "-c", 'mkdir -p "$1" && cd "$2" || exit 0
for f in *; do
  case "$(printf %s "$f" | tr A-Z a-z)" in *.png|*.jpg|*.jpeg|*.webp|*.avif) ;; *) continue ;; esac
  t="$1/$(printf %s "$PWD/$f" | md5sum | cut -c1-32).jpg"
  [ -e "$t" ] || nice magick "$f[0]" -thumbnail 640x400^ -gravity center -extent 640x400 -quality 85 "$t" 2>/dev/null
done', "sh", root.thumbDir, Config.wallpaperDirectory]
        onExited: root.thumbsReady = true
    }

    FolderListModel {
        id: files
        folder: "file://" + Config.wallpaperDirectory
        nameFilters: root.exts.map(e => "*" + filter.text + "*." + e)
        caseSensitive: false
        showDirs: false
        sortField: FolderListModel.Name
        property bool placed: false
        // The listing arrives in steps: place once it has stopped growing.
        onCountChanged: if (!placed)
            placeTimer.restart()
    }

    Timer {
        id: placeTimer
        interval: 60
        onTriggered: {
            files.placed = true;
            root.placeOnCurrent();
        }
    }

    // Picking: a click beside the cards closes. Tuning: drag moves the image, the wheel zooms.
    MouseArea {
        anchors.fill: parent
        property point last
        cursorShape: root.tuning ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
        onPressed: m => last = Qt.point(m.x, m.y)
        onPositionChanged: m => {
            if (!root.tuning || root.info.path !== root.selected)
                return;
            const c = Frame.crop(root.info.w, root.info.h, root.width, root.height, root.frame);
            // The image follows the pointer, so the view moves the other way.
            root.setFrame(root.frame.x - (m.x - last.x) / root.width * c[2], root.frame.y - (m.y - last.y) / root.height * c[3], root.frame.zoom);
            last = Qt.point(m.x, m.y);
        }
        onClicked: if (!root.tuning)
            root.close()
        onWheel: w => {
            const up = (w.angleDelta.y || w.angleDelta.x) > 0;
            if (root.tuning)
                root.setFrame(root.frame.x, root.frame.y, root.frame.zoom * (up ? 1.05 : 1 / 1.05));
            else
                carousel.move(up ? -1 : 1);
        }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            const k = event.key, shift = event.modifiers & Qt.ShiftModifier;
            if (root.tuning) {
                const step = shift ? 0.25 : 0.05;
                if (k === Qt.Key_Escape)
                    root.cancelTune();
                else if (k === Qt.Key_Left || k === Qt.Key_H)
                    root.nudge(-step, 0);
                else if (k === Qt.Key_Right || k === Qt.Key_L)
                    root.nudge(step, 0);
                else if (k === Qt.Key_Up || k === Qt.Key_K)
                    root.nudge(0, -step);
                else if (k === Qt.Key_Down || k === Qt.Key_J)
                    root.nudge(0, step);
                else if (k === Qt.Key_Plus || k === Qt.Key_Equal)
                    root.setFrame(root.frame.x, root.frame.y, root.frame.zoom * 1.1);
                else if (k === Qt.Key_Minus)
                    root.setFrame(root.frame.x, root.frame.y, root.frame.zoom / 1.1);
                else if (k === Qt.Key_0)
                    root.setFrame(0.5, 0.5, 1);
                else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                    root.finishTune();
                else
                    return;
                event.accepted = true;
                return;
            }
            if (k === Qt.Key_Escape)
                root.close();
            else if (k === Qt.Key_Left || k === Qt.Key_H)
                carousel.move(-1);
            else if (k === Qt.Key_Right || k === Qt.Key_L)
                carousel.move(1);
            else if (k === Qt.Key_Home || k === Qt.Key_G && !shift)
                carousel.currentIndex = 0;
            else if (k === Qt.Key_End || k === Qt.Key_G)
                carousel.currentIndex = files.count - 1;
            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                root.apply(false);
            else if (k === Qt.Key_Space)
                root.apply(true);
            else if (k === Qt.Key_E)
                root.startTune();
            else if (k === Qt.Key_T) {
                root.cycleShader();
                root.details = true;
            } else if (k === Qt.Key_M) {
                Config.mode = Config.mode === "dark" ? "light" : "dark";
                root.details = true;
            } else if (k === Qt.Key_R && files.count > 1)
                carousel.currentIndex = (carousel.currentIndex + 1 + Math.floor(Math.random() * (files.count - 1))) % files.count;
            else if (k === Qt.Key_F)
                folder.focusInput();
            else if (event.text === "?")
                root.details = !root.details;
            else if (event.text === "/")
                filter.focusInput();
            else
                return;
            event.accepted = true;
        }
    }

    // A faint band behind the cards so they and the text read on any wallpaper.
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.cardH * 3
        opacity: root.tuning ? 0 : 1
        Behavior on opacity {
            Anim {}
        }
        gradient: Gradient {
            GradientStop {
                position: 0
                color: "transparent"
            }
            GradientStop {
                position: 0.5
                color: Colors.alpha(Colors.ground, 0.35)
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
    }

    // Folder and filter: only while typing in them, or while a filter is set.
    RowLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: carousel.top
        anchors.bottomMargin: Theme.pad
        spacing: Theme.gap
        visible: !root.tuning
        Field {
            id: folder
            visible: input.activeFocus
            Layout.preferredWidth: 420
            implicitHeight: 32
            prompt: "f"
            text: Config.wallpaperDirectory
            onAccepted: {
                Config.wallpaperDirectory = text;
                files.placed = false;
                Wallpapers.warmMaps();
                keys.forceActiveFocus();
            }
            Keys.onEscapePressed: {
                text = Config.wallpaperDirectory;
                keys.forceActiveFocus();
            }
        }
        Field {
            id: filter
            visible: input.activeFocus || text !== ""
            Layout.preferredWidth: 280
            implicitHeight: 32
            prompt: "/"
            placeholder: "filter by name"
            onAccepted: keys.forceActiveFocus()
            Keys.onEscapePressed: {
                text = "";
                keys.forceActiveFocus();
            }
        }
    }

    // Cards placed by hand around a moving position, so the gaps stay
    // equal while they grow and shrink.
    Item {
        id: carousel
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.cardH + 2 * Theme.pad
        opacity: root.tuning ? 0 : 1
        visible: opacity > 0
        Behavior on opacity {
            Anim {}
        }
        property int currentIndex: 0
        property real pos: 0
        property bool animate: false
        onCurrentIndexChanged: pos = currentIndex
        Behavior on pos {
            enabled: carousel.animate
            NumberAnimation {
                duration: Motion.moderate2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.standard
            }
        }
        function move(delta) {
            if (files.count)
                currentIndex = Math.max(0, Math.min(files.count - 1, currentIndex + delta));
        }
        // Opens on a card without the slide.
        function jump(i) {
            animate = false;
            currentIndex = i;
            pos = i;
            animate = true;
        }
        // Centre of the card at distance d from the selected one.
        function offset(d) {
            const a = root.cardW * (1 + root.small) / 2 + root.cardGap;
            const ad = Math.abs(d);
            return ad <= 1 ? d * a : Math.sign(d) * (a + (ad - 1) * (root.cardW * root.small + root.cardGap));
        }
        Repeater {
            model: files
            Item {
                id: slot
                required property int index
                required property url fileUrl
                required property string filePath
                readonly property real d: index - carousel.pos
                readonly property real ad: Math.abs(d)
                readonly property bool near: ad < 6
                readonly property bool current: index === carousel.currentIndex
                readonly property real k: ad < 1 ? 1 - (1 - root.small) * ad : root.small
                property bool useThumb: true
                visible: near && x + width > 0 && x < carousel.width
                width: root.cardW * k
                height: root.cardH * k
                x: carousel.width / 2 + carousel.offset(d) - width / 2
                y: (carousel.height - height) / 2
                z: 100 - Math.round(ad * 10)
                opacity: ad <= 1 ? 1 : Math.max(0, 1 - 0.25 * (ad - 1))
                Connections {
                    target: root
                    function onThumbsReadyChanged() {
                        slot.useThumb = true;
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusPanel
                    color: "transparent"
                    // A thin light ring around the selected image, readable on any wallpaper.
                    border.width: slot.current ? Theme.focusWidth : 0
                    border.color: Qt.rgba(1, 1, 1, 0.85)
                    ClippingRectangle {
                        anchors.fill: parent
                        anchors.margins: slot.current ? Theme.focusWidth + 3 : 0
                        radius: Theme.inner(Theme.radiusPanel, anchors.margins)
                        color: Colors.layer2
                        Image {
                            anchors.fill: parent
                            // Far cards load nothing.
                            source: !slot.near ? "" : slot.useThumb ? "file://" + root.thumbDir + Qt.md5(slot.filePath) + ".jpg" : slot.fileUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            sourceSize: Qt.size(640, 400)
                            // No thumbnail yet: the original until the thumbnails are built.
                            onStatusChanged: if (status === Image.Error && slot.useThumb)
                                slot.useThumb = false
                        }
                    }
                    // Hover lightens a card you can pick.
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: "white"
                        opacity: cardMouse.containsMouse && !slot.current ? 0.08 : 0
                    }
                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: slot.current ? root.apply(false) : carousel.currentIndex = slot.index
                    }
                }
            }
        }
    }

    // The name, one line of facts, and the details on ? t m.
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: carousel.bottom
        anchors.topMargin: Theme.gap
        spacing: 4
        opacity: root.tuning ? 0 : 1
        visible: opacity > 0
        Behavior on opacity {
            Anim {}
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: root.cardW * 2
            text: root.selectedName.replace(/\.[^.]+$/, "") || "no images"
            font.pixelSize: Theme.textTitle
            font.weight: Font.Bold
            color: "white"
            style: Text.Outline
            styleColor: root.edge
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            text: files.count ? [(carousel.currentIndex + 1) + " / " + files.count, Config.wallpaper === root.selected ? "in use" : "", root.ownShader || "auto"].filter(s => s).join(" · ") : "no images in " + Config.wallpaperDirectory
            mono: true
            font.pixelSize: Theme.textSmall
            color: Qt.rgba(1, 1, 1, 0.8)
            style: Text.Outline
            styleColor: root.edge
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Theme.gap
            visible: root.details
            spacing: 18
            Row {
                spacing: 6
                Repeater {
                    model: root.info.colors
                    Rectangle {
                        required property string modelData
                        width: 20
                        height: 20
                        radius: Theme.radiusRow
                        color: modelData
                    }
                }
            }
            Row {
                spacing: 6
                Repeater {
                    model: root.shaders
                    Choice {
                        required property string modelData
                        text: modelData || "auto"
                        on: root.ownShader === modelData
                    }
                }
            }
            Row {
                spacing: 6
                Repeater {
                    model: ["dark", "light"]
                    Choice {
                        required property string modelData
                        text: modelData
                        on: Config.mode === modelData
                    }
                }
            }
            Label {
                text: root.info.size
                mono: true
                font.pixelSize: Theme.textSmall
                color: Qt.rgba(1, 1, 1, 0.8)
                style: Text.Outline
                styleColor: root.edge
            }
        }
    }

    // Tuning: only the numbers at the top; the rest of the screen is the wallpaper.
    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 48
        visible: root.tuning && root.frame !== null
        text: root.frame ? `${root.selectedName}   x ${root.frame.x.toFixed(2)}  y ${root.frame.y.toFixed(2)}  zoom ${root.frame.zoom.toFixed(2)}` : ""
        mono: true
        font.pixelSize: Theme.textSmall
        color: "white"
        style: Text.Outline
        styleColor: root.edge
    }

    // One faint line of keys at the bottom.
    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 32
        text: root.tuning ? "h j k l move   shift more   + − zoom   0 centre   drag · wheel   enter done   esc back" : "h l pick   enter apply   space apply, stay   e tune   / filter   f folder   t transition   m mode   ? more   esc close"
        mono: true
        font.pixelSize: Theme.textHint
        color: Qt.rgba(1, 1, 1, 0.7)
        style: Text.Outline
        styleColor: root.edge
    }

    // A value in a row of choices: tonal when chosen.
    component Choice: Rectangle {
        id: choice
        property string text
        property bool on
        implicitWidth: choiceText.implicitWidth + 14
        implicitHeight: 22
        radius: Theme.radiusChip
        color: on ? Colors.selected : Colors.alpha(Colors.ground, 0.6)
        Label {
            id: choiceText
            anchors.centerIn: parent
            text: choice.text
            mono: true
            font.pixelSize: Theme.textSmall
            color: choice.on ? Colors.accent : Colors.dim
        }
    }
}
