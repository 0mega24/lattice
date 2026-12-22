pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property var players: Mpris.players.values
    property var manual: null
    readonly property var active: {
        if (manual && players.includes(manual))
            return manual;
        return players.find(p => p.isPlaying) ?? players[0] ?? null;
    }
    readonly property bool playing: active?.isPlaying ?? false
    readonly property string title: active?.trackTitle || active?.identity || ""
    readonly property string artist: active?.trackArtist || ""
    readonly property string art: active?.trackArtUrl || ""

    // play-pause, next, previous: media keys reach the shell over IPC, no playerctl needed.
    function command(action) {
        const p = active;
        if (!p)
            return;
        if (action === "play-pause" && p.canTogglePlaying)
            p.togglePlaying();
        else if (action === "play" && p.canPlay)
            p.play();
        else if (action === "pause" && p.canPause)
            p.pause();
        else if (action === "next" && p.canGoNext)
            p.next();
        else if (action === "previous" && p.canGoPrevious)
            p.previous();
    }
    function format(seconds) {
        if (!isFinite(seconds) || seconds < 0)
            return "0:00";
        const s = Math.floor(seconds);
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    // Players do not report their position while they play: it moves with the clock, and only
    // while something shows it.
    property int positionUsers: 0
    readonly property bool ticking: playing && positionUsers > 0
    onTickingChanged: {
        Clock.secondUsers += ticking ? 1 : -1;
        active?.positionChanged();
    }
    Connections {
        target: Clock
        enabled: root.ticking
        function onDateChanged() {
            root.active?.positionChanged();
        }
    }
}
