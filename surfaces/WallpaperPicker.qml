pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.components

// Wallpaper coverflow, after pocket-dots' WallpaperPicker (ilyamiro style):
// sheared cards on fixed-width slots, so scrolling animates only scale and
// opacity and never lays anything out again. The veil lets Shale blur the
// desktop behind. h/l or arrows move, Enter applies and closes, Space applies
// and stays, Escape closes.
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
    WlrLayershell.namespace: "quickshell-wallpapers"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    readonly property real skew: -0.3
    readonly property real cardW: Math.min(720, width * 0.42)
    readonly property real cardH: cardW * 9 / 16
    readonly property real slotW: cardW / 2

    function close() {
        ShellState.wallpapers = false;
        if (ShellState.wallpapersFrom) {
            ShellState.open(ShellState.wallpapersFrom);
            ShellState.wallpapersFrom = "";
        }
    }
    function apply(keepOpen) {
        if (carousel.currentIndex < 0 || carousel.currentIndex >= images.count)
            return;
        Config.wallpaper = images.get(carousel.currentIndex, "filePath");
        if (!keepOpen)
            close();
    }

    FolderListModel {
        id: images
        folder: "file://" + Config.wallpaperDirectory
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.avif", "*.PNG", "*.JPG"]
        showDirs: false
        sortField: FolderListModel.Name
    }

    Rectangle {
        id: veil
        anchors.fill: parent
        color: Colors.alpha(Colors.ground, 0.55)
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity {
            Anim {
                duration: Motion.moderate1
            }
        }
        focus: true
        Keys.onPressed: event => {
            const k = event.key;
            if (k === Qt.Key_Escape || k === Qt.Key_Q)
                root.close();
            else if (k === Qt.Key_Left || k === Qt.Key_H)
                carousel.decrementCurrentIndex();
            else if (k === Qt.Key_Right || k === Qt.Key_L)
                carousel.incrementCurrentIndex();
            else if (k === Qt.Key_Home || k === Qt.Key_G && !(event.modifiers & Qt.ShiftModifier))
                carousel.currentIndex = 0;
            else if (k === Qt.Key_End || k === Qt.Key_G)
                carousel.currentIndex = images.count - 1;
            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                root.apply(false);
            else if (k === Qt.Key_Space)
                root.apply(true);
            else if (k === Qt.Key_M)
                Config.mode = Config.mode === "dark" ? "light" : "dark";
            else
                return;
            event.accepted = true;
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
            onWheel: w => (w.angleDelta.y || w.angleDelta.x) > 0 ? carousel.decrementCurrentIndex() : carousel.incrementCurrentIndex()
        }
    }

    ListView {
        id: carousel
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -40
        height: root.cardH + 40
        orientation: ListView.Horizontal
        model: images
        clip: false
        cacheBuffer: 4000
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - root.slotW) / 2
        preferredHighlightEnd: (width + root.slotW) / 2
        highlightMoveDuration: Motion.slow1
        snapMode: ListView.SnapToItem
        boundsBehavior: Flickable.StopAtBounds
        interactive: false
        // Start on the wallpaper in use, without the scroll animation.
        property bool placed: false
        onCountChanged: {
            if (placed || count === 0)
                return;
            placed = true;
            for (let i = 0; i < images.count; i++)
                if (images.get(i, "filePath") === Config.wallpaper)
                    currentIndex = i;
            positionViewAtIndex(currentIndex, ListView.Center);
        }

        delegate: Item {
            id: slot
            required property int index
            required property url fileUrl
            required property string filePath
            width: root.slotW
            height: carousel.height
            // Distance to the centre of the view, in slots; drives scale and fade.
            readonly property real d: (x + width / 2 - carousel.contentX - carousel.width / 2) / root.slotW
            readonly property real ad: Math.abs(d)
            readonly property bool hero: ListView.isCurrentItem
            readonly property bool inUse: Config.wallpaper === filePath
            z: Math.round(100 - ad * 10)
            opacity: Math.max(0, Math.min(1, 1.2 - 0.32 * ad))

            Item {
                anchors.centerIn: parent
                width: root.cardW
                height: root.cardH
                scale: slot.ad <= 1 ? 0.56 + 0.44 * Math.pow(1 - slot.ad, 1.35) : 0.56 * Math.pow(0.86, slot.ad - 1)
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(1, root.skew, 0, -root.skew * root.cardH / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                }
                Rectangle {
                    anchors.fill: parent
                    color: Colors.layer1
                    border.width: slot.hero ? Theme.focusWidth + 1 : 1
                    border.color: slot.hero ? Colors.accent : Colors.rule
                }
                // Unsheared content, wide enough to cover the parallelogram's corners.
                Item {
                    anchors.fill: parent
                    anchors.margins: slot.hero ? Theme.focusWidth + 1 : 1
                    clip: true
                    Image {
                        anchors.centerIn: parent
                        width: root.cardW + root.cardH * Math.abs(root.skew) + 12
                        height: root.cardH
                        source: slot.fileUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        mipmap: true
                        // shortcut: decodes the originals at card size; add a thumbnail cache if folders grow past ~100 images.
                        sourceSize: Qt.size(width, height)
                        transform: Matrix4x4 {
                            matrix: Qt.matrix4x4(1, -root.skew, 0, root.skew * root.cardH / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: slot.hero ? root.apply(false) : carousel.currentIndex = slot.index
                }
            }
        }
    }

    // What the hero is, and the keys that work here.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: carousel.bottom
        anchors.topMargin: 28
        implicitWidth: info.implicitWidth + 2 * Theme.pad
        implicitHeight: info.implicitHeight + 2 * Theme.gap + 4
        radius: Theme.radiusPanel
        color: Colors.panel
        visible: images.count > 0
        ColumnLayout {
            id: info
            anchors.centerIn: parent
            spacing: Theme.gap
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 10
                Label {
                    text: (images.get(carousel.currentIndex, "fileBaseName") ?? "").toString()
                    font.weight: Font.DemiBold
                }
                Label {
                    text: (carousel.currentIndex + 1) + " / " + images.count
                    mono: true
                    font.pixelSize: Theme.textHint
                    color: Colors.faint
                }
                Rectangle {
                    visible: carousel.currentItem?.inUse ?? false
                    implicitWidth: inUse.implicitWidth + 12
                    implicitHeight: 18
                    radius: Theme.radiusChip
                    color: Colors.selected
                    Label {
                        id: inUse
                        anchors.centerIn: parent
                        text: "in use"
                        mono: true
                        font.pixelSize: Theme.textHint
                        color: Colors.accent
                    }
                }
            }
            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: 14
                Repeater {
                    model: [["h l", "move"], ["enter", "apply"], ["space", "try"], ["m", Config.mode === "dark" ? "light" : "dark"], ["esc", "close"]]
                    Row {
                        required property var modelData
                        spacing: 6
                        KeyChip {
                            key: parent.modelData[0]
                        }
                        Label {
                            text: parent.modelData[1]
                            mono: true
                            font.pixelSize: Theme.textHint
                            color: Colors.faint
                            height: 18
                        }
                    }
                }
            }
        }
    }

    Label {
        anchors.centerIn: parent
        visible: images.status === FolderListModel.Ready && images.count === 0
        text: "No images in " + Config.wallpaperDirectory
        color: Colors.dim
    }
}
