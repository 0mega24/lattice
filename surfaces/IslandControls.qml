import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// What is below the words of the open song: how far it is, and a row of pieces with the controls. Its left side goes on
// with the cut between the cover and the words.
Item {
    id: root
    property int letters
    readonly property var player: Media.active
    readonly property bool timed: (player?.lengthSupported ?? false) && (player?.positionSupported ?? false) && player.length > 0
    readonly property bool more: Media.players.length > 1
    readonly property alias hovered: over.hovered
    readonly property real gap: Config.pieceGap
    readonly property real button: buttons.height * 1.25
    // The player tells its place only while it shows.
    readonly property bool counts: opacity > 0
    onCountsChanged: Media.positionUsers += counts ? 1 : -1
    Component.onDestruction: if (counts)
        Media.positionUsers--
    visible: counts
    HoverHandler {
        id: over
    }
    Rectangle {
        id: line
        y: root.gap
        // The cut is a little further right up here.
        x: Theme.tanChosen * root.height / 2
        width: parent.width - x
        height: 3
        color: Colors.alpha(Colors.glassInk, 0.35)
        Rectangle {
            width: root.timed ? parent.width * Math.min(1, root.player.position / root.player.length) : 0
            height: parent.height
            color: Colors.glassBright
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -root.gap
            anchors.topMargin: -14
            enabled: root.timed && root.player.canSeek
            cursorShape: Qt.PointingHandCursor
            function seek(x) {
                root.player.position = root.player.length * Math.max(0, Math.min(1, (x - root.gap) / line.width));
            }
            onPressed: m => seek(m.x)
            onPositionChanged: m => seek(m.x)
        }
    }
    Item {
        id: buttons
        y: 2 * root.gap + 3
        width: parent.width
        height: parent.height - y
        Repeater {
            model: [["skip-back", "previous", "canGoPrevious"], ["play", "play-pause", "canTogglePlaying"], ["skip-forward", "next", "canGoNext"]]
            Item {
                id: act
                required property var modelData
                required property int index
                x: index * (root.button + root.gap)
                width: root.button
                height: parent.height
                enabled: root.player?.[modelData[2]] ?? false
                Piece {
                    anchors.fill: parent
                    before: Theme.tanChosen
                    color: act.index === 1 ? Colors.glassChosen : touch.containsMouse ? Colors.blend(Colors.glass, Colors.accent, 0.14) : Colors.glass
                }
                Icon {
                    anchors.centerIn: parent
                    name: act.index === 1 && Media.playing ? "pause" : act.modelData[0]
                    size: 20
                    opacity: act.enabled ? 1 : 0.4
                    color: act.index === 1 ? Colors.glassInk : Colors.glassBright
                }
                MouseArea {
                    id: touch
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Media.command(act.modelData[1])
                }
            }
        }
        // The time; with more than one player the name of this one, and a click goes to the next.
        Item {
            x: 3 * (root.button + root.gap)
            width: parent.width - x
            height: parent.height
            Piece {
                anchors.fill: parent
                before: Theme.tanChosen
                after: 0
                color: Colors.glass
            }
            Label {
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width - 20)
                text: root.more ? root.player?.identity ?? "" : root.timed ? Media.format(root.player.position) + " / " + Media.format(root.player.length) : Media.playing ? Tr.t("music.playing") : Tr.t("music.paused")
                font.pixelSize: root.letters
                color: Colors.glassDim
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.more
                cursorShape: Qt.PointingHandCursor
                onClicked: Media.manual = Media.players[(Media.players.indexOf(root.player) + 1) % Media.players.length]
            }
        }
    }
}
