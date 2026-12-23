pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.UPower

// The lock screen: the scene, the date at the left, the password in the middle, the music at the
// right (`lockParts` picks which).
Item {
    id: root
    required property var context
    property bool preview: false
    // The login screen (greeter.qml): other words, and `prompt: false` leaves only the wallpaper.
    property bool greeter: false
    property bool prompt: true
    onPromptChanged: if (prompt)
        entry.take()
    property url snapshot: ""
    // Start at once in the locked look: the machine is about to sleep and wakes up to this frame.
    property bool instant: false
    // The password was right: back to the plain desktop.
    property bool leaving: false
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property var battery: UPower.displayDevice
    readonly property int edge: Math.round(Math.max(24, height * 0.04))
    readonly property real sideWidth: Math.max(120, (width - entry.width) / 2 - 2 * edge)

    component Words: Text {
        property bool strong: false
        readonly property var face: strong ? LockTheme.faces.title : LockTheme.faces.words
        color: scene.ink
        font.family: face.family
        font.weight: face.weight
        font.variableAxes: face.axes
        font.pixelSize: 15
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component Shade: MultiEffect {
        shadowEnabled: true
        shadowColor: "black"
        shadowOpacity: 0.6
        shadowBlur: 0.5
        blurMax: 24
        shadowVerticalOffset: 1
    }

    Rectangle {
        anchors.fill: parent
        color: LockTheme.background
    }
    property bool settled: instant
    property real fade: settled && !leaving ? 1 : 0
    Behavior on fade {
        NumberAnimation {
            duration: LockTheme.slow
            easing.type: Easing.OutCubic
        }
    }
    // The screen shows a frame in the locked look: nothing of the desktop can be read.
    property int frames: 0
    readonly property bool covered: frames > 1
    Component.onCompleted: settled = true
    LockScene {
        id: scene
        anchors.fill: parent
        snapshot: root.snapshot
        clockShown: root.prompt
        later: root.instant
        // Not a Behavior that `instant` turns off: a fade that runs would run on.
        veil: root.instant && !root.leaving ? 1 : root.fade
        onVeilChanged: root.frames = 0
    }
    // Swaps are reported late: the first one can be of a frame from before the veil was closed.
    Connections {
        target: root.covered || scene.veil < 1 ? null : root.Window.window
        function onFrameSwapped() {
            root.frames++;
            root.Window.window.update();
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: entry.take()
    }

    Item {
        id: front
        anchors.fill: parent
        anchors.margins: root.edge
        visible: root.prompt
        opacity: scene.veil

        Column {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: root.sideWidth
            visible: LockTheme.parts.includes("date")
            layer.enabled: scene.picture
            layer.effect: Shade {}
            SystemClock {
                id: day
                precision: SystemClock.Hours
            }
            Words {
                width: parent.width
                text: Qt.formatDate(day.date, "dddd")
                font.pixelSize: 32
                strong: true
            }
            Words {
                width: parent.width
                text: [Qt.formatDate(day.date, "d MMMM"), LockTheme.parts.includes("weather") ? LockTheme.desktop.weather : ""].filter(s => s).join(", ")
            }
        }

        LockPrompt {
            id: entry
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            context: root.context
            preview: root.preview
            greeter: root.greeter
            ink: scene.ink
            layer.enabled: scene.picture
            layer.effect: Shade {}
        }

        Row {
            id: media
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 14
            readonly property bool playing: LockTheme.parts.includes("media") && (root.player?.trackTitle ?? "") !== ""
            readonly property int waiting: LockTheme.parts.includes("notifications") ? LockTheme.desktop.waiting ?? 0 : 0
            readonly property string news: waiting > 0 ? waiting + (waiting === 1 ? " notification" : " notifications") : ""
            layer.enabled: scene.picture
            layer.effect: Shade {}
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Words {
                    anchors.right: parent.right
                    width: Math.min(implicitWidth, root.sideWidth - 64 - 100)
                    visible: media.playing
                    text: root.player?.trackTitle ?? ""
                    font.pixelSize: 16
                    strong: true
                }
                Words {
                    anchors.right: parent.right
                    width: Math.min(implicitWidth, root.sideWidth - 64 - 100)
                    text: [media.playing ? root.player.trackArtist : "", media.news].filter(s => s).join(", ")
                }
            }
            Row {
                visible: media.playing
                Repeater {
                    model: [["skip-back", "previous"], [root.player?.isPlaying ? "pause" : "play", "togglePlaying"], ["skip-forward", "next"]]
                    Item {
                        id: mediaButton
                        required property var modelData
                        required property int index
                        readonly property bool main: index === 1
                        width: main ? 48 : 40
                        height: 48
                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: mediaButton.main ? LockTheme.accent : LockTheme.alpha(scene.ink, mediaArea.containsMouse ? 0.14 : 0)
                        }
                        LockIcon {
                            anchors.centerIn: parent
                            name: mediaButton.modelData[0]
                            size: mediaButton.main ? 20 : 18
                            color: mediaButton.main ? LockTheme.textOnAccent : scene.ink
                        }
                        MouseArea {
                            id: mediaArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                // Not `player?.[name]()`: Qt drops the object of such a call, and nothing happens.
                                const player = root.player;
                                if (player)
                                    player[mediaButton.modelData[1]]();
                                entry.take();
                            }
                        }
                    }
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 8
            layer.enabled: scene.picture
            layer.effect: Shade {}
            Words {
                visible: root.greeter
                text: "F1 for the text login"
                rightPadding: 8
            }
            LockIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: charge.visible
                name: root.battery.state === UPowerDeviceState.Charging ? "battery-charging" : "battery"
                size: 18
                color: charge.color
            }
            Words {
                id: charge
                visible: root.battery.isPresent && LockTheme.parts.includes("battery")
                text: Math.round(root.battery.percentage * 100) + "%"
                color: root.battery.percentage < 0.15 && root.battery.state !== UPowerDeviceState.Charging ? LockTheme.red : scene.ink
            }
        }
    }
}
