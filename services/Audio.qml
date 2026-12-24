pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.config
import "soundnames.js" as Names

Singleton {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property int volume: sink?.audio ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property int micVolume: source?.audio ? Math.round(source.audio.volume * 100) : 0
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio !== null && n.isSink && !n.isStream)
    readonly property var sources: Pipewire.nodes.values.filter(n => n.audio !== null && !n.isSink && !n.isStream)
    // The name of an output or input, without that of its card where others have the same one.
    function nameOf(node) {
        const plain = n => n?.description || n?.name || "";
        return Names.short(plain(node), sinks.concat(sources).map(plain));
    }
    // The programs that play. One that listens is no sink.
    readonly property var streams: Pipewire.nodes.values.filter(n => n.audio !== null && n.isSink && n.isStream)
    readonly property string icon: muted || volume === 0 ? "󰝟" : volume < 34 ? "󰕿" : volume < 67 ? "󰖀" : "󰕾"
    // Changes during startup are device enumeration, not user actions.
    property bool settled: false

    PwObjectTracker {
        objects: Pipewire.nodes.values.filter(n => n.audio !== null)
    }

    // Output level meter for the level bars. Loud music has a steady peak,
    // so bars follow how far each peak rises above a running average.
    // `levels` holds the most recent values, newest first, so neighboring
    // bars ripple. Runs only while something shows it.
    property int meterUsers: 0
    property real meterFloor: 0
    property var levels: [0, 0, 0, 0, 0]
    // The bars take a step so many times a second, and not one for each of the 47 peaks: every step draws each window that has bars,
    // and the glass below it.
    readonly property int rate: UPower.onBattery ? Config.barsRateBattery : Config.barsRate
    // The highest rise since the last step.
    property real loudest: 0
    Timer {
        interval: 1000 / Math.max(1, root.rate)
        repeat: true
        running: root.meterUsers > 0 && root.audible && root.rate > 0
        onTriggered: {
            // Rise at once, fall gradually, as fast at every rate.
            root.levels = [Math.max(root.loudest, root.levels[0] * Math.pow(0.8, 47 / root.rate))].concat(root.levels.slice(0, 4));
            root.loudest = 0;
        }
    }
    // True while the output actually carries sound. A paused or silent
    // player stops sending peaks, which the timer below notices.
    property bool audible: false
    Timer {
        id: silence
        interval: 600
        onTriggered: root.audible = false
    }
    // What plays comes out of this computer, and not out of another one that the same player controls. A quiet moment does not end it.
    property bool here: false
    onAudibleChanged: if (audible)
        here = true
    Timer {
        interval: 5000
        running: root.here && !root.audible
        onTriggered: root.here = false
    }
    PwNodePeakMonitor {
        node: root.sink
        enabled: root.meterUsers > 0 && Media.playing
        onPeakChanged: {
            root.audible = peak > 0.01;
            silence.restart();
            root.meterFloor = root.meterFloor * 0.92 + peak * 0.08;
            root.loudest = Math.max(root.loudest, Math.min(1, (peak - root.meterFloor * 0.85) / (root.meterFloor * 0.3 + 0.02)));
        }
    }
    Timer {
        running: true
        interval: 1500
        onTriggered: root.settled = true
    }
    onVolumeChanged: if (settled)
        ShellState.showLevel("volume", volume / 100)
    onMutedChanged: if (settled)
        ShellState.showLevel("volume", volume / 100)
    onMicMutedChanged: if (settled)
        ShellState.showLevel("mic", micVolume / 100)

    function setVolume(value) {
        if (sink?.audio) {
            sink.audio.muted = false;
            sink.audio.volume = Math.max(0, Math.min(1, value / 100));
        }
    }
    function toggleMute() {
        if (sink?.audio)
            sink.audio.muted = !sink.audio.muted;
    }
    function setMicVolume(value) {
        if (source?.audio)
            source.audio.volume = Math.max(0, Math.min(1, value / 100));
    }
    function toggleMic() {
        if (source?.audio)
            source.audio.muted = !source.audio.muted;
    }
}
