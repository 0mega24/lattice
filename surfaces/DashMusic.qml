pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// The song beside its cover: how far it is, the controls, the lyrics when there are any, and the players there are. Folded there is
// only the cover, which the piece draws.
Item {
    id: root
    property var panel
    readonly property real k: Config.textScale
    readonly property var player: Media.active
    readonly property bool timed: (player?.lengthSupported ?? false) && (player?.positionSupported ?? false) && player.length > 0
    readonly property Component folded: null

    readonly property Component opened: Item {
        id: sheet
        Uses {
            on: true
            count: by => Media.positionUsers += by
        }
        function other(d) {
            const all = Media.players;
            Media.manual = all[(all.indexOf(Media.active) + d + all.length) % all.length];
        }
        function seek(to) {
            if (root.timed && root.player.canSeek)
                root.player.position = Math.max(0, Math.min(root.player.length, to));
        }
        function handleKey(event) {
            const key = event.key;
            if (key === Qt.Key_Comma || key === Qt.Key_Period)
                seek(root.player.position + (key === Qt.Key_Comma ? -5 : 5));
            else if (key === Qt.Key_Down || key === Qt.Key_J || key === Qt.Key_P)
                other(1);
            else if (key === Qt.Key_Up || key === Qt.Key_K)
                other(-1);
            else
                return false;
            return true;
        }
        Column {
            id: names
            width: parent.width
            Upright {
                height: Math.round(40 * root.k)
                DashText {
                    width: parent.width
                    height: parent.height
                    text: Media.title || Tr.t("music.untitled")
                    weight: Font.Bold
                    font.pixelSize: Math.round(28 * root.k)
                }
            }
            Upright {
                height: Math.round(26 * root.k)
                DashText {
                    width: parent.width
                    height: parent.height
                    text: [Media.artist || root.player?.identity || "", root.player?.trackAlbum ?? ""].filter(w => w).join(", ")
                    color: Colors.glassDim
                }
            }
        }
        // On the ground of the piece: how far the song is, and what it can do.
        Column {
            id: controls
            y: parent.height - height
            width: parent.width
            // The line of the song from edge to edge, its times below the two ends.
            Upright {
                visible: root.timed
                height: Math.round(4 * root.k)
                Rectangle {
                    id: line
                    width: parent.width
                    height: parent.height
                    radius: 2
                    color: Colors.alpha(Colors.glassInk, 0.22)
                    Rectangle {
                        width: root.timed ? parent.width * Math.min(1, root.player.position / root.player.length) : 0
                        height: parent.height
                        radius: 2
                        color: Colors.glassBright
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -12
                        enabled: root.timed && root.player.canSeek
                        cursorShape: Qt.PointingHandCursor
                        onPressed: m => sheet.seek(root.player.length * (m.x - 12) / line.width)
                        onPositionChanged: m => sheet.seek(root.player.length * (m.x - 12) / line.width)
                    }
                }
            }
            Upright {
                visible: root.timed
                height: Math.round(28 * root.k)
                DashText {
                    height: parent.height
                    text: Media.format(root.player?.position ?? 0)
                    color: Colors.glassDim
                }
                DashText {
                    x: parent.width - width
                    height: parent.height
                    text: Media.format(root.player?.length ?? 0)
                    color: Colors.glassDim
                }
            }
            Item {
                width: 1
                height: Math.round(8 * root.k)
            }
            Upright {
                height: Math.round(46 * root.k)
                // The sign of the first button stands below the words, not its edge.
                Row {
                    x: -Math.round(12 * root.k)
                    height: parent.height
                    spacing: 10
                    Repeater {
                        model: [["skip-back", "previous", "canGoPrevious", "["], ["play", "play-pause", "canTogglePlaying", "space"], ["skip-forward", "next", "canGoNext", "]"]]
                        Rectangle {
                            id: act
                            required property var modelData
                            required property int index
                            readonly property bool main: index === 1
                            anchors.verticalCenter: parent?.verticalCenter
                            width: Math.round(46 * root.k)
                            height: width
                            radius: Theme.radiusBar
                            enabled: root.player?.[modelData[2]] ?? false
                            opacity: enabled ? 1 : 0.4
                            color: main ? Colors.blend(Colors.accent, Colors.glassInk, touch.containsMouse ? 0.14 : 0) : Colors.alpha(Colors.accent, touch.containsMouse ? 0.18 : 0)
                            Icon {
                                anchors.centerIn: parent
                                visible: !ShellState.altHeld
                                name: act.main && Media.playing ? "pause" : act.modelData[0]
                                size: 22
                                color: act.main ? Colors.onAccent : Colors.glassBright
                            }
                            DashText {
                                anchors.centerIn: parent
                                visible: ShellState.altHeld
                                use: "key"
                                text: act.modelData[3]
                                font.pixelSize: Math.round((act.main ? 12 : 15) * root.k)
                                color: act.main ? Colors.onAccent : Colors.glassBright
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
                }
            }
        }
        // Nothing else to say: the music itself.
        Upright {
            y: rest.y
            height: rest.height
            visible: rest.contentHeight === 0 && height > 20
            MusicBars {
                anchors.bottom: parent.bottom
                height: Math.min(parent.height, 84 * root.k)
                live: parent.visible
                // No more than about 60: wide ones on a wide screen.
                thick: Math.max(Math.round(5 * root.k), Math.round(parent.width / 110))
                spacing: Math.round(4 * root.k)
                count: Math.floor((parent.width + spacing) / (thick + spacing))
                color: Colors.alpha(Colors.glassBright, 0.55)
            }
        }
        DashScroll {
            id: rest
            y: names.height + 14 * root.k
            width: parent.width
            height: controls.y - y - 14 * root.k
            // The line that is sung, the one before it and those that come.
            readonly property int sung: Lyrics.lines.filter(l => l.t <= (root.player?.position ?? 0)).length - 1
            readonly property int most: Media.players.length > 1 ? 4 : 6
            Repeater {
                model: Lyrics.lines.length > 0 ? rest.most : 0
                Upright {
                    id: verse
                    required property int index
                    readonly property int at: Math.max(0, rest.sung - 1) + index
                    height: Math.round(28 * root.k)
                    DashText {
                        width: parent.width
                        height: parent.height
                        text: Lyrics.lines[verse.at]?.text ?? ""
                        weight: verse.at === rest.sung ? Font.Bold : Font.Normal
                        color: verse.at === rest.sung ? Colors.glassInk : Colors.glassFaint
                    }
                }
            }
            Upright {
                visible: Media.players.length > 1
                height: Math.round(32 * root.k)
                DashText {
                    height: parent.height
                    text: Tr.t("music.players")
                    color: Colors.glassFaint
                }
            }
            Repeater {
                model: Media.players.length > 1 ? Media.players : []
                Upright {
                    id: one
                    required property var modelData
                    height: root.panel.rowTall
                    RibbonRow {
                        x: -14
                        width: parent.width + 14
                        panel: root.panel
                        live: Media.active === one.modelData
                        picture: Quickshell.iconPath(one.modelData.desktopEntry || one.modelData.identity.toLowerCase(), true)
                        icon: "music"
                        words: one.modelData.identity
                        about: one.modelData === Media.active ? one.modelData.isPlaying ? Tr.t("music.playing") : Tr.t("music.paused") : one.modelData.trackTitle
                        onUsed: Media.manual = one.modelData
                    }
                }
            }
        }
    }
}
