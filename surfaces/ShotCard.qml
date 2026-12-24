pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.theme
import qs.services
import qs.components

// The last capture, in a corner for a while, as the open picture of the wallpaper picker: the picture is clear, its words
// are on a piece of glass below it, and the line between them is the time left. It has the keyboard right after the
// capture (Config.captureKeys) and while the pointer is on it; any other key gives the keyboard back.
PanelWindow {
    id: win
    property var shot: null
    property var actions: []
    readonly property bool open: Shots.card !== null
    readonly property bool low: Config.captureCorner.startsWith("bottom")
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property bool west: Config.captureCorner.endsWith("left")
    readonly property bool keyed: open && (Shots.keys || hover.hovered)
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
    implicitHeight: photo.height + glass.height + 2 * Config.pieceGap + rest.height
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
        ClippingRectangle {
            id: photo
            width: parent.width
            height: Math.round(width * 0.61)
            radius: Theme.radiusPiece
            color: Colors.raised
            Image {
                anchors.fill: parent
                source: win.shot ? "file://" + (win.shot.kind === "recorded" ? (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shell-recording-thumb.png" : win.shot.file) + "?" + win.shot.stamp : ""
                sourceSize.width: 2 * width
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Shots.run("open")
            }
        }
        Rectangle {
            id: rest
            property real part: 1
            anchors.top: photo.bottom
            anchors.topMargin: Config.pieceGap
            width: parent.width * part
            height: 3
            color: Colors.glassBright
            // Not a movement but a clock: it runs with the timer of the card.
            NumberAnimation on part {
                running: away.running
                from: 1
                to: 0
                duration: away.interval
            }
        }
        Piece {
            id: glass
            anchors.top: rest.bottom
            anchors.topMargin: Config.pieceGap
            width: parent.width
            height: words.height + 28
            color: Colors.glass
            Column {
                id: words
                x: 18
                y: 13
                width: parent.width - 36
                spacing: 6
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
                        anchors.right: parent.right
                        anchors.baseline: heading.baseline
                        width: Math.min(implicitWidth, parent.width - heading.width - 16)
                        text: win.shot?.kind === "saved" || win.shot?.kind === "recorded" ? win.shot.file.split("/").slice(-2, -1)[0] : ""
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
                            key: modelData[0]
                            words: modelData[1].toLowerCase()
                            font.pixelSize: win.letters
                            live: win.keyed
                            run: () => Shots.run(modelData[2])
                            rightPadding: 8
                        }
                    }
                }
            }
        }
    }
}
