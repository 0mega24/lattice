import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// Vertical meters that slide in from the right edge. They stay while the
// pointer is over them and leave a moment after it goes.
Rectangle {
    id: root
    property bool open: false
    readonly property bool shown: open || hover.hovered
    implicitWidth: row.implicitWidth + 2 * Theme.pad
    implicitHeight: row.implicitHeight + 2 * Theme.pad
    radius: Theme.radiusPanel
    color: Colors.panel
    border.width: 1
    border.color: Colors.rule
    visible: x < parent.width
    anchors.rightMargin: shown ? 8 : -width - 2
    Behavior on anchors.rightMargin {
        NumberAnimation {
            duration: root.shown ? Motion.moderate2 : Motion.fast2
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
        interval: 600
        onTriggered: ShellState.edgeOpen = false
    }
    onOpenChanged: if (open)
        leave.restart()

    component Level: ColumnLayout {
        id: level
        required property string icon
        required property string name
        required property real value
        property bool muted: false
        property color tint: Colors.accent
        signal moved(real v)
        signal toggled
        spacing: 8
        Meter {
            Layout.alignment: Qt.AlignHCenter
            vertical: true
            value: level.value
            fill: level.muted ? Colors.faint : level.tint
            onMoved: v => level.moved(v)
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            text: level.muted ? "off" : Math.round(level.value * 100)
            mono: true
            font.weight: Font.DemiBold
            font.pixelSize: Theme.textSmall
        }
        Icon {
            Layout.alignment: Qt.AlignHCenter
            name: level.icon
            color: level.muted ? Colors.red : Colors.dim
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: level.toggled()
            }
        }
    }
    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 14
        Level {
            icon: Audio.muted ? "volume-x" : "volume"
            name: "vol"
            value: Audio.volume / 100
            muted: Audio.muted
            onMoved: v => Audio.setVolume(v * 100)
            onToggled: Audio.toggleMute()
        }
        Level {
            visible: Brightness.available
            icon: "sun"
            name: "sun"
            value: Brightness.percent / 100
            tint: Brightness.percent < 30 ? Colors.yellow : Colors.accent
            onMoved: v => Brightness.setPercent(v * 100)
        }
        Level {
            icon: Audio.micMuted ? "mic-off" : "mic"
            name: "mic"
            value: Audio.micVolume / 100
            muted: Audio.micMuted
            onMoved: v => Audio.setMicVolume(v * 100)
            onToggled: Audio.toggleMic()
        }
    }
}
