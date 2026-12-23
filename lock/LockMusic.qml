pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import Quickshell.Services.Mpris

// The music: cover, title, how far it is, and the buttons that this player has. It stays with the player that played
// last (a pause must not hand the buttons to another), and with more than one, the name of the player changes to the next.
Item {
    id: root
    // Ctrl is down: the keys show instead of the artist.
    property bool hints: false
    readonly property var players: Mpris.players.values.filter(p => p.trackTitle)
    readonly property var playing: players.find(p => p.isPlaying) ?? null
    property var last: null
    property var chosen: null
    readonly property var player: [chosen, playing, last].find(p => p && players.includes(p)) ?? players.find(p => p.playbackState === MprisPlaybackState.Paused) ?? players[0] ?? null
    readonly property bool asked: player !== null
    readonly property bool timed: (player?.lengthSupported ?? false) && (player?.positionSupported ?? false) && player.length > 0
    onPlayingChanged: if (playing)
        last = playing
    Component.onCompleted: last = playing

    function can(action) {
        return !!player && player[({
                    previous: "canGoPrevious",
                    togglePlaying: "canTogglePlaying",
                    next: "canGoNext"
                })[action]];
    }
    // Not `player?.[action]()`: Qt drops the object of such a call, and nothing happens.
    function run(action) {
        const p = player;
        if (can(action))
            p[action]();
    }
    function other() {
        if (players.length > 1)
            chosen = players[(players.indexOf(player) + 1) % players.length];
    }
    // The keyboard's media keys, and Ctrl with Space, Left, Right and Down. True when the key was one of them.
    function key(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const action = ({
                [Qt.Key_MediaTogglePlayPause]: "togglePlaying",
                [Qt.Key_MediaPlay]: "togglePlaying",
                [Qt.Key_MediaPause]: "togglePlaying",
                [Qt.Key_MediaNext]: "next",
                [Qt.Key_MediaPrevious]: "previous"
            })[event.key] ?? (ctrl ? ({
                    [Qt.Key_Space]: "togglePlaying",
                    [Qt.Key_Right]: "next",
                    [Qt.Key_Left]: "previous",
                    [Qt.Key_Down]: "other"
                })[event.key] : undefined);
        if (!action)
            return false;
        if (action === "other")
            other();
        else if (!event.isAutoRepeat)
            run(action);
        return true;
    }
    function time(seconds) {
        const s = Math.max(0, Math.floor(seconds));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    // Players do not report their position while they play.
    Timer {
        interval: 1000
        repeat: true
        running: root.visible && root.timed && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }

    ClippingRectangle {
        id: cover
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: root.height - 24
        height: width
        radius: 10
        color: LockTheme.alpha(LockTheme.foreground, 0.1)
        LockIcon {
            anchors.centerIn: parent
            visible: art.status !== Image.Ready
            name: "music"
            size: 26
        }
        Image {
            id: art
            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 160
            sourceSize.height: 160
        }
    }
    Column {
        anchors.left: cover.right
        anchors.leftMargin: 14
        anchors.right: buttons.left
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        LockWords {
            width: parent.width
            text: root.player?.trackTitle ?? ""
            font.pixelSize: 17
            strong: true
        }
        LockWords {
            width: parent.width
            text: root.hints ? "space, ← and →" + (root.players.length > 1 ? ", ↓ next player" : "") : [root.player?.trackArtist, root.players.length > 1 && root.player?.identity !== root.player?.trackArtist ? root.player?.identity : ""].filter(s => s).join(", ")
            color: root.hints ? LockTheme.bright : LockTheme.foreground
            MouseArea {
                anchors.fill: parent
                enabled: root.players.length > 1
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.other()
            }
        }
        Item {
            visible: root.timed
            width: parent.width
            height: 18
            Rectangle {
                id: groove
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - length.width - 10
                height: 4
                radius: 2
                color: LockTheme.alpha(LockTheme.foreground, 0.2)
                Rectangle {
                    width: root.timed ? parent.width * Math.min(1, root.player.position / root.player.length) : 0
                    height: parent.height
                    radius: 2
                    color: LockTheme.bright
                }
            }
            LockWords {
                id: length
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.timed ? root.time(root.player.position) + " / " + root.time(root.player.length) : ""
                font.pixelSize: 13
            }
            MouseArea {
                anchors.fill: groove
                anchors.margins: -7
                enabled: root.player?.canSeek ?? false
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: event => root.player.position = root.player.length * Math.max(0, Math.min(1, (event.x - 7) / groove.width))
            }
        }
    }
    Row {
        id: buttons
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        LockButton {
            visible: root.can("previous")
            icon: "skip-back"
            onClicked: root.run("previous")
        }
        LockButton {
            visible: root.can("togglePlaying")
            icon: root.player?.isPlaying ? "pause" : "play"
            lit: true
            onClicked: root.run("togglePlaying")
        }
        LockButton {
            visible: root.can("next")
            icon: "skip-forward"
            onClicked: root.run("next")
        }
    }
}
