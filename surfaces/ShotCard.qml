pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.theme
import qs.services
import qs.components

// The last capture, in a corner for a while: one piece of glass with the whole picture, what became of it, what can be done with it, and
// the time left as a line along its foot. It takes the keyboard only if it
// is told to: after a capture (Config.captureKeys), under the pointer (Config.captureHover) or by `latticectl shot-keys`.
PanelWindow {
    id: win
    property var shot: null
    property var actions: []
    readonly property bool open: Shots.card !== null
    readonly property bool low: Config.captureCorner.startsWith("bottom")
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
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
    margins {
        top: Config.launcherGap
        bottom: Config.launcherGap
        left: Config.launcherGap
        right: Config.launcherGap
    }
    implicitWidth: Math.round(360 * Config.textScale)
    implicitHeight: glass.height
    readonly property int inset: 8
    readonly property int margin: 16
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
        transform: Translate {
            x: (win.west ? -24 : 24) * (1 - face.opacity)
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.moderate2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.standard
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
            id: glass
            width: parent.width
            height: words.y + words.height + 14 + rest.height + 12
            color: Colors.glass
        }
        // All of the picture, in its own shape, so nothing of what was taken is cut off.
        Item {
            id: photo
            readonly property real shape: image.implicitWidth > 0 ? image.implicitHeight / image.implicitWidth : 0.6
            readonly property real most: Math.round(240 * Config.textScale)
            x: win.inset
            y: win.inset
            width: parent.width - 2 * win.inset
            height: Math.round(Math.max(48, Math.min(most, width * shape)))
            ClippingRectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height / photo.shape)
                height: Math.min(parent.height, parent.width * photo.shape)
                radius: Theme.inner(Theme.radiusPiece, win.inset)
                color: "transparent"
                Image {
                    id: image
                    anchors.fill: parent
                    source: win.shot ? "file://" + (win.shot.kind === "recorded" ? (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shell-recording-thumb.png" : win.shot.file) + "?" + win.shot.stamp : ""
                    sourceSize.width: 2 * win.implicitWidth
                    asynchronous: true
                    cache: false
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Shots.run("open")
            }
        }
        Column {
            id: words
            x: win.margin
            y: photo.y + photo.height + 12
            width: parent.width - 2 * win.margin
            spacing: 8
            Item {
                width: parent.width
                height: heading.height
                Label {
                    id: heading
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
                    anchors.baseline: heading.baseline
                    x: heading.width + 10
                    width: Math.min(implicitWidth, parent.width - x)
                    elide: Text.ElideMiddle
                    text: win.shot?.kind === "saved" || win.shot?.kind === "recorded" ? win.shot.file.split("/").slice(-2).join("/") : ""
                    font.pixelSize: win.letters
                    color: Colors.glassDim
                }
            }
            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: win.actions
                    WordKey {
                        required property var modelData
                        key: win.keyed ? modelData[0] : ""
                        words: modelData[1].toLowerCase()
                        font.pixelSize: win.letters
                        live: win.keyed
                        run: () => Shots.run(modelData[2])
                        rightPadding: 10
                    }
                }
            }
        }
        Rectangle {
            id: rest
            property real part: 1
            x: win.margin
            y: words.y + words.height + 14
            width: parent.width - 2 * win.margin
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
