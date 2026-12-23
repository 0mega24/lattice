pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.components

// What hangs from a piece with a level: the level as a column below its icon. With choices the piece can grow wide: then the
// programs stand beside it, the columns share the whole width, and the devices are rows below them.
Item {
    id: root
    property var panel
    property real value
    property bool off: false
    property bool fixed: false
    property string figure
    property color tone: off ? Colors.glassFaint : Colors.glassBright
    property var devices: []
    property var device: null
    property var programs: []
    // Below the column: a short word, and an icon to press.
    property string note
    property string foot
    property bool footLive: false
    signal moved(real percent)
    signal picked(var device)
    signal footed

    readonly property real broad: panel.broad
    readonly property real fold: panel.fold
    // One column alone over the whole width is not that tall.
    readonly property real tall: Math.round(Config.controlsLevel * Config.textScale * (programs.length ? 1 : 1 - broad / 2))
    readonly property int columns: 1 + programs.length
    // As wide as the longest name and the columns need.
    readonly property real wish: Math.max(rows.wish + 14, columns * fold)
    // The columns fill the piece at each moment: the first has it alone at the start.
    readonly property real each: fold + (panel.width / columns - fold) * broad
    readonly property real small: (note ? panel.letters + 12 : 0) + (foot ? fold - 6 : 0)
    height: tall + small * (1 - broad) + rows.height * broad

    ControlLevel {
        id: main
        panel: root.panel
        x: root.panel.from(main)
        width: root.each
        height: root.tall
        value: root.value
        off: root.off
        fixed: root.fixed
        figure: root.figure
        tone: root.tone
        // The keys reach it as the piece itself.
        readonly property var activate: null
        onMoved: v => root.moved(v)
    }
    Column {
        id: under
        x: root.panel.from(under)
        y: root.tall
        width: root.fold
        opacity: 1 - 2 * root.broad
        visible: opacity > 0
        Label {
            visible: text !== ""
            width: parent.width
            height: root.panel.letters + 12
            horizontalAlignment: Text.AlignHCenter
            text: root.note
            font.pixelSize: root.panel.letters
            color: Colors.glassDim
        }
        Item {
            visible: root.foot !== ""
            width: parent.width
            height: root.fold - 6
            Icon {
                anchors.centerIn: parent
                name: root.foot
                size: 16
                color: root.footLive || below.containsMouse ? Colors.glassBright : Colors.glassDim
            }
            MouseArea {
                id: below
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.footed()
            }
        }
    }
    Row {
        id: others
        x: main.x + root.each
        height: root.tall
        visible: root.broad > 0
        opacity: root.broad
        Repeater {
            model: root.broad > 0 ? root.programs : []
            ControlLevel {
                required property var modelData
                readonly property string app: modelData.properties["application.name"] || modelData.description || modelData.name
                panel: root.panel
                width: root.each
                height: root.tall
                value: modelData.audio?.volume ?? 0
                off: modelData.audio?.muted ?? false
                figure: Math.round(100 * value)
                words: app
                source: Quickshell.iconPath(DesktopEntries.heuristicLookup(app)?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                onMoved: v => {
                    if (modelData.audio)
                        modelData.audio.volume = v / 100;
                }
                onUsed: if (modelData.audio)
                    modelData.audio.muted = !off
            }
        }
    }
    Column {
        id: rows
        y: root.tall
        readonly property real wish: Math.max(0, ...children.map(c => c.wish ?? 0))
        width: parent.width
        visible: root.broad > 0
        opacity: root.broad
        Repeater {
            model: root.devices
            ControlRow {
                required property var modelData
                required property int index
                panel: root.panel
                key: index < 9 ? String(index + 1) : ""
                icon: live ? "check" : ""
                live: modelData === root.device
                words: modelData.description || modelData.name
                onUsed: root.picked(modelData)
            }
        }
    }
}
