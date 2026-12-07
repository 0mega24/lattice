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

// Wallpapers, browsed on the desktop itself: a carousel on a shelf at the
// bottom, and the desktop behind it shows the selected wallpaper (a preview
// with no recolour). It opens on the wallpaper in use. Enter applies and
// closes, space applies and stays, esc puts back the one in use. t picks the
// transition for the selected image, m the mode, r a random one, f the
// folder, / a filter.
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
    readonly property real slotW: cardW * 0.62
    readonly property string selected: carousel.currentIndex >= 0 && carousel.currentIndex < files.count ? files.get(carousel.currentIndex, "filePath") : ""
    readonly property string selectedName: selected.split("/").pop()
    // The selected image's own transition, or "" for the default.
    readonly property string ownShader: (Config.wallpaperTransitions[selectedName] ?? Config.wallpaperTransitions[selected] ?? {}).shader ?? ""
    property var info: ({
            size: "",
            colors: []
        })
    property bool thumbsReady: false

    function close() {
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
        // Closing: the preview fades while the real wallpaper plays its transition under it.
        if (!stay)
            Wallpapers.preview = "";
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
    }
    function placeOnCurrent() {
        for (let i = 0; i < files.count; i++)
            if (files.get(i, "filePath") === Config.wallpaper) {
                carousel.currentIndex = i;
                break;
            }
        carousel.positionViewAtIndex(carousel.currentIndex, ListView.Center);
    }

    onSelectedChanged: settle.restart()
    // Closed any way (the bind again, IPC): never leave a preview behind.
    Component.onDestruction: Wallpapers.preview = ""
    // Browsing fast must not decode every image it passes.
    Timer {
        id: settle
        interval: 140
        onTriggered: {
            Wallpapers.preview = root.selected === Config.wallpaper ? "" : root.selected;
            if (root.selected) {
                probe.command = ["magick", root.selected, "-format", "%w %h\n", "-write", "info:-", "-resize", "96x96", "+dither", "-colors", "6", "-format", "%c", "histogram:info:-"];
                probe.running = true;
            }
        }
    }
    // Size and the dominant colours of the selected image.
    Process {
        id: probe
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
                    colors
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
        onStatusChanged: if (status === FolderListModel.Ready && !placed) {
            placed = true;
            Qt.callLater(root.placeOnCurrent);
        }
    }

    // Darkens the bottom so the shelf reads; the rest of the desktop stays as it is.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0.45
                color: "transparent"
            }
            GradientStop {
                position: 1
                color: Colors.alpha(Colors.ground, 0.6)
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            const k = event.key, shift = event.modifiers & Qt.ShiftModifier;
            if (k === Qt.Key_Escape)
                root.close();
            else if (k === Qt.Key_Left || k === Qt.Key_H)
                carousel.decrementCurrentIndex();
            else if (k === Qt.Key_Right || k === Qt.Key_L)
                carousel.incrementCurrentIndex();
            else if (k === Qt.Key_Home || k === Qt.Key_G && !shift)
                carousel.currentIndex = 0;
            else if (k === Qt.Key_End || k === Qt.Key_G)
                carousel.currentIndex = files.count - 1;
            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                root.apply(false);
            else if (k === Qt.Key_Space)
                root.apply(true);
            else if (k === Qt.Key_T)
                root.cycleShader();
            else if (k === Qt.Key_M)
                Config.mode = Config.mode === "dark" ? "light" : "dark";
            else if (k === Qt.Key_R && files.count > 1)
                carousel.currentIndex = (carousel.currentIndex + 1 + Math.floor(Math.random() * (files.count - 1))) % files.count;
            else if (k === Qt.Key_F)
                folder.focusInput();
            else if (event.text === "/")
                filter.focusInput();
            else
                return;
            event.accepted = true;
        }
    }

    // The shelf, in the panel anatomy.
    Rectangle {
        id: shelf
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40
        width: Math.min(1500, parent.width - 80)
        height: panel.implicitHeight
        radius: Theme.radiusPanel
        // Nothing blurs behind the picker (the preview stays sharp), so the shelf is nearly opaque.
        color: Colors.alpha(Colors.layer1, 0.95)
        MouseArea {
            anchors.fill: parent
            onWheel: w => (w.angleDelta.y || w.angleDelta.x) > 0 ? carousel.decrementCurrentIndex() : carousel.incrementCurrentIndex()
        }

        Panel {
            id: panel
            width: parent.width
            crumb: "lattice"
            title: "wallpapers"
            shortcut: "super alt w"
            showClose: false
            keys: [["h l", "browse"], ["enter", "apply"], ["space", "apply, stay"], ["t", "transition"], ["m", "mode"], ["r", "random"], ["f", "folder"], ["/", "filter"], ["esc", "back to the one in use"]]

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.gap
                Field {
                    id: folder
                    Layout.preferredWidth: 360
                    implicitHeight: 32
                    prompt: "f"
                    text: Config.wallpaperDirectory
                    onAccepted: {
                        Config.wallpaperDirectory = text;
                        files.placed = false;
                        keys.forceActiveFocus();
                    }
                    Keys.onEscapePressed: {
                        text = Config.wallpaperDirectory;
                        keys.forceActiveFocus();
                    }
                }
                Label {
                    text: files.count + (files.count === 1 ? " image" : " images")
                    mono: true
                    font.pixelSize: Theme.textSmall
                    color: Colors.dim
                }
                Item {
                    Layout.fillWidth: true
                }
                Field {
                    id: filter
                    Layout.preferredWidth: 240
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

            ListView {
                id: carousel
                Layout.fillWidth: true
                Layout.preferredHeight: root.cardH + 32
                orientation: ListView.Horizontal
                model: files
                clip: true
                interactive: false
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: (width - root.slotW) / 2
                preferredHighlightEnd: (width + root.slotW) / 2
                highlightMoveDuration: Motion.moderate2
                delegate: Item {
                    id: slot
                    required property int index
                    required property url fileUrl
                    required property string filePath
                    readonly property real d: (x + width / 2 - carousel.contentX - carousel.width / 2) / root.slotW
                    readonly property real ad: Math.abs(d)
                    readonly property bool current: ListView.isCurrentItem
                    readonly property bool inUse: Config.wallpaper === filePath
                    property bool useThumb: true
                    width: root.slotW
                    height: carousel.height
                    // The selected card in front, neighbours behind it, shrinking and fading.
                    z: 100 - Math.round(ad * 10)
                    opacity: Math.max(0, 1 - 0.22 * Math.max(0, ad - 0.6))
                    Connections {
                        target: root
                        function onThumbsReadyChanged() {
                            slot.useThumb = true;
                        }
                    }
                    Rectangle {
                        id: card
                        anchors.centerIn: parent
                        width: root.cardW
                        height: root.cardH
                        scale: slot.ad < 1 ? 1 - 0.38 * slot.ad : 0.62 * Math.pow(0.9, slot.ad - 1)
                        radius: Theme.radiusPanel
                        color: Colors.layer2
                        // The focus ring of the shell, outside the image.
                        border.width: slot.current ? 3 : 0
                        border.color: Colors.accent
                        ClippingRectangle {
                            anchors.fill: parent
                            anchors.margins: slot.current ? 3 : 0
                            radius: Theme.inner(Theme.radiusPanel, anchors.margins)
                            color: "transparent"
                            Image {
                                anchors.fill: parent
                                source: slot.useThumb ? "file://" + root.thumbDir + Qt.md5(slot.filePath) + ".jpg" : slot.fileUrl
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                sourceSize: Qt.size(640, 400)
                                // No thumbnail yet: the original until the thumbnails are built.
                                onStatusChanged: if (status === Image.Error && slot.useThumb)
                                    slot.useThumb = false
                            }
                        }
                        Rectangle {
                            visible: slot.inUse
                            x: 10
                            y: 10
                            implicitWidth: inUseText.implicitWidth + 12
                            implicitHeight: 20
                            radius: Theme.radiusChip
                            color: Colors.alpha(Colors.ground, 0.85)
                            Label {
                                id: inUseText
                                anchors.centerIn: parent
                                text: "in use"
                                mono: true
                                font.pixelSize: Theme.textHint
                                color: Colors.accent
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: slot.current ? root.apply(false) : carousel.currentIndex = slot.index
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Theme.gap
                Layout.rightMargin: Theme.gap
                Layout.bottomMargin: Theme.gap
                spacing: 22
                ColumnLayout {
                    Layout.preferredWidth: 300
                    spacing: 2
                    Label {
                        Layout.fillWidth: true
                        text: root.selectedName.replace(/\.[^.]+$/, "") || "no images"
                        font.pixelSize: Theme.textTitle
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }
                    Label {
                        text: files.count ? [(carousel.currentIndex + 1) + " / " + files.count, root.info.size, root.selectedName.split(".").pop()].filter(s => s).join(" · ") : "no images in " + Config.wallpaperDirectory
                        mono: true
                        font.pixelSize: Theme.textSmall
                        color: Colors.dim
                    }
                }
                Row {
                    spacing: 8
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "palette"
                        mono: true
                        font.pixelSize: Theme.textHint
                        color: Colors.faint
                    }
                    Repeater {
                        model: root.info.colors
                        Rectangle {
                            required property string modelData
                            width: 26
                            height: 26
                            radius: Theme.radiusRow
                            color: modelData
                        }
                    }
                }
                Item {
                    Layout.fillWidth: true
                }
                Row {
                    spacing: 6
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "transition"
                        mono: true
                        font.pixelSize: Theme.textHint
                        color: Colors.faint
                    }
                    Repeater {
                        model: root.shaders
                        Choice {
                            required property string modelData
                            text: modelData || "auto"
                            on: root.ownShader === modelData
                        }
                    }
                    KeyChip {
                        anchors.verticalCenter: parent.verticalCenter
                        key: "t"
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
                    KeyChip {
                        anchors.verticalCenter: parent.verticalCenter
                        key: "m"
                    }
                }
            }
        }
    }

    // A value in a row of choices: tonal when chosen.
    component Choice: Rectangle {
        id: choice
        property string text
        property bool on
        anchors.verticalCenter: parent?.verticalCenter
        implicitWidth: choiceText.implicitWidth + 14
        implicitHeight: 22
        radius: Theme.radiusChip
        color: on ? Colors.selected : Colors.layer2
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
