pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick.Effects
import qs.config
import qs.theme
import qs.services
import qs.components

// The last capture, in a corner for a while. The picture is the menu: its words are on it, and the line at its foot is the
// time left. It has the keyboard right after the capture (Config.captureKeys) and while the pointer is on it; any other
// key gives the keyboard back.
PanelWindow {
    id: win
    property var shot: null
    property var actions: []
    // The words are on a dark ground, in light mode too.
    readonly property color lit: Qt.hsla(Math.max(0, Colors.accent.hslHue), Math.min(0.85, Colors.accent.hslSaturation * 1.5), 0.76, 1)
    readonly property bool open: Shots.card !== null
    readonly property bool low: Config.captureCorner.startsWith("bottom")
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
    // Room for the shadow; only the picture takes the pointer.
    readonly property int room: Config.launcherGap
    implicitWidth: photo.width + 2 * room
    implicitHeight: photo.height + 2 * room
    mask: Region {
        item: photo
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    // No blur below it: that would make a halo of the shadow.
    WlrLayershell.namespace: "quickshell-widgets"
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
        RectangularShadow {
            anchors.fill: photo
            radius: photo.radius
            offset.y: 16
            blur: 44
            color: Qt.rgba(0, 0, 0, 0.55)
        }
        ClippingRectangle {
            id: photo
            readonly property real unit: Math.max(1, Config.textScale)
            anchors.centerIn: parent
            width: Math.round(360 * unit)
            height: Math.round(220 * unit)
            radius: Theme.radiusPiece
            color: "#101014"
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
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: parent.height / 2
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: "transparent"
                    }
                    GradientStop {
                        position: 1
                        color: Qt.rgba(0.024, 0.024, 0.047, 0.88)
                    }
                }
            }
            Label {
                x: 18
                anchors.bottom: row.top
                anchors.bottomMargin: 4
                visible: win.shot?.kind === "text" || win.shot?.kind === "blank"
                text: win.shot?.kind === "text" ? "Text copied" : "No text found"
                color: "#c6c2cc"
            }
            Row {
                id: row
                readonly property real words: children.length > 1 ? Array.from(children).reduce((sum, i) => sum + (i.words ? i.implicitWidth : 0), 0) : 0
                x: 18
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 14
                spacing: Math.min(36, (parent.width - 36 - words) / Math.max(1, win.actions.length - 1))
                // Without the keyboard its keys do nothing: they are quiet.
                Repeater {
                    model: win.actions
                    Label {
                        id: action
                        required property var modelData
                        required property int index
                        readonly property string words: modelData[1]
                        textFormat: Text.StyledText
                        text: win.keyed && !touch.containsMouse ? `<font color="${win.lit}">${words[0]}</font>${words.slice(1)}` : words
                        weight: index === 0 ? Font.DemiBold : Font.Normal
                        font.pixelSize: Theme.textLarge
                        color: touch.containsMouse ? win.lit : "#f2f0f4"
                        MouseArea {
                            id: touch
                            anchors.fill: parent
                            anchors.margins: -9
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Shots.run(action.modelData[2])
                        }
                    }
                }
            }
            Rectangle {
                id: rest
                property real part: 1
                anchors.bottom: parent.bottom
                width: parent.width * part
                height: 3
                color: win.lit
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
}
