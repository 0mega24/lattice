pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// The one living object in the bar. A single shape morphs between states;
// width, height and radius animate together and the old content fades out
// before the new one fades in. Priority: recording, level, notification,
// track, media (hover), clock.
Item {
    id: root
    required property var screen
    property bool show: true
    property bool band: false

    property bool levelOn: false
    property bool trackOn: false
    property var toast: null

    readonly property string mode: Recorder.recording ? "recording" : levelOn && show ? "level" : toast && show ? "notification" : trackOn && show ? "track" : hover.hovered && Media.active ? "media" : Lyrics.line && Media.playing && show ? "lyrics" : "clock"
    // The bar keeps this much room clear, so an expanded island never moves the groups.
    readonly property real restWidth: clockRow.implicitWidth + 28
    // Only hovering (the user's own action) makes the island taller; a new
    // song or notification only widens it, so it never pulls the eye down.
    readonly property bool expanded: mode === "media"

    readonly property size want: {
        switch (mode) {
        case "level":
            return Qt.size(300, Theme.barGroup);
        case "notification":
            return Qt.size(Math.min(440, notifRow.implicitWidth + 24), Theme.barGroup);
        case "track":
            return Qt.size(Math.min(500, trackRow.implicitWidth + 24), Theme.barGroup);
        case "media":
            return Qt.size(400, 140);
        case "lyrics":
            // One width for every line, so the island does not jump between lines.
            return Qt.size(440, Theme.barGroup);
        case "recording":
            return Qt.size(clockRow.implicitWidth + 120, Theme.barGroup);
        default:
            return Qt.size(restWidth, Theme.barGroup);
        }
    }
    width: want.width
    height: want.height
    Behavior on width {
        NumberAnimation {
            duration: Motion.moderate2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.expressive
        }
    }
    Behavior on height {
        NumberAnimation {
            duration: Motion.moderate2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.expressive
        }
    }

    Timer {
        id: levelTimer
        interval: 1600
        onTriggered: root.levelOn = false
    }
    Connections {
        target: ShellState
        function onLevelSerialChanged() {
            root.levelOn = true;
            levelTimer.restart();
        }
        function onTrackPeekSerialChanged() {
            root.trackOn = true;
            trackTimer.restart();
        }
    }
    Timer {
        id: trackTimer
        interval: 4000
        onTriggered: root.trackOn = false
    }
    Connections {
        target: Media
        function onTitleChanged() {
            if (Media.playing && Media.title) {
                root.trackOn = true;
                trackTimer.restart();
            }
        }
    }
    Connections {
        target: Notifs
        function onToastsChanged() {
            if (Notifs.toasts.length > 0 && Notifs.toasts[0] !== root.toast) {
                root.toast = Notifs.toasts[0];
                toastTimer.restart();
            }
        }
    }
    Timer {
        id: toastTimer
        interval: 4500
        onTriggered: {
            if (root.toast)
                Notifs.dropToast(root.toast.id);
            root.toast = null;
        }
    }
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Rectangle {
        id: shape
        anchors.fill: parent
        radius: root.expanded ? Theme.radiusPanel + 4 : Theme.radiusGroup
        color: root.mode === "recording" ? Colors.alpha(Colors.red, 0.16) : root.expanded ? Colors.panel : root.band ? "transparent" : Colors.bar
        clip: true
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }

        Face {
            name: "clock"
            RowLayout {
                id: clockRow
                anchors.centerIn: parent
                spacing: 10
                // Level bars that move with the music while something plays.
                Row {
                    visible: Media.playing && Audio.audible
                    spacing: 2
                    Layout.alignment: Qt.AlignVCenter
                    Component.onCompleted: Audio.meterUsers++
                    Component.onDestruction: Audio.meterUsers--
                    Repeater {
                        model: 5
                        Rectangle {
                            required property int index
                            width: 3
                            height: 3 + 11 * (Audio.levels[index] ?? 0)
                            anchors.bottom: parent.bottom
                            radius: 1
                            color: Colors.accent
                        }
                    }
                }
                Label {
                    text: Qt.formatTime(clock.date, Config.use24Hour ? "HH:mm" : "h:mm ap")
                    mono: true
                    font.pixelSize: Theme.textBody
                    font.weight: Font.DemiBold
                }
                Label {
                    text: Qt.formatDate(clock.date, "ddd d MMM").toLowerCase()
                    mono: true
                    font.pixelSize: Theme.textSmall
                    color: Colors.dim
                }
            }
        }

        Face {
            name: "recording"
            RowLayout {
                anchors.centerIn: parent
                spacing: 10
                Rectangle {
                    implicitWidth: 8
                    implicitHeight: 8
                    radius: 4
                    color: Colors.red
                }
                Label {
                    text: "rec " + Recorder.format(Recorder.elapsed)
                    mono: true
                    font.weight: Font.DemiBold
                    color: Colors.red
                }
                Label {
                    text: Recorder.stopping ? "stopping" : "click to stop"
                    mono: true
                    font.pixelSize: Theme.textSmall
                    color: Colors.dim
                }
            }
        }

        Face {
            name: "level"
            readonly property string kind: ShellState.level
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                spacing: 10
                Icon {
                    name: ShellState.level === "brightness" ? "sun" : ShellState.level === "mic" ? (ShellState.levelMuted ? "mic-off" : "mic") : ShellState.levelMuted ? "volume-x" : "volume"
                }
                Meter {
                    Layout.fillWidth: true
                    value: ShellState.levelValue
                    fill: ShellState.levelMuted ? Colors.faint : ShellState.level === "brightness" && ShellState.levelValue < 0.3 ? Colors.yellow : Colors.accent
                    onMoved: v => ShellState.level === "brightness" ? Brightness.setPercent(v * 100) : ShellState.level === "mic" ? Audio.setMicVolume(v * 100) : Audio.setVolume(v * 100)
                }
                Label {
                    text: ShellState.levelMuted ? "off" : Math.round(ShellState.levelValue * 100)
                    mono: true
                    font.weight: Font.DemiBold
                    Layout.preferredWidth: 28
                    horizontalAlignment: Text.AlignRight
                }
            }
        }

        Face {
            name: "notification"
            RowLayout {
                id: notifRow
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width)
                spacing: 8
                Image {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    source: Notifs.icon(root.toast)
                    sourceSize: Qt.size(36, 36)
                    visible: source.toString() !== ""
                    fillMode: Image.PreserveAspectCrop
                }
                Label {
                    text: root.toast?.appName ?? ""
                    font.weight: Font.DemiBold
                    font.pixelSize: Theme.textSmall + 1
                }
                Label {
                    Layout.fillWidth: true
                    Layout.maximumWidth: 300
                    text: root.toast?.summary || root.toast?.body || ""
                    color: Colors.dim
                    font.pixelSize: Theme.textSmall + 1
                }
            }
        }

        Face {
            name: "lyrics"
            RowLayout {
                anchors.fill: parent
                spacing: 8
                Glyph {
                    text: "󰎈"
                    size: 14
                    color: Colors.accent
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: Lyrics.line
                    font.pixelSize: Theme.textSmall + 1
                }
            }
        }

        Face {
            name: "track"
            RowLayout {
                id: trackRow
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width)
                spacing: 8
                Image {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    source: Media.art
                    sourceSize: Qt.size(40, 40)
                    fillMode: Image.PreserveAspectCrop
                }
                Label {
                    Layout.fillWidth: true
                    Layout.maximumWidth: 440
                    text: Media.title + (Media.artist ? "  ·  " + Media.artist : "")
                    font.pixelSize: Theme.textSmall + 1
                }
            }
        }

        Face {
            name: "media"
            RowLayout {
                anchors.fill: parent
                spacing: 14
                Image {
                    Layout.preferredWidth: 104
                    Layout.preferredHeight: 104
                    source: Media.art
                    sourceSize: Qt.size(208, 208)
                    fillMode: Image.PreserveAspectCrop
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                        Layout.fillWidth: true
                        text: Media.title
                        font.weight: Font.DemiBold
                        font.pixelSize: Theme.textLarge
                    }
                    Label {
                        Layout.fillWidth: true
                        text: Media.artist
                        color: Colors.dim
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Label {
                            text: Media.format(Media.active?.position ?? 0)
                            mono: true
                            font.pixelSize: Theme.textHint
                            color: Colors.faint
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 4
                            radius: 2
                            color: Colors.layer3
                            Rectangle {
                                width: parent.width * Math.min(1, (Media.active?.position ?? 0) / Math.max(1, Media.active?.length ?? 1))
                                height: parent.height
                                radius: 2
                                color: Colors.accent
                            }
                        }
                        Label {
                            text: Media.format(Media.active?.length ?? 0)
                            mono: true
                            font.pixelSize: Theme.textHint
                            color: Colors.faint
                        }
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        Button {
                            icon: "skip-back"
                            onClicked: Media.command("previous")
                        }
                        Button {
                            icon: Media.playing ? "pause" : "play"
                            kind: "primary"
                            onClicked: Media.command("play-pause")
                        }
                        Button {
                            icon: "skip-forward"
                            onClicked: Media.command("next")
                        }
                    }
                }
            }
        }
    }

    component Face: Item {
        required property string name
        anchors.fill: parent
        anchors.margins: 8
        visible: opacity > 0
        opacity: root.mode === name ? 1 : 0
        Behavior on opacity {
            SequentialAnimation {
                // Fade out fast; fade in after the shape has mostly morphed.
                PauseAnimation {
                    duration: root.mode === name ? Motion.fast2 : 0
                }
                NumberAnimation {
                    duration: Motion.fast2
                }
            }
        }
    }

    HoverHandler {
        id: hover
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        // Buttons in the media face take their own clicks.
        enabled: root.mode !== "media"
        onClicked: m => {
            if (root.mode === "recording")
                Recorder.stop();
            else if (m.button === Qt.RightButton)
                Media.command("play-pause");
            else if (root.mode === "notification" || root.mode === "clock") {
                const p = root.mapToItem(null, 0, 0);
                ShellState.open(root.mode === "clock" ? "dashboard" : "notifications", root.screen, Qt.rect(p.x, p.y, root.width, root.height));
            }
        }
        onWheel: w => Media.command(w.angleDelta.y > 0 ? "previous" : "next")
    }
}
