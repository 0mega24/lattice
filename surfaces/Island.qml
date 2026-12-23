pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// The living part of the bar: one row of glass pieces in the middle of the top edge, cut like the launcher's. At rest
// it is the clock, with the song folded to a slice of its cover. It changes in its place: the piece of the clock opens
// for a level, a message, a new song or a line of lyrics, and becomes the clock again. The pointer on the slice, or
// `latticectl island`, lets the row grow to the height of the launcher, with the controls of the song. The wheel changes
// the song, a right click plays or pauses.
Item {
    id: root
    required property var screen
    property bool show: true
    // On the solid bar of monocle, not on the wallpaper; and how far that has gone up.
    property bool solid: false
    property real lift: 0
    // From the middle of the screen to what stands to the right of the island.
    property real room: 600

    property bool levelOn: false
    property bool trackOn: false
    property var toast: null
    property bool pinned: false
    // The song with its controls.
    property bool asked: false
    // A player has no title for a moment while it changes the song: that is not the end of the music.
    readonly property bool titled: Media.active !== null && Media.title !== ""
    property bool song: titled
    onTitledChanged: titled ? song = true : untitled.restart()
    readonly property string mode: !show ? "clock" : levelOn ? "level" : toast ? "message" : song && (asked || trackOn) ? "song" : song && Lyrics.line && Media.playing ? "lyrics" : "clock"
    readonly property bool full: mode === "song" && asked
    // It grows only under the hand of the user: what comes by itself just widens it.
    readonly property bool grown: full || mode === "message" && over.hovered

    readonly property real low: Theme.barGroup
    readonly property real tall: Math.max(low, Math.round(Config.islandHeight * Config.textScale))
    readonly property real songTall: Math.max(tall, Math.round(Config.islandSong * Config.textScale))
    property real reach: full ? songTall : grown ? tall : low
    Behavior on reach {
        Glide {}
    }
    readonly property real grow: Math.max(0, Math.min(1, (reach - low) / Math.max(1, tall - low)))
    property real spread: full ? 1 : 0
    Behavior on spread {
        Glide {}
    }
    // The bar keeps this much clear around the middle: what always shows.
    readonly property real restWidth: dial.implicitWidth + 28 + 2 * (song && slice ? slice + Config.pieceGap : 0)
    readonly property real slice: Config.islandCover
    readonly property alias pieces: row
    // From the middle of the screen to its left end now.
    readonly property real reachLeft: width / 2 - row.x
    // From the top of the screen to the lowest it comes.
    readonly property real deep: Theme.barInset + songTall + 8
    // Against a piece of the launcher.
    readonly property real scaled: Math.min(1, reach / tall)
    readonly property color tone: solid && reach <= low ? "transparent" : Colors.glass
    readonly property int letters: Math.round(Config.islandText * Config.textScale)
    width: core.width
    height: low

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
    onSongChanged: if (!song)
        pinned = asked = false
    Timer {
        id: untitled
        interval: Motion.slow2
        onTriggered: root.song = root.titled
    }
    // A short wait before it goes, for a pointer that cuts a corner.
    Timer {
        id: hold
        interval: Config.hideDelay * 1000 / 2
        onTriggered: root.asked = root.pinned || over.hovered || below.hovered
    }
    onPinnedChanged: pinned ? asked = true : hold.restart()
    Connections {
        target: ShellState
        function onIslandSerialChanged() {
            if (root.show && root.song)
                root.pinned = !root.pinned;
        }
        function onPanelChanged() {
            root.pinned = false;
        }
    }
    // A click: it opens, or goes. Only `latticectl island` keeps it.
    function turn() {
        asked = !full;
        pinned = false;
    }
    function press(panel) {
        const p = row.mapToItem(null, 0, 0);
        ShellState.open(panel, screen, Qt.rect(p.x, p.y, row.width, row.height));
    }

    Row {
        id: row
        y: root.lift
        // The clock is in the middle of the screen; the whole row is, when it is open.
        x: root.width / 2 - (core.x + core.width / 2) * (1 - root.spread) - width / 2 * root.spread
        height: root.reach
        HoverHandler {
            id: over
            onHoveredChanged: {
                if (!hovered)
                    hold.restart();
                else if (root.mode === "song")
                    root.asked = true;
                if (root.mode === "message")
                    hovered ? toastTimer.stop() : toastTimer.restart();
            }
        }

        IslandPiece {
            id: cover
            tone: root.tone
            scaled: root.scaled
            first: true
            on: root.song && root.show && (root.slice > 0 || root.full) && ["clock", "song", "lyrics"].includes(root.mode)
            wide: root.full ? Math.round(root.songTall * 1.3) : root.slice
            picture: Media.art
            onClicked: root.turn()
            onHoveredChanged: if (hovered)
                root.asked = true
            Icon {
                anchors.centerIn: parent
                visible: Media.art === ""
                name: "music"
                color: Colors.glassBright
            }
        }
        // What a level or a message is about.
        IslandPiece {
            id: sign
            tone: root.tone
            scaled: root.scaled
            first: true
            on: root.mode === "level" || root.mode === "message"
            wide: Math.round(row.height * 1.25)
            onClicked: root.press(root.mode === "message" ? "notifications" : level.dims ? "controls" : "audio")
            // It keeps its picture while it goes.
            property bool told: false
            Connections {
                target: root
                function onModeChanged() {
                    if (sign.on)
                        sign.told = root.mode === "message";
                }
            }
            Image {
                id: face
                anchors.centerIn: parent
                width: Math.round(18 + 10 * root.grow)
                height: width
                visible: sign.told
                source: message.told?.icon ?? ""
                sourceSize: Qt.size(56, 56)
                fillMode: Image.PreserveAspectCrop
            }
            Icon {
                anchors.centerIn: parent
                visible: !sign.told || face.status !== Image.Ready
                name: sign.told ? "bell" : level.dims ? "sun" : level.kind === "mic" ? (ShellState.levelMuted ? "mic-off" : "mic") : ShellState.levelMuted ? "volume-x" : "volume"
                color: Colors.glassBright
            }
        }
        // The open piece.
        IslandPiece {
            id: core
            tone: root.tone
            scaled: root.scaled
            readonly property real most: Math.max(160, 2 * root.room - 160)
            first: !cover.on && !sign.on
            last: true
            // The controls stand below it.
            height: row.height - below.height * root.spread
            inset: Theme.tanChosen * below.height / 2 * root.spread
            wide: {
                switch (root.mode) {
                case "level":
                    return 270;
                case "message":
                    return Math.min(most, 480, root.grown ? Math.max(who.implicitWidth, what.implicitWidth) + 34 : brief.need);
                case "song":
                    return root.full ? Math.round(320 * Config.textScale) : Math.min(most, 420, peek.need);
                case "lyrics":
                    // One width for every line, so it does not jump between lines.
                    return Math.min(most, 420);
                }
                return dial.implicitWidth + 28;
            }
            onClicked: {
                switch (root.mode) {
                case "level":
                    return root.press(level.dims ? "controls" : "audio");
                case "message":
                    return root.press("notifications");
                case "song":
                    return root.turn();
                }
                root.press("dashboard");
            }

            IslandFace {
                on: root.mode === "clock"
                Row {
                    id: dial
                    anchors.centerIn: parent
                    height: parent.height
                    spacing: 10
                    IslandText {
                        id: time
                        text: Qt.formatTime(Clock.date, Config.use24Hour ? "HH:mm" : "h:mm ap")
                        weight: Font.Bold
                        font.pixelSize: Math.round(Config.islandClock * Config.textScale)
                    }
                    IslandText {
                        visible: text !== ""
                        text: Config.islandDate ? Qt.formatDate(Clock.date, Config.islandDate).toLowerCase() : ""
                        color: Colors.glassDim
                    }
                    // Bars that move with the music while something plays, from a still baseline.
                    Row {
                        id: meter
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.song && Media.playing && Audio.audible
                        spacing: 2
                        height: 14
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
                                color: Colors.glassBright
                                Behavior on height {
                                    NumberAnimation {
                                        duration: Motion.fast2
                                    }
                                }
                            }
                        }
                    }
                }
            }
            IslandFace {
                on: root.mode === "lyrics"
                IslandText {
                    x: 16
                    width: parent.width - 32
                    horizontalAlignment: Text.AlignHCenter
                    text: Lyrics.line
                }
            }
            // The song: a new one in a line, the asked one in two.
            IslandFace {
                on: root.mode === "song" && !root.full
                IslandLine {
                    id: peek
                    letters: root.letters
                    name: Media.title.replace(/\s*[([].*$/, "").replace(/\s+-\s+.*$/, "") || Media.title
                    about: Media.artist
                }
            }
            IslandFace {
                on: root.full
                IslandText {
                    id: title
                    x: 17
                    width: parent.width - 30
                    height: Math.round(root.letters * 1.4)
                    y: parent.height / 2 - height + 1
                    text: Media.title
                    weight: Font.Bold
                    font.pixelSize: Math.round(Config.islandClock * Config.textScale)
                }
                IslandText {
                    id: artist
                    x: 17
                    width: title.width
                    height: title.height
                    y: parent.height / 2 - 1
                    text: Media.artist || (Media.active?.identity ?? "")
                    color: Colors.glassDim
                }
            }
            IslandFace {
                id: level
                on: root.mode === "level"
                readonly property string kind: ShellState.level
                readonly property bool dims: kind === "brightness"
                Rectangle {
                    id: groove
                    x: 17
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 84
                    height: 3
                    color: Colors.alpha(Colors.glassInk, 0.3)
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, ShellState.levelValue))
                        height: parent.height
                        color: ShellState.levelMuted ? Colors.glassFaint : level.dims && ShellState.levelValue < 0.3 ? Colors.yellow : Colors.glassBright
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -14
                        cursorShape: Qt.PointingHandCursor
                        function set(x) {
                            const v = 100 * Math.max(0, Math.min(1, (x - 14) / groove.width));
                            level.dims ? Brightness.setPercent(v) : level.kind === "mic" ? Audio.setMicVolume(v) : Audio.setVolume(v);
                        }
                        onPressed: m => set(m.x)
                        onPositionChanged: m => set(m.x)
                    }
                }
                IslandText {
                    anchors.right: parent.right
                    anchors.rightMargin: 15
                    reserve: "100"
                    text: ShellState.levelMuted ? "off" : Math.round(ShellState.levelValue * 100)
                    weight: Font.Bold
                    font.pixelSize: Math.round(Config.islandClock * Config.textScale)
                }
            }
            IslandFace {
                id: message
                on: root.mode === "message"
                // It keeps its words while it goes.
                property var told: null
                Connections {
                    target: root
                    function onToastChanged() {
                        const t = root.toast;
                        if (!t)
                            return;
                        const words = t.body.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim();
                        message.told = {
                            icon: Notifs.icon(t),
                            name: t.summary || t.appName,
                            words: words || (t.summary ? t.appName : "")
                        };
                    }
                }
                IslandLine {
                    id: brief
                    letters: root.letters
                    opacity: Math.max(0, 1 - 2 * root.grow)
                    name: message.told?.name ?? ""
                    about: message.told?.words ?? ""
                }
                IslandText {
                    id: who
                    x: 17
                    width: parent.width - 30
                    height: title.height
                    y: parent.height / 2 - height + 1
                    opacity: Math.max(0, 2 * root.grow - 1)
                    text: message.told?.name ?? ""
                    weight: Font.Bold
                }
                IslandText {
                    id: what
                    x: 17
                    width: who.width
                    height: title.height
                    y: parent.height / 2 - 1
                    opacity: who.opacity
                    text: message.told?.words ?? ""
                    color: Colors.glassDim
                }
            }
        }
    }
    IslandControls {
        id: below
        letters: root.letters
        // The rest of the height, below the words.
        height: Math.round(root.songTall * 0.46)
        width: core.width - core.gap + Theme.tanChosen * (root.songTall - height) / 2
        x: row.x + core.x + core.width - width
        y: row.y + row.height - height
        opacity: Math.max(0, 2 * root.spread - 1)
        onHoveredChanged: if (!hovered)
            hold.restart()
    }

    TapHandler {
        parent: row
        acceptedButtons: Qt.RightButton
        onTapped: Media.command("play-pause")
    }
    WheelHandler {
        parent: row
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real turned: 0
        property bool done: false
        // One notch, or one push of the fingers, is one song.
        onWheel: w => {
            const d = w.angleDelta.y || w.angleDelta.x;
            if (w.phase === Qt.NoScrollPhase || !done && Math.abs(turned += d) >= 120) {
                done = w.phase !== Qt.NoScrollPhase;
                Media.command(d > 0 ? "previous" : "next");
            }
        }
        onActiveChanged: if (!active) {
            turned = 0;
            done = false;
        }
    }
}
