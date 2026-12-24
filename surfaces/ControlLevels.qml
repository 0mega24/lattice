pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.services

// Everything that has a level, side by side, a slice each: Config.controlsLevels says which, in order.
Item {
    id: root
    property var panel
    readonly property real gap: panel.gap
    readonly property real wish: levels.length * (panel.fold + 8 + gap) - gap
    readonly property real thick: (width - (levels.length - 1) * gap) / Math.max(1, levels.length)
    height: panel.levelTall
    readonly property var levels: {
        const all = [];
        for (const name of Config.controlsLevels) {
            if (name === "programs")
                all.push(...Audio.streams);
            else if (name !== "brightness" || Brightness.available)
                all.push(name);
        }
        return all;
    }
    Row {
        spacing: root.gap
        Repeater {
            model: root.levels
            ControlLevel {
                required property var modelData
                required property int index
                readonly property var program: typeof modelData === "string" ? null : modelData
                readonly property string app: program ? program.properties["application.name"] || program.description || program.name : ""
                panel: root.panel
                width: root.thick
                past: index === root.levels.length - 1 ? root.panel.past : 0
                value: program ? program.audio?.volume ?? 0 : modelData === "volume" ? Audio.volume / 100 : modelData === "microphone" ? Audio.micVolume / 100 : Brightness.percent / 100
                off: program ? program.audio?.muted ?? false : modelData === "volume" ? Audio.muted : modelData === "microphone" && Audio.micMuted
                icon: program ? "" : modelData === "volume" ? (off ? "volume-x" : "volume") : modelData === "microphone" ? (off ? "mic-off" : "mic") : "sun"
                picture: program ? Quickshell.iconPath(DesktopEntries.heuristicLookup(app)?.icon ?? "", true) : ""
                // A program without an icon has the start of its name.
                word: app.slice(0, 2)
                figure: Math.round(100 * value)
                onMoved: v => {
                    if (!program)
                        modelData === "volume" ? Audio.setVolume(v) : modelData === "microphone" ? Audio.setMicVolume(v) : Brightness.setPercent(v);
                    else if (program.audio)
                        program.audio.volume = v / 100;
                }
                onUsed: {
                    if (!program)
                        modelData === "volume" ? Audio.toggleMute() : modelData === "microphone" ? Audio.toggleMic() : undefined;
                    else if (program.audio)
                        program.audio.muted = !off;
                }
            }
        }
    }
}
