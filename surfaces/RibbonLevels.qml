pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import qs.theme
import qs.services
import qs.components

// Everything that has a level, side by side, a thin column each, cut where its level is (Config.controlsLevels says which, in order).
// Beside them their names and numbers, and below those where the sound goes, and where it comes from when there is a choice.
Item {
    id: root
    property var panel
    readonly property real gap: panel.gap
    implicitHeight: Config.controlsLevel * Config.textScale
    // The names keep their room: many columns get thinner.
    readonly property real thin: Math.min(Config.controlsColumn * Config.textScale, Math.max(20, (width - 180 * Config.textScale) / Math.max(1, levels.length) - gap))
    // As many columns as fit; the list has all of them, and the wheel works there too.
    readonly property int fits: Math.min(levels.length, Math.floor((width - 180 * Config.textScale) / (thin + gap) + 0.01))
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
        id: columns
        spacing: root.gap
        Repeater {
            id: all
            model: root.levels
            RibbonLevel {
                required property var modelData
                readonly property var program: typeof modelData === "string" ? null : modelData
                readonly property string app: program ? program.properties["application.name"] || program.description || program.name : ""
                required property int index
                panel: root.panel
                visible: index < root.fits
                main: modelData === "volume"
                width: root.thin
                height: root.height
                value: program ? program.audio?.volume ?? 0 : modelData === "volume" ? Audio.volume / 100 : modelData === "microphone" ? Audio.micVolume / 100 : Brightness.percent / 100
                off: program ? program.audio?.muted ?? false : modelData === "volume" ? Audio.muted : modelData === "microphone" && Audio.micMuted
                icon: program ? "" : modelData === "volume" ? (off ? "volume-x" : "volume") : modelData === "microphone" ? (off ? "mic-off" : "mic") : "sun"
                picture: program ? Quickshell.iconPath(DesktopEntries.heuristicLookup(app)?.icon ?? "", true) : ""
                readonly property string words: program ? app : modelData === "volume" ? Tr.t("level.volume") : modelData === "microphone" ? Tr.t("level.microphone") : Tr.t("level.brightness")
                // A program without an icon has the start of its name.
                word: app.slice(0, 2)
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
    readonly property real from: fits * (thin + gap)
    RibbonSheet {
        id: names
        panel: root.panel
        x: root.from
        width: root.width - x
        height: root.height - (ways.visible ? ways.height + root.gap : 0)
        Repeater {
            model: all.count
            RibbonLevelName {
                required property int index
                panel: root.panel
                level: all.itemAt(index)
                words: level?.words ?? ""
            }
        }
    }
    RibbonSheet {
        id: ways
        panel: root.panel
        x: root.from
        y: root.height - height
        width: root.width - x
        // Half of the height, or more where the names leave some.
        height: Math.min(natural, whole(Math.max((root.height - root.gap) / 2, root.height - root.gap - names.natural)))
        visible: nodes.length > 0
        readonly property var nodes: Audio.sinks.concat(Audio.sources.length > 1 ? Audio.sources : [])
        Repeater {
            model: ways.nodes
            RibbonRow {
                required property var modelData
                required property int index
                readonly property int nth: modelData.isSink ? index : index - Audio.sinks.length
                panel: root.panel
                key: nth > 8 ? "" : modelData.isSink ? String(nth + 1) : "!@#$%^&*(".charAt(nth)
                live: modelData === (modelData.isSink ? Audio.sink : Audio.source)
                icon: !modelData.isSink ? "mic" : /head|ear|bud|bluez/i.test(modelData.name + modelData.description) ? "headphones" : "speaker"
                words: Audio.nameOf(modelData)
                onUsed: {
                    if (modelData.isSink)
                        Pipewire.preferredDefaultAudioSink = modelData;
                    else
                        Pipewire.preferredDefaultAudioSource = modelData;
                }
            }
        }
    }
}
