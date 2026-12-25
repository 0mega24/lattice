pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components
import "../services/labels.js" as Labels

// Over Shale's own Overview (`shalec overview`): the app and the title of each card, the names of the workspaces and what is typed.
// Shale draws the cards and has the keys and the pointer; nothing here takes input. The windows exist only while it is open.
Variants {
    model: Config.overviewTitles && Shale.overview ? Quickshell.screens : []

    PanelWindow {
        id: win
        required property var modelData
        readonly property var area: Shale.screenFor(modelData.name)?.area ?? null
        readonly property point origin: Qt.point(area?.x ?? 0, area?.y ?? 0)
        // Each workspace is a small copy of its monitor, with its name beside it.
        readonly property bool small: Object.keys(Shale.thumbnails).length > 0
        readonly property int letters: Math.round(Config.controlsText * Config.textScale)
        screen: modelData
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        mask: Region {}
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-overview-titles"

        Repeater {
            model: ScriptModel {
                values: Shale.cardsOn(win.modelData.name)
            }
            OverviewPlace {
                id: card
                required property int modelData
                readonly property var window: Shale.windows[modelData] ?? null
                readonly property string app: Spaces.nameOf(window?.app_id ?? "")
                readonly property string title: Labels.bare(Shale.titleOf(window), app)
                readonly property bool chosen: Shale.overview?.selected === modelData
                // Shale darkens the wallpaper, so words without glass are light in both modes.
                readonly property bool bare: !chosen && !win.small
                origin: win.origin
                box: Shale.cards[modelData]?.box ?? null
                // Glass where it lies on the picture; below a card the screen has stepped back.
                Piece {
                    id: ground
                    // Not on a card too small to read, nor on one that the search leaves dark.
                    visible: card.seen.width > 120 && card.seen.height > 4 * height && Shale.cards[card.modelData]?.found !== false
                    x: card.seen.x + (card.seen.width - width) / 2
                    // Under the card, in the gap of Shale. In a small workspace there is none, so on it.
                    y: win.small ? card.seen.y + card.seen.height - height - 6 : card.height + Theme.mini
                    width: Math.min(words.wanted + 16, card.seen.width + (win.small ? -12 : 16))
                    height: win.letters + 10
                    radius: Theme.radiusBar
                    color: card.chosen ? Colors.glassChosen : card.bare ? "transparent" : Colors.glassBand
                    Item {
                        id: words
                        readonly property real wanted: icon.width + 8 + (who.visible ? who.implicitWidth + 8 : 0) + (what.visible ? what.implicitWidth : 0) + (home.visible ? home.implicitWidth + 12 : 0)
                        x: 8
                        width: parent.width - 16
                        height: parent.height
                        AppIcon {
                            id: icon
                            anchors.verticalCenter: parent.verticalCenter
                            size: win.letters + 2
                            line: card.bare ? Colors.wallBright : Colors.glassBright
                            source: Spaces.iconOf(card.window?.app_id ?? "") || Quickshell.iconPath("application-x-executable", true)
                        }
                        Label {
                            id: who
                            visible: card.title === "" || card.seen.width > 240 && card.title !== card.app
                            x: icon.width + 8
                            height: parent.height
                            width: Math.min(implicitWidth, card.title === "" ? parent.width - x : card.seen.width / 2)
                            text: card.app
                            textFormat: Text.PlainText
                            maximumLineCount: 1
                            font.pixelSize: win.letters
                            weight: Font.Bold
                            color: card.bare ? Colors.wallInk : Colors.glassInk
                        }
                        Label {
                            id: what
                            visible: card.title !== ""
                            x: who.visible ? who.x + who.width + 8 : who.x
                            height: parent.height
                            width: Math.max(0, parent.width - x - (home.visible ? home.width + 12 : 0))
                            text: card.title
                            textFormat: Text.PlainText
                            maximumLineCount: 1
                            font.pixelSize: win.letters
                            color: card.bare ? (who.visible ? Colors.wallDim : Colors.wallInk) : who.visible ? Colors.glassDim : Colors.glassInk
                        }
                        // In the rows and the switch row nothing else says where the window is.
                        Label {
                            id: home
                            visible: !win.small
                            anchors.right: parent.right
                            height: parent.height
                            text: Shale.subspaces[card.window?.subspace]?.name ?? ""
                            textFormat: Text.PlainText
                            font.pixelSize: win.letters
                            color: card.bare ? Colors.wallBright : Colors.glassBright
                        }
                    }
                }
            }
        }

        Repeater {
            model: ScriptModel {
                values: Shale.thumbnailsOn(win.modelData.name)
            }
            OverviewPlace {
                id: room
                required property int modelData
                readonly property var panel: Shale.thumbnails[modelData] ?? null
                // The workspaces go from top to bottom.
                readonly property bool beside: panel?.label.y === panel?.box.y
                origin: win.origin
                box: panel?.label ?? null
                Label {
                    x: room.seen.x + (room.seen.width - width) / (room.beside ? 1 : 2)
                    y: room.seen.y + (room.seen.height - height) / 2
                    width: Math.min(implicitWidth, room.seen.width)
                    text: Shale.subspaces[room.modelData]?.name ?? ""
                    textFormat: Text.PlainText
                    weight: Font.Bold
                    font.pixelSize: win.letters
                    color: Shale.subspaces[room.modelData]?.shown ? Colors.wallBright : Colors.wallInk
                }
            }
        }

        // What is typed, from edge to edge in the gap that Shale leaves between the bar and the cards.
        Piece {
            visible: search.text !== "" && Shale.focusedScreen === win.modelData.name
            x: -radius
            y: Theme.barHeight + 2
            width: parent.width + 2 * radius
            height: 28
            color: Colors.glassBand
            Label {
                id: sign
                x: Theme.radiusPiece + 16
                height: parent.height
                text: "›"
                weight: Font.Bold
                font.pixelSize: win.letters
                color: Colors.glassBright
            }
            Label {
                id: search
                x: sign.x + sign.width + 12
                height: parent.height
                width: Math.min(implicitWidth, parent.width - x - 32)
                text: Shale.overview?.search ?? ""
                textFormat: Text.PlainText
                use: "typed"
                elide: Text.ElideLeft
                font.pixelSize: win.letters
                color: Colors.glassInk
            }
        }
    }
}
