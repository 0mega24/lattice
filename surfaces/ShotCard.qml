pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components
import "../components/apart.js" as Apart

// The last capture, in a corner for a while: two slices, as the dock and the ribbon have them. The left one is the picture, the right one
// says what became of it and has what can be done with it, over a line for the time left. It takes the keyboard only if it
// is told to: after a capture (Config.captureKeys), under the pointer (Config.captureHover) or by `latticectl shot-keys`.
PanelWindow {
    id: win
    property var shot: null
    property var actions: []
    readonly property bool open: Shots.card !== null
    readonly property bool low: Config.captureCorner.startsWith("bottom")
    // What the rows ask of the one they are in.
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int rowTall: Math.round(Config.controlsHeight * Config.textScale)
    property var chosen: null
    function choose(row) {
        chosen = row;
    }
    readonly property bool west: Config.captureCorner.endsWith("left")
    readonly property bool keyed: open && (Shots.keys || Config.captureHover && hover.hovered)
    screen: shot?.screen ?? Quickshell.screens[0]
    visible: face.opacity > 0
    anchors {
        top: !low
        bottom: low
        left: west
        right: !west
    }
    // Its corner, or the nearest place to it that nothing else has.
    readonly property var at: {
        const s = screen, gap = Config.launcherGap, x = west ? gap : s.width - gap - implicitWidth, y = low ? s.height - gap - implicitHeight : gap;
        return Apart.apart({
            x,
            y,
            w: implicitWidth,
            h: implicitHeight
        }, Cover.on(s.name), {
            x: Config.pieceGap,
            y: Theme.barHeight + Config.pieceGap,
            w: s.width - 2 * Config.pieceGap,
            h: s.height - Theme.barHeight - 2 * Config.pieceGap
        }, Config.pieceGap);
    }
    Binding {
        target: Cover
        property: "card"
        value: win.open ? {
            screen: win.screen.name,
            box: {
                x: win.at.x,
                y: win.at.y,
                w: win.implicitWidth,
                h: win.implicitHeight
            }
        } : null
    }
    margins {
        top: at.y
        bottom: screen.height - at.y - implicitHeight
        left: at.x
        right: screen.width - at.x - implicitWidth
    }
    readonly property int margin: 8
    readonly property int headTall: Math.round(38 * Config.textScale)
    readonly property int high: margin + headTall + Math.ceil(actions.length / 2) * rowTall + 22
    // As wide as the picture has it, within reason.
    readonly property real shape: photo.shape > 0 ? photo.shape : 1.6
    readonly property int photoWide: Math.round(Math.max(0.8 * high, Math.min(1.9 * high, high * shape)))
    readonly property int wordsWide: Math.round(372 * Config.textScale)
    implicitWidth: photoWide + Config.pieceGap + wordsWide
    implicitHeight: high
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-shot"
    WlrLayershell.keyboardFocus: keyed ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // The card keeps its picture and its keys while it fades.
    Connections {
        target: Shots
        function onCardChanged() {
            if (Shots.card)
                win.shot = Shots.card;
        }
    }
    Binding on actions {
        when: win.open
        value: Shots.actions
        restoreMode: Binding.RestoreNone
    }
    Timer {
        id: away
        // Starts again for each capture, and when the pointer leaves.
        interval: Config.captureCard * 1000
        running: win.open && !hover.hovered && stamp > 0
        readonly property real stamp: Shots.card?.stamp ?? 0
        onStampChanged: if (running)
            restart()
        onTriggered: Shots.card = null
    }
    Timer {
        interval: Config.captureKeys * 1000
        running: win.open && Shots.keys && interval > 0
        readonly property real stamp: Shots.card?.stamp ?? 0
        onStampChanged: if (running)
            restart()
        onTriggered: Shots.keys = false
    }

    Item {
        id: face
        anchors.fill: parent
        opacity: win.open ? 1 : 0
        focus: true
        // Out of its corner. A shift would be cut off at the edge of the window.
        scale: 0.9 + 0.1 * opacity
        transformOrigin: win.low ? win.west ? Item.BottomLeft : Item.BottomRight : win.west ? Item.TopLeft : Item.TopRight
        Behavior on opacity {
            id: way
            Reveal {
                open: way.targetValue > 0
            }
        }
        HoverHandler {
            id: hover
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: Shots.run("close")
        }
        Keys.onPressed: event => {
            const action = Shots.actions.find(a => a[0] === event.text.toLowerCase());
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_X)
                Shots.run("close");
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                Shots.run("open");
            else if (action)
                Shots.run(action[2]);
            else
                Shots.keys = false;
            event.accepted = true;
        }
        Piece {
            width: win.photoWide
            height: parent.height
            after: Theme.tanChosen
            radiusAfter: Theme.radiusCut
            color: Colors.glass
            visible: !photo.fills
        }
        CutPicture {
            id: photo
            // A picture that is small, or much longer than the slice, lies on glass, so all of it shows.
            readonly property bool fills: there && Math.abs(Math.log(shape * height / width)) < 0.25 && tall > 0.8 * height
            width: win.photoWide
            height: parent.height
            after: Theme.tanChosen
            radiusAfter: Theme.radiusCut
            source: win.shot ? "file://" + (win.shot.kind === "recorded" ? (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shell-recording-thumb.png" : win.shot.file) + "?" + win.shot.stamp : ""
            opacity: fills ? 1 : 0
        }
        Image {
            visible: !photo.fills
            anchors.centerIn: photo
            width: Math.min(photo.wide, photo.width - 44)
            height: Math.min(photo.tall, photo.height - 28)
            source: visible ? photo.source : ""
            sourceSize.width: 640
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: false
        }
        Piece {
            anchors.fill: photo
            after: Theme.tanChosen
            radiusAfter: Theme.radiusCut
            color: Colors.accent
            opacity: 0.14
            visible: look.containsMouse
        }
        MouseArea {
            id: look
            anchors.fill: photo
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Shots.run("open")
        }
        Item {
            id: words
            x: win.photoWide + Config.pieceGap
            width: win.wordsWide
            height: parent.height
            // How far the cut stands to the right at `y`.
            function aside(y) {
                return Theme.tanChosen * (height / 2 - y);
            }
            Piece {
                anchors.fill: parent
                before: Theme.tanChosen
                after: 0
                radiusBefore: Theme.radiusCut
                color: Colors.glass
            }
            Label {
                id: heading
                x: win.margin + 14 + words.aside(y + height / 2)
                y: win.margin
                height: win.headTall
                text: ({
                        saved: Tr.t("shot.saved"),
                        copied: Tr.t("shot.copied"),
                        recorded: Tr.t("shot.recorded"),
                        text: Tr.t("shot.textCopied"),
                        blank: Tr.t("shot.noText")
                    })[win.shot?.kind] ?? ""
                weight: Font.Bold
                font.pixelSize: win.letters
                color: Colors.glassInk
            }
            Label {
                x: heading.x + heading.width + 12
                y: heading.y
                height: heading.height
                width: Math.min(implicitWidth, parent.width - x - win.margin - 14)
                elide: Text.ElideMiddle
                text: win.shot?.kind === "saved" || win.shot?.kind === "recorded" ? win.shot.file.split("/").pop() : ""
                font.pixelSize: win.letters
                color: Colors.glassFaint
            }
            Repeater {
                model: win.actions
                RibbonRow {
                    required property var modelData
                    required property int index
                    readonly property real side: words.aside(y + height / 2)
                    readonly property real half: (words.width - 2 * win.margin - side) / 2
                    panel: win
                    x: win.margin + side + (index % 2) * half
                    y: win.margin + win.headTall + Math.floor(index / 2) * win.rowTall
                    width: half
                    icon: win.signs[modelData[2]] ?? ""
                    key: modelData[0]
                    words: modelData[1]
                    about: win.keyed && Config.keyLabels !== "alt" ? modelData[0] : ""
                    onUsed: Shots.run(modelData[2])
                }
            }
            Rectangle {
                id: rest
                property real part: 1
                x: win.margin + 14 + words.aside(y)
                y: parent.height - 12
                width: parent.width - x - win.margin - 14
                height: 3
                radius: 1.5
                color: Colors.alpha(Colors.glassInk, 0.16)
                Rectangle {
                    width: parent.width * rest.part
                    height: parent.height
                    radius: 1.5
                    color: Colors.glassBright
                }
                // Not a movement but a clock: it runs with the timer of the card.
                NumberAnimation on part {
                    running: away.running
                    from: 1
                    to: 0
                    duration: away.interval
                }
            }
        }
    }
    readonly property var signs: ({
            edit: "pencil",
            pin: "pin",
            "text": "type",
            save: "save",
            folder: "folder",
            "delete": "trash",
            open: "play",
            close: "x"
        })
}
