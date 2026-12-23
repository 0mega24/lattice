pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Screen recording state. The recording itself runs in the record helper,
// detached from the shell, so reloading or restarting the shell never cuts a
// recording short. This service only starts/stops it and watches its state file.
Singleton {
    id: root
    property bool recording: false
    property real startedAt: 0
    property string file: ""
    readonly property int elapsed: recording && startedAt > 0 ? Math.max(0, Math.floor((Clock.date.getTime() - startedAt) / 1000)) : 0
    property rect region: Qt.rect(0, 0, 0, 0)
    property string error: ""
    readonly property bool stopping: stopper.running

    function format(seconds) {
        const m = Math.floor(seconds / 60), s = seconds % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }
    // Region in global logical coordinates, as wf-recorder's -g expects.
    function start(x, y, w, h, sound, format) {
        if (recording)
            return;
        // H.264 with 4:2:0 chroma needs even dimensions.
        w = Math.max(2, Math.round(w) - Math.round(w) % 2);
        h = Math.max(2, Math.round(h) - Math.round(h) % 2);
        error = "";
        region = Qt.rect(Math.round(x), Math.round(y), w, h);
        Quickshell.execDetached(["env", "RECORD_DIR=" + Config.recordingFolder, "GIF_RATE=" + Config.gifRate, "GIF_WIDTH=" + Config.gifWidth, Config.ctl, "run", "record", "start", region.x + "," + region.y + " " + w + "x" + h, sound || "none", format || "mp4"]);
        recording = true;
        startedAt = Date.now();
    }
    function stop() {
        if (!stopper.running) {
            error = "";
            stopper.running = true;
        }
    }
    function openFolder() {
        if (file)
            Quickshell.execDetached(["xdg-open", file.substring(0, file.lastIndexOf("/"))]);
    }
    // Read the recorder's durable state directly, including after a reload.
    // The stop control must not depend on a successful status subprocess.
    FileView {
        id: state
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shell-recording"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const lines = text().trim().split("\n");
            root.recording = /^\d+$/.test(lines[0]) && Number(lines[1]) > 0 && !!lines[2];
            if (root.recording) {
                root.startedAt = Number(lines[1]) * 1000;
                root.file = lines[2];
                const rect = (lines[3] || "").match(/^(-?\d+),(-?\d+) (\d+)x(\d+)$/);
                if (rect)
                    root.region = Qt.rect(Number(rect[1]), Number(rect[2]), Number(rect[3]), Number(rect[4]));
            }
        }
        onLoadFailed: {
            root.recording = false;
            root.startedAt = 0;
        }
    }
    Process {
        id: stopper
        command: [Config.ctl, "run", "record", "stop"]
        onExited: (code, exitStatus) => {
            if (code !== 0)
                root.error = "Could not stop recording. Try latticectl run record stop in a terminal.";
            if (root.error)
                Quickshell.execDetached(["notify-send", "-u", "critical", "Recording", root.error]);
            state.reload();
        }
    }
    onRecordingChanged: Clock.secondUsers += recording ? 1 : -1
}
