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
// before the new one fades in. Priority: level, notification,
// track, media (hover), lyrics, clock. Recording shows in the bar, not here.
Item {
    id: root
    required property var screen
    property bool show: true
    property bool band: false

    property bool levelOn: false
    property bool trackOn: false
    property var toast: null

    readonly property string mode: levelOn && show ? "level" : toast && show ? "notification" : trackOn && show ? "track" : hover.hovered && Media.active ? "media" : Lyrics.line && Media.playing && show ? "lyrics" : "clock"
    readonly property bool timed: mode === "media"
    onTimedChanged: Media.positionUsers += timed ? 1 : -1
    Component.onDestruction: if (timed)
        Media.positionUsers--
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
        interval: Config.levelTime * 1000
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
        interval: Config.trackTime * 1000
        onTriggered: root.trackOn = false
    }
    Connections {
        target: Media
        function onTitleChanged() {
            if (Media.playing && Media.title && Config.trackTime > 0) {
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
        interval: Config.toastTime * 1000
        onTriggered: {
            if (root.toast)
                Notifs.dropToast(root.toast.id);
            root.toast = null;
        }
    }
    Rectangle {
        id: shape
        anchors.fill: parent
        radius: root.expanded ? Theme.radiusPanel + 4 : Theme.radiusGroup
        color: root.expanded ? Colors.panel : root.band ? "transparent" : Colors.bar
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
                // A fixed height, so the bars grow from a still baseline instead of the row re-centring.
                Row {
                    id: meter
                    visible: Media.playing && Audio.audible
                    spacing: 2
                    height: 14
                    Layout.preferredHeight: 14
                    Layout.alignment: Qt.AlignVCenter
                    Component.onCompleted: Audio.meterUsers++
                    Component.onDestruction: Audio.meterUsers--
                    Repeater {
                        model: 5
                        Rectangle {
                            required property int index
                            width: 3
                            // Still while hidden: an unseen change of size also draws a frame.
                            height: 3 + 11 * (meter.visible ? Audio.levels[index] ?? 0 : 0)
                            anchors.bottom: parent.bottom
                            radius: 1
                            color: Colors.accent
                            Behavior on height {
                                NumberAnimation {
                                    duration: Motion.fast2
                                }
                            }
                        }
                    }
                }
                Label {
                    text: Qt.formatTime(Clock.date, Config.use24Hour ? "HH:mm" : "h:mm ap")
                    mono: true
                    font.pixelSize: Theme.textBody
                    font.weight: Font.DemiBold
                }
                Label {
                    text: Qt.formatDate(Clock.date, "ddd d MMM").toLowerCase()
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
                    // The row's height, not the taller text line's, so the icon and meter stay centred.
                    Layout.fillHeight: true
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
                    id: note
                    text: "󰎈"
                    size: 14
                    color: Colors.accent
                }
                Label {
                    Layout.fillWidth: true
                    // The note's room on the right as well, so the line is centred in the island.
                    Layout.rightMargin: note.width + parent.spacing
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
                    text: Theme.clip(Media.title.replace(/\s*[([].*$/, "").replace(/\s+-\s+.*$/, "") || Media.title) + (Media.artist ? "  ·  " + Theme.clip(Media.artist) : "")
                    font.pixelSize: Theme.textSmall + 1
                }
            }
        }

        Face {
            name: "media"
            RowLayout {
                anchors.fill: parent
                // The art is 20 px shorter than the face: the same 10 px at the sides.
                anchors.leftMargin: 10
                anchors.rightMargin: 10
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
            if (m.button === Qt.RightButton)
                Media.command("play-pause");
            else if (root.mode === "notification" || root.mode === "clock") {
                const p = root.mapToItem(null, 0, 0);
                ShellState.open(root.mode === "clock" ? "dashboard" : "notifications", root.screen, Qt.rect(p.x, p.y, root.width, root.height));
            }
        }
        onWheel: w => Media.command(w.angleDelta.y > 0 ? "previous" : "next")
    }
}
