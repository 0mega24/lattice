pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import qs.theme
import qs.services
import qs.components

// Everything that has a level, side by side, a thin column each, cut where its level is (Config.controlsLevels says which, in order).
// Beside them their names and numbers, and below those a box for where the sound goes, and one for where it comes from.
Item {
    id: root
    property var panel
    readonly property real gap: panel.gap
    implicitHeight: Math.max(Config.controlsLevel * Config.textScale, names.natural + [outs, ins].reduce((a, s) => a + (s.visible ? s.natural + gap : 0), 0))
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
                slant: root.panel.side
                width: root.thin
                height: root.height
                value: program ? program.audio?.volume ?? 0 : modelData === "volume" ? Audio.volume / 100 : modelData === "microphone" ? Audio.micVolume / 100 : Brightness.percent / 100
                off: program ? program.audio?.muted ?? false : modelData === "volume" ? Audio.muted : modelData === "microphone" && Audio.micMuted
                icon: program ? "" : modelData === "volume" ? (off ? "volume-x" : "volume") : modelData === "microphone" ? (off ? "mic-off" : "mic") : "sun"
                picture: program ? Spaces.iconOf(app) : ""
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
    // How far a box beside the columns stands to the right.
    function aside(box) {
        return panel.side * (height / 2 - box.y - box.height / 2);
    }
    readonly property real from: fits * (thin + gap)
    RibbonSheet {
        id: names
        panel: root.panel
        x: root.from + root.aside(names)
        width: root.width - root.from
        height: root.height - [outs, ins].reduce((a, s) => a + (s.visible ? s.height + root.gap : 0), 0)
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
    // Each gets what it needs; when that is too much, the inputs a third and the outputs the rest.
    readonly property real spare: height - Math.min(names.natural, height / 2) - 2 * gap
    readonly property bool tight: outs.natural + ins.natural > spare
    RibbonNodes {
        id: outs
        panel: root.panel
        title: Tr.t("sound.output")
        nodes: Audio.sinks
        used: Audio.sink
        x: root.from + root.aside(outs)
        y: root.height - height - (ins.visible ? ins.height + root.gap : 0)
        width: root.width - root.from
        height: root.tight ? Math.min(natural, whole(root.spare - ins.height)) : natural
        onPicked: node => Pipewire.preferredDefaultAudioSink = node
    }
    RibbonNodes {
        id: ins
        panel: root.panel
        title: Tr.t("sound.input")
        nodes: Audio.sources
        used: Audio.source
        input: true
        x: root.from + root.aside(ins)
        y: root.height - height
        width: root.width - root.from
        height: root.tight ? Math.min(natural, whole(Math.max(root.spare / 3, root.spare - outs.natural))) : natural
        onPicked: node => Pipewire.preferredDefaultAudioSource = node
    }
}
