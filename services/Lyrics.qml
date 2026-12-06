pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Synced lyrics from lrclib.net for the playing track. Off until
// Config.lyrics is on, because the track name is sent to lrclib.
Singleton {
    id: root
    readonly property bool enabled: Config.lyrics
    property var lines: [] // [{t: seconds, text}]
    property string key: ""
    // Position ticks once a second (Media), so the line can lag by up to a second.
    readonly property real position: Media.active?.position ?? 0
    readonly property string line: {
        let current = "";
        for (const l of lines) {
            if (l.t > position)
                break;
            current = l.text;
        }
        return current;
    }

    readonly property string wanted: enabled && Media.title && Media.artist ? `${Media.artist}\n${Media.title}` : ""
    onWantedChanged: {
        lines = [];
        if (wanted && wanted !== key)
            fetchDelay.restart();
    }
    // Skipping through tracks quickly sends one request, for the track that stays.
    Timer {
        id: fetchDelay
        interval: 800
        onTriggered: {
            root.key = root.wanted;
            const duration = Math.round(Media.active?.length ?? 0);
            fetch.command = ["curl", "-fsS", "--max-time", "10", "--get", "-A", "lattice-shell", "--data-urlencode", "artist_name=" + Media.artist, "--data-urlencode", "track_name=" + Media.title].concat(duration > 0 ? ["--data", "duration=" + duration] : []).concat(["https://lrclib.net/api/get"]);
            fetch.running = true;
        }
    }
    function parse(synced) {
        const out = [];
        for (const raw of (synced || "").split("\n")) {
            const m = raw.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$/);
            if (m && m[3])
                out.push({
                    t: Number(m[1]) * 60 + Number(m[2]),
                    text: m[3]
                });
        }
        return out;
    }
    Process {
        id: fetch
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (root.key === root.wanted)
                        root.lines = root.parse(JSON.parse(text).syncedLyrics);
                } catch (e) {
                    root.lines = [];
                }
            }
        }
    }
}
