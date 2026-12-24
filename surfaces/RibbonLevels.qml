pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import qs.theme
import qs.services
import qs.components

// Everything that has a level, side by side, a column each, cut where its level is (Config.controlsLevels says which, in order). Below
// them where the sound goes, and where it comes from when there is a choice.
Item {
    id: root
    property var panel
    readonly property real gap: panel.gap
    readonly property real footed: Math.round(56 * Config.textScale)
    readonly property real chipped: chips.rows * (chips.tall + gap)
    implicitHeight: Config.controlsLevel * Config.textScale + chipped
    readonly property var levels: {
        const all = [];
        for (const name of Config.controlsLevels) {
            if (name === "programs")
                all.push(...Audio.streams);
            else if (name !== "brightness" || Brightness.available)
                all.push(name);
        }
        return all.slice(0, 8);
    }
    Row {
        id: columns
        spacing: root.gap
        Repeater {
            model: root.levels
            RibbonLevel {
                required property var modelData
                readonly property var program: typeof modelData === "string" ? null : modelData
                readonly property string app: program ? program.properties["application.name"] || program.description || program.name : ""
                panel: root.panel
                main: modelData === "volume"
                width: (root.width - (root.levels.length - 1) * root.gap) / Math.max(1, root.levels.length)
                height: Math.max(80, root.height - root.chipped)
                value: program ? program.audio?.volume ?? 0 : modelData === "volume" ? Audio.volume / 100 : modelData === "microphone" ? Audio.micVolume / 100 : Brightness.percent / 100
                off: program ? program.audio?.muted ?? false : modelData === "volume" ? Audio.muted : modelData === "microphone" && Audio.micMuted
                icon: program ? "" : modelData === "volume" ? (off ? "volume-x" : "volume") : modelData === "microphone" ? (off ? "mic-off" : "mic") : "sun"
                picture: program ? Quickshell.iconPath(DesktopEntries.heuristicLookup(app)?.icon ?? "", true) : ""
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
    // As many in a line as fit with their names; the lines are full.
    Item {
        id: chips
        readonly property real tall: Math.round(48 * Config.textScale)
        readonly property var nodes: Audio.sinks.concat(Audio.sources.length > 1 ? Audio.sources : [])
        readonly property int most: root.width > 0 && nodes.length > 3 || nodes.some(n => (n.description || n.name).length > 16) ? 2 : 3
        readonly property int rows: Math.ceil(nodes.length / most)
        y: root.height - height
        width: root.width
        height: rows * (tall + root.gap) - root.gap
        Repeater {
            model: chips.nodes
            Item {
                id: chip
                required property var modelData
                required property int index
                readonly property int nth: modelData.isSink ? index : index - Audio.sinks.length
                readonly property string key: nth > 8 ? "" : modelData.isSink ? String(nth + 1) : "!@#$%^&*(".charAt(nth)
                readonly property bool live: modelData === (modelData.isSink ? Audio.sink : Audio.source)
                readonly property bool focused: root.panel.chosen === chip
                readonly property int row: Math.floor(index / chips.most)
                readonly property int inRow: Math.min(chips.most, chips.nodes.length - row * chips.most)
                function activate() {
                    if (modelData.isSink)
                        Pipewire.preferredDefaultAudioSink = modelData;
                    else
                        Pipewire.preferredDefaultAudioSource = modelData;
                }
                width: (root.width - (inRow - 1) * root.gap) / inRow
                height: chips.tall
                x: index % chips.most * (width + root.gap)
                y: row * (height + root.gap)
                Piece {
                    anchors.fill: parent
                    readonly property color ground: chip.live ? Colors.glassChosen : root.panel.glass
                    color: point.containsMouse || chip.focused ? Colors.blend(ground, Colors.accent, 0.18) : ground
                }
                Icon {
                    id: kind
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !number.visible
                    name: !chip.modelData.isSink ? "mic" : /head|ear|bud|bluez/i.test(chip.modelData.name + chip.modelData.description) ? "headphones" : "speaker"
                    size: 18
                    color: Colors.glassBright
                }
                Label {
                    id: number
                    use: "key"
                    x: 18
                    height: parent.height
                    visible: ShellState.altHeld && chip.key !== ""
                    text: chip.key
                    font.pixelSize: root.panel.letters
                    color: Colors.glassBright
                }
                Label {
                    x: 44
                    width: parent.width - x - 12
                    height: parent.height
                    text: chip.modelData.description || chip.modelData.name
                    weight: chip.live ? Font.Bold : Font.Normal
                    font.pixelSize: root.panel.letters
                    color: Colors.glassInk
                }
                MouseArea {
                    id: point
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: chip.activate()
                }
            }
        }
    }
}
