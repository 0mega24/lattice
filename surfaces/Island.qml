pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

// The living part of the bar: one row of glass pieces in the middle of the top edge, cut like the launcher's. At rest
// it is the clock, with the song folded to a slice of its cover. It changes in its place: the piece of the clock opens
// for a level, a message, a new song or a line of lyrics, and becomes the clock again. The pointer on the slice, or
// `latticectl island`, lets the row grow to the height of the launcher, with the controls of the song. The wheel changes
// the song (or the level that shows), a right click plays or pauses.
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
    property var last: null
    // A small change of state (ShellState.tell).
    property var news: null
    property bool pinned: false
    // The song with its controls.
    property bool asked: false
    // A player has no title for a moment while it changes the song: that is not the end of the music.
    readonly property bool titled: Media.active !== null && Media.title !== ""
    property bool song: titled
    onTitledChanged: titled ? song = true : untitled.restart()
    // How far its pieces have become those of the dashboard. A level or a message still shows in its place then.
    property real given: 0
    readonly property bool lent: given > 0
    property real calm: mode === "clock" ? 1 : 0
    Behavior on calm {
        enabled: root.given === 1
        Glide {}
    }
    readonly property real away: given * calm
    // Where a piece of the dashboard comes from, in the window, or null: {x, y, w, h, before, after, radius, tone}.
    function placeOf(name) {
        const item = {
            music: cover,
            today: core,
            weather: side
        }[name];
        if (!show || !item || item.shown < 0.5 || item === side && side.fact?.[4] !== "weather")
            return null;
        const gap = item.gap * item.shown;
        return {
            x: x + row.x + item.x + gap,
            y: y + row.y,
            w: item.width - gap,
            h: row.height,
            before: item.first ? 0 : Theme.tanChosen,
            after: item.last ? 0 : Theme.tanChosen,
            radius: Theme.radiusPiece * scaled,
            tone
        };
    }
    // A message is not here while the list of them is open, and what is coming up not while the day is.
    readonly property bool listed: ShellState.shows("notifications") || lent && ShellState.dash === "today" && (toast?.stays ?? false)
    // Read in the list, it is not told again after that.
    onListedChanged: if (listed && toast && !toast.stays)
        Notifs.dropToast(toast.id)
    // One that waits for an answer, or that nobody may miss, does not go by itself.
    function waits(notice) {
        return !!notice && (notice.stays === true || notice.urgency === 2 && !listed);
    }
    readonly property string mode: !show ? "clock" : levelOn ? "level" : toast && !listed ? "message" : news ? "news" : song && !lent && (asked || trackOn) ? "song" : song && !lent && Lyrics.line && Media.playing ? "lyrics" : "clock"
    // The icon of what it tells now, or nothing: a slice of the bar with the same one steps back until it is over (StatusSlice.qml).
    readonly property string sign: mode === "level" ? level.sign : mode === "news" ? news.icon : mode === "message" && face.status !== Image.Ready ? toast.sign ?? "bell" : ""
    // What the bar around it shows already, so it is not here once more.
    property var around: []
    readonly property var told: [["messages", "notifications"], ["weather", "weather"], ["battery", "status"]].filter(k => around.includes(k[1])).map(k => k[0])
    readonly property bool full: mode === "song" && asked
    // It grows only under the hand of the user: what comes by itself just widens it.
    // The cover beside the clock at rest (Config.islandArt).
    readonly property bool arty: song && slice > 0 && (Config.islandArt === "always" || Config.islandArt === "playing" && Media.playing)
    readonly property bool grown: full || (mode === "message" || mode === "level") && over.hovered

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
    readonly property real restWidth: dial.implicitWidth + 28 + (arty ? slice + Config.pieceGap : 0) + (side.has ? side.wide + Config.pieceGap : 0)
    readonly property real slice: Config.islandCover
    readonly property alias pieces: row
    // From the middle of the screen to its left end now.
    readonly property real reachLeft: row.width / 2
    // From the top of the screen to the lowest it comes.
    readonly property real deep: Theme.barInset + songTall + 8
    // Against a piece of the launcher.
    readonly property real scaled: Math.min(1, reach / tall)
    // Without glass the words stand on the wallpaper, in the white of the big clock.
    readonly property bool bare: !Config.islandGlass && !solid && reach <= low
    readonly property color tone: bare || solid && reach <= low ? "transparent" : Colors.glass
    readonly property color ink: bare ? Colors.shade(Colors.baseSat * 0.6, 0.97) : Colors.glassInk
    readonly property color quiet: bare ? ink : Colors.glassDim
    readonly property int letters: Math.round(Config.islandText * Config.textScale)
    width: core.width
    height: low

    Timer {
        id: levelTimer
        interval: Config.levelTime * 1000
        // It stays while the pointer is on it.
        onTriggered: over.hovered ? restart() : root.levelOn = false
    }
    Connections {
        target: ShellState
        function onLevelSerialChanged() {
            root.levelOn = true;
            levelTimer.restart();
        }
        function onNewsChanged() {
            // A hand on the level sees there what it changes.
            if (root.mode === "level" && root.grown)
                return;
            root.news = ShellState.news;
            newsTimer.restart();
        }
        function onTrackPeekSerialChanged() {
            root.trackOn = true;
            trackTimer.restart();
        }
    }
    // Its time counts from when it shows: a level or a message goes first.
    Timer {
        id: newsTimer
        interval: Config.newsTime * 1000
        running: root.mode === "news"
        onTriggered: root.news = null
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
            // The newest; when it goes, one that waits for an answer is back.
            const now = Notifs.toasts.includes(root.toast) && Notifs.toasts[0] === root.toast ? root.toast : Notifs.toasts[0] !== root.last ? Notifs.toasts[0] : Notifs.toasts.find(t => root.waits(t));
            root.last = Notifs.toasts[0];
            if (now === root.toast)
                return;
            root.toast = now ?? null;
            if (now && !root.waits(now))
                toastTimer.restart();
        }
    }
    Timer {
        id: toastTimer
        interval: Config.toastTime * 1000
        onTriggered: {
            if (root.toast && !root.waits(root.toast))
                Notifs.dropToast(root.toast.id);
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
    function press(panel, piece) {
        if (piece)
            ShellState.dash = piece;
        const p = row.mapToItem(null, 0, 0);
        ShellState.open(panel, screen, Qt.rect(p.x, p.y, row.width, row.height));
    }

    Row {
        id: row
        y: root.lift
        // The row as a whole is in the middle, so it is even with something on one side, on both or on none.
        anchors.horizontalCenter: parent.horizontalCenter
        height: root.reach
        HoverHandler {
            id: over
            margin: Theme.barInset
            onHoveredChanged: {
                if (!hovered)
                    hold.restart();
                else if (root.mode === "song")
                    root.asked = true;
                if (root.mode === "message")
                    hovered || root.waits(root.toast) ? toastTimer.stop() : toastTimer.restart();
            }
        }

        IslandPiece {
            id: cover
            away: root.away
            calm: root.calm
            lent: root.lent
            taken: Config.dashboardTabs.includes("music") && root.placeOf("music") !== null
            tone: root.tone
            scaled: root.scaled
            first: true
            on: root.song && root.show && (root.full || root.slice > 0 && (root.mode === "song" || ["clock", "lyrics"].includes(root.mode) && (root.arty || over.hovered)))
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
            away: root.away
            calm: root.calm
            lent: root.lent
            tone: root.tone
            scaled: root.scaled
            first: true
            on: ["level", "message", "news"].includes(root.mode)
            wide: Math.round(row.height * 1.25)
            onClicked: root.mode === "message" ? root.press("notifications") : root.mode === "news" ? root.news = null : level.mute()
            // It keeps its picture while it goes.
            property bool told: false
            Connections {
                target: root
                function onModeChanged() {
                    if (sign.on)
                        sign.told = root.mode !== "level";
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
                name: sign.told ? message.told?.sign ?? "bell" : level.sign
                color: sign.told && message.told?.tone || Colors.glassBright
            }
        }
        // The open piece.
        IslandPiece {
            id: core
            away: root.away
            calm: root.calm
            lent: root.lent
            taken: Config.dashboardTabs.includes("today") && root.placeOf("today") !== null
            tone: root.tone
            scaled: root.scaled
            readonly property real most: Math.max(160, 2 * root.room - 160)
            first: !cover.on && !sign.on
            last: !side.on && !swap.on
            // The controls stand below it.
            height: row.height - below.height * root.spread
            inset: Theme.tanChosen * below.height / 2 * root.spread
            wide: {
                switch (root.mode) {
                case "level":
                    return root.grown ? 340 : 270;
                case "message":
                    return Math.min(most, 480, root.grown ? Math.max(who.implicitWidth, what.implicitWidth) + 34 : brief.need);
                case "news":
                    return Math.min(most, 480, brief.need);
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
                    return;
                case "message":
                    return root.press("notifications");
                case "news":
                    return root.news = null;
                case "song":
                    return root.turn();
                }
                root.press("dashboard", "today");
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
                        readonly property string now: Qt.formatTime(Clock.date, Config.use24Hour ? "HH:mm" : "h:mm ap")
                        // The colon of the big clock.
                        textFormat: Text.StyledText
                        text: Config.clockAccent ? now.replace(":", `<font color="${Colors.glassBright}">:</font>`) : now
                        weight: Font.Bold
                        font.pixelSize: Math.round(Config.islandClock * Config.textScale)
                        color: root.ink
                    }
                    IslandText {
                        visible: text !== ""
                        text: Config.islandDate ? Tr.date(Clock.date, Config.islandDate).toLowerCase() : ""
                        color: root.quiet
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
                    color: root.ink
                }
            }
            // The song: a new one in a line, the asked one in two.
            IslandFace {
                on: root.mode === "song" && !root.full
                IslandLine {
                    id: peek
                    letters: root.letters
                    ink: root.ink
                    quiet: root.quiet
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
                readonly property bool mic: kind === "mic"
                readonly property var nodes: dims ? [] : mic ? Audio.sources : Audio.sinks
                readonly property var node: dims ? null : mic ? Audio.source : Audio.sink
                // As it is now, also while a hand is on it.
                readonly property real value: dims ? ShellState.levelValue : (mic ? Audio.micVolume : Audio.volume) / 100
                readonly property string sign: dims ? "sun" : mic ? (off ? "mic-off" : "mic") : off ? "volume-x" : "volume"
                readonly property bool off: !dims && (mic ? Audio.micMuted : Audio.muted)
                function set(percent) {
                    dims ? Brightness.setPercent(percent) : mic ? Audio.setMicVolume(percent) : Audio.setVolume(percent);
                }
                function mute() {
                    if (!dims)
                        mic ? Audio.toggleMic() : Audio.toggleMute();
                }
                function other() {
                    const to = nodes[(nodes.indexOf(node) + 1) % nodes.length];
                    mic ? Pipewire.preferredDefaultAudioSource = to : Pipewire.preferredDefaultAudioSink = to;
                }
                // Under the pointer: what it is the level of.
                IslandText {
                    x: 17
                    y: 5
                    width: number.x - 24
                    height: Math.round(root.letters * 1.4)
                    opacity: Math.max(0, 2 * root.grow - 1)
                    text: level.dims ? Tr.t("level.brightness") : Audio.nameOf(level.node)
                }
                Rectangle {
                    id: groove
                    x: 17
                    y: (parent.height - 3) / 2 + 11 * root.grow
                    width: number.x - 32
                    height: 3
                    color: Colors.alpha(root.ink, 0.3)
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, level.value))
                        height: parent.height
                        color: level.off ? Colors.glassFaint : level.dims && level.value < 0.3 ? Colors.yellow : Colors.glassBright
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -14
                        cursorShape: Qt.PointingHandCursor
                        function set(x) {
                            level.set(100 * Math.max(0, Math.min(1, (x - 14) / groove.width)));
                        }
                        onPressed: m => set(m.x)
                        onPositionChanged: m => set(m.x)
                    }
                }
                IslandText {
                    id: number
                    anchors.right: parent.right
                    anchors.rightMargin: 15
                    textFormat: Text.StyledText
                    text: level.off ? Tr.t("level.muted") : Theme.digits(Math.round(level.value * 100))
                    weight: Font.Bold
                    font.pixelSize: Math.round((Config.islandClock + 6 * root.grow) * Config.textScale)
                    color: root.ink
                }
            }
            IslandFace {
                id: message
                on: root.mode === "message" || root.mode === "news"
                // It keeps its words while it goes.
                property var told: null
                Connections {
                    target: root
                    function onModeChanged() {
                        if (root.mode === "news")
                            onNewsChanged();
                    }
                    function onNewsChanged() {
                        const n = root.news;
                        if (n && root.mode === "news")
                            message.told = {
                                icon: "",
                                sign: n.icon,
                                tone: n.tone,
                                name: n.name,
                                words: n.about
                            };
                    }
                    function onToastChanged() {
                        const t = root.toast;
                        if (!t)
                            return;
                        const words = t.body.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim();
                        message.told = {
                            icon: Notifs.icon(t),
                            sign: t.sign ?? "bell",
                            name: t.summary || t.appName,
                            words: words || (t.summary ? t.appName : "")
                        };
                    }
                }
                IslandLine {
                    id: brief
                    letters: root.letters
                    ink: root.ink
                    quiet: root.quiet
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
        // To the next output or input, while the pointer is on the level.
        IslandPiece {
            id: swap
            away: root.away
            calm: root.calm
            lent: root.lent
            last: true
            on: root.mode === "level" && root.grown && level.nodes.length > 1
            wide: root.tall
            tone: root.tone
            scaled: root.scaled
            onClicked: level.other()
            Icon {
                anchors.centerIn: parent
                name: "arrow-right-left"
                size: 20
                color: Colors.glassBright
            }
        }
        // The other side of the clock: the first of Config.islandSide that has something to say.
        IslandPiece {
            id: side
            away: root.away
            calm: root.calm
            lent: root.lent
            taken: Config.dashboardTabs.includes("weather") && root.placeOf("weather") !== null
            // Listens for the music while there may be some.
            readonly property Uses ears: Uses {
                on: root.show && root.song && Media.playing && Config.islandSide.includes("music")
                count: by => Audio.meterUsers += by
            }
            readonly property var battery: UPower.displayDevice
            readonly property var facts: ({
                    music: root.song && Media.playing && Audio.here ? ["", "", "dashboard", "", "music"] : null,
                    messages: Notifs.count ? ["bell", String(Notifs.count), "notifications"] : null,
                    weather: Weather.ready ? [Weather.icon, Math.round(Weather.temperature) + "°", "dashboard", "", "weather"] : null,
                    battery: battery.isPresent && battery.isLaptopBattery ? ["battery", String(Math.round(battery.percentage * 100)), "dashboard", [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged].includes(battery.state) ? Colors.green : battery.percentage * 100 < Config.batteryLow ? Colors.red : "", "system"] : null
                })
            readonly property var fact: facts[Config.islandSide.find(k => facts[k] && !root.told.includes(k))] ?? null
            readonly property bool has: root.show && fact !== null
            // It keeps its words while it goes.
            property var told: ["bell", "", ""]
            onFactChanged: if (fact)
                told = fact
            Component.onCompleted: if (fact)
                told = fact
            last: true
            on: has && ["clock", "lyrics"].includes(root.mode)
            // As wide as the cover on the left.
            wide: Math.max(root.slice, saying.implicitWidth + 20)
            tone: root.tone
            scaled: root.scaled
            onClicked: root.press(told[2], told[4])
            Row {
                id: saying
                anchors.centerIn: parent
                height: parent.height
                spacing: 5
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: side.told[0] !== ""
                    name: side.told[0]
                    size: 15
                    color: side.told[3] || Colors.glassBright
                }
                IslandText {
                    visible: side.told[1] !== ""
                    text: side.told[1]
                    color: root.ink
                }
                // Bars that move with the music, from a still baseline.
                MusicBars {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: side.told[4] === "music"
                    live: visible && side.on
                    height: 14
                    color: Colors.glassBright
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
            if (root.mode === "level")
                return level.set(100 * level.value + d / 24);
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
