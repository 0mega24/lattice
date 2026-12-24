pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import Quickshell.Services.Mpris

// The music, laid out as the open song of the island but plain on the blur: the cover, and beside it the title, how far
// it is, and the buttons that this player has. It stays with the player that played
// last (a pause must not hand the buttons to another), and with more than one, the name of the player changes to the next.
Item {
    id: root
    // Ctrl is down: the keys show instead of the artist.
    property bool hints: false
    property color ink: LockTheme.foreground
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
        width: Math.round(height * 1.3)
        height: parent.height
        radius: LockTheme.settings.pieceRadius ?? 14
        color: LockTheme.alpha(root.ink, 0.1)
        LockIcon {
            anchors.centerIn: parent
            visible: art.status !== Image.Ready
            name: "music"
            size: 30
        }
        Image {
            id: art
            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 480
            mipmap: true
        }
    }
    Item {
        anchors.left: cover.right
        anchors.leftMargin: 18
        anchors.right: parent.right
        height: parent.height
        LockWords {
            id: title
            width: parent.width
            text: root.player?.trackTitle ?? ""
            font.pixelSize: 18
            strong: true
            color: root.ink
        }
        LockWords {
            y: title.height + 1
            width: parent.width
            text: root.hints ? Tr.t("lock.musicKeys") + (root.players.length > 1 ? ", " + Tr.t("lock.nextPlayer") : "") : [root.player?.trackArtist, root.players.length > 1 && root.player?.identity !== root.player?.trackArtist ? root.player?.identity : ""].filter(s => s).join(", ")
            color: root.hints ? LockTheme.bright : root.ink
            MouseArea {
                anchors.fill: parent
                enabled: root.players.length > 1
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.other()
            }
        }
        Rectangle {
            id: groove
            visible: root.timed
            y: buttons.y - 10
            width: parent.width
            height: 3
            color: LockTheme.alpha(root.ink, 0.3)
            Rectangle {
                width: root.timed ? parent.width * Math.min(1, root.player.position / root.player.length) : 0
                height: parent.height
                color: LockTheme.bright
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -7
                enabled: root.player?.canSeek ?? false
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: event => root.player.position = root.player.length * Math.max(0, Math.min(1, (event.x - 7) / groove.width))
            }
        }
        Row {
            id: buttons
            anchors.bottom: parent.bottom
            spacing: 4
            LockButton {
                visible: root.can("previous")
                icon: "skip-back"
                ink: root.ink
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
                ink: root.ink
                onClicked: root.run("next")
            }
        }
        LockWords {
            anchors.right: parent.right
            anchors.verticalCenter: buttons.verticalCenter
            visible: root.timed
            text: root.timed ? root.time(root.player.position) + " / " + root.time(root.player.length) : ""
            color: root.ink
        }
    }
}
