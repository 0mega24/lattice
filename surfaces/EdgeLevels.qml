import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// Upright levels that come in from the right edge: the columns of the ribbon. They stay while the pointer is over
// them and leave a moment after it goes.
Item {
    id: root
    property bool open: false
    readonly property bool shown: open || hover.hovered
    // What the columns ask of the part they stand in.
    readonly property real gap: Config.pieceGap
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property color glass: Colors.glass
    property var chosen: null
    function choose(level) {
        chosen = level;
    }
    // As far as the edge, where the pointer that called them rests.
    implicitWidth: row.implicitWidth + 2 * root.gap
    implicitHeight: Math.min(Math.round(0.8 * Config.controlsLevel * Config.textScale), (parent?.height ?? 900) * 0.6)
    visible: x < parent.width
    anchors.rightMargin: shown ? 0 : -width - 2
    Behavior on anchors.rightMargin {
        NumberAnimation {
            duration: root.shown ? Motion.slow1 : Motion.moderate2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.shown ? Motion.enter : Motion.exit
        }
    }
    HoverHandler {
        id: hover
        onHoveredChanged: if (!hovered)
            leave.restart()
    }
    Timer {
        id: leave
        interval: Config.hideDelay * 1000
        onTriggered: ShellState.edgeOpen = false
    }
    onOpenChanged: if (open)
        leave.restart()

    Lean {
        rise: Theme.tanChosen
        width: row.width
        height: parent.height
        Row {
            id: row
            readonly property real wide: Math.round(Math.max(44, Config.controlsColumn) * Config.textScale)
            height: parent.height
            spacing: root.gap
            RibbonLevel {
                panel: root
                main: true
                width: row.wide
                height: row.height
                icon: off ? "volume-x" : "volume"
                value: Audio.volume / 100
                off: Audio.muted
                onMoved: v => Audio.setVolume(v)
                onUsed: Audio.toggleMute()
            }
            RibbonLevel {
                panel: root
                visible: Brightness.available
                width: row.wide
                height: row.height
                icon: "sun"
                value: Brightness.percent / 100
                onMoved: v => Brightness.setPercent(v)
            }
            RibbonLevel {
                panel: root
                width: row.wide
                height: row.height
                icon: off ? "mic-off" : "mic"
                value: Audio.micVolume / 100
                off: Audio.micMuted
                onMoved: v => Audio.setMicVolume(v)
                onUsed: Audio.toggleMic()
            }
        }
    }
}
