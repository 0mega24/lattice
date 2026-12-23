pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.theme
import qs.services
import qs.components

// The last capture, in a corner for a while: edit it, pin it, open its folder. It has the keyboard
// right after the capture (Config.captureKeys) and while the pointer is on it. Its letters are lit
// just then, with a ring around it. Any other key gives the keyboard back.
PanelWindow {
    id: win
    property var shot: null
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
    margins {
        top: Theme.barInset
        bottom: 16
        left: 16
        right: 16
    }
    implicitWidth: 320
    implicitHeight: Math.max(1, content.implicitHeight + 20)
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-shot"
    WlrLayershell.keyboardFocus: keyed ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // The card keeps its picture while it fades.
    Connections {
        target: Shots
        function onCardChanged() {
            if (Shots.card)
                win.shot = Shots.card;
        }
    }
    Timer {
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

    Rectangle {
        id: face
        anchors.fill: parent
        radius: Theme.radiusPanel
        color: Colors.panel
        opacity: win.open ? 1 : 0
        focus: true
        border.width: win.keyed ? Theme.focusWidth : 0
        border.color: Colors.accent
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
            if (event.key === Qt.Key_Escape)
                Shots.run("close");
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                Shots.run("open");
            else if (action)
                Shots.run(action[2]);
            else
                Shots.keys = false;
            event.accepted = true;
        }
        ColumnLayout {
            id: content
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 10
            }
            spacing: 4
            ClippingRectangle {
                Layout.fillWidth: true
                // As high as the picture wants, in bounds.
                implicitHeight: Math.max(56, Math.min(190, picture.implicitWidth > 0 ? width * picture.implicitHeight / picture.implicitWidth : 120))
                radius: Theme.radiusRow
                color: Colors.layer2
                Image {
                    id: picture
                    anchors.fill: parent
                    source: win.shot ? "file://" + (win.shot.kind === "recorded" ? (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shell-recording-thumb.png" : win.shot.file) + "?" + win.shot.stamp : ""
                    sourceSize.width: 600
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }
                Rectangle {
                    anchors.centerIn: parent
                    visible: win.shot?.kind === "recorded"
                    width: 44
                    height: 44
                    radius: Theme.radiusGroup
                    color: Colors.alpha("black", 0.55)
                    Icon {
                        anchors.centerIn: parent
                        name: "play"
                        size: 20
                        color: "white"
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Shots.run("open")
                }
            }
            Label {
                Layout.fillWidth: true
                Layout.topMargin: 6
                Layout.leftMargin: 4
                text: Shots.said || text
                elide: Text.ElideMiddle
                font.pixelSize: Theme.textSmall
                color: Colors.dim
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 2
                Repeater {
                    model: Shots.card ? Shots.actions : []
                    Rectangle {
                        id: action
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: Theme.radiusRow
                        color: mouse.containsMouse ? Colors.layer3 : "transparent"
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            KeyText {
                                id: words
                                words: action.modelData[1]
                                key: action.modelData[0]
                                enabled: win.keyed
                            }
                            KeyChip {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !words.has
                                enabled: win.keyed
                                key: action.modelData[0]
                            }
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Shots.run(action.modelData[2])
                        }
                    }
                }
            }
        }
    }
}
