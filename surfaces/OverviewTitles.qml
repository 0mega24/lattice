pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// Over Shale's own Overview (`shalec overview`): the app and the title of each card, the names of the workspaces and
// the search text. Shale draws the cards and has the keys and the pointer; nothing here takes input. The windows exist
// only while it is open.
Variants {
    id: root
    model: Config.overviewTitles && Shale.overview ? Quickshell.screens : []

    PanelWindow {
        id: win
        required property var modelData
        readonly property var area: Shale.screenFor(modelData.name)?.area ?? null
        readonly property point origin: Qt.point(area?.x ?? 0, area?.y ?? 0)
        // Each workspace is a small copy of its monitor, with its name beside it.
        readonly property bool small: Object.keys(Shale.panels).length > 0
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
                readonly property var entry: DesktopEntries.heuristicLookup(window?.app_id ?? "")
                readonly property string app: entry?.name || (window?.app_id ?? "")
                readonly property string title: Shale.titleOf(window)
                readonly property bool chosen: Shale.overview?.selected === modelData
                readonly property bool roomy: seen.width > 240
                origin: win.origin
                box: Shale.cards[modelData]?.box ?? null
                Rectangle {
                    // Not on a card too small to read, nor on one that the search leaves dark.
                    visible: card.seen.width > 120 && card.seen.height > 4 * height && Shale.cards[card.modelData]?.found !== false
                    x: card.seen.x + (card.seen.width - width) / 2
                    // Under the card, in the gap of Shale. In a small workspace there is none, so on it.
                    y: win.small ? card.seen.y + card.seen.height - height - 6 : card.height + Theme.focusWidth
                    width: Math.min(title.implicitWidth + 12, card.seen.width + (win.small ? -12 : 16))
                    height: title.implicitHeight
                    radius: Theme.radiusChip
                    color: card.chosen ? Colors.accent : Colors.layer1
                    RowLayout {
                        id: title
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 6
                        AppIcon {
                            visible: source !== ""
                            size: Theme.textSmall
                            source: Quickshell.iconPath(card.entry?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                        }
                        Label {
                            visible: card.title === "" || card.roomy && card.title !== card.app
                            Layout.maximumWidth: card.seen.width / 2
                            text: card.app
                            textFormat: Text.PlainText
                            font.pixelSize: Theme.textSmall
                            weight: Font.DemiBold
                            color: card.chosen ? Colors.onAccent : Colors.ink
                        }
                        Label {
                            visible: card.title !== ""
                            Layout.fillWidth: true
                            text: card.title
                            textFormat: Text.PlainText
                            font.pixelSize: Theme.textSmall
                            color: card.chosen ? Colors.onAccent : Colors.ink
                        }
                        Label {
                            visible: !win.small
                            text: Shale.subspaces[card.window?.subspace]?.name ?? ""
                            textFormat: Text.PlainText
                            font.pixelSize: Theme.textSmall
                            color: card.chosen ? Colors.onAccent : Colors.dim
                        }
                    }
                }
            }
        }

        Repeater {
            model: ScriptModel {
                values: Shale.panelsOn(win.modelData.name)
            }
            OverviewPlace {
                id: room
                required property int modelData
                readonly property var panel: Shale.panels[modelData] ?? null
                // The workspaces go from top to bottom.
                readonly property bool beside: panel?.label.y === panel?.box.y
                origin: win.origin
                box: panel?.label ?? null
                Rectangle {
                    visible: width > 0
                    x: room.seen.x + (room.seen.width - width) / (room.beside ? 1 : 2)
                    y: room.seen.y + (room.seen.height - height) / 2
                    width: Math.min(name.implicitWidth + 16, room.seen.width)
                    height: name.implicitHeight + 6
                    radius: Theme.radiusChip
                    color: Colors.layer1
                    Label {
                        id: name
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 16)
                        text: Shale.subspaces[room.modelData]?.name ?? ""
                        textFormat: Text.PlainText
                        weight: Font.DemiBold
                    }
                }
            }
        }

        // In the gap that Shale leaves between the bar and the cards.
        Rectangle {
            visible: Shale.overview?.mode !== "switch" && Shale.focusedScreen === win.modelData.name
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.barHeight + 2
            width: Math.min(440, parent.width - 64)
            height: 28
            radius: Theme.radiusRow
            color: Colors.layer1
            border.width: Theme.focusWidth
            border.color: Colors.accent
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10
                Label {
                    text: "›"
                    weight: Font.DemiBold
                    color: Colors.accent
                }
                Label {
                    Layout.fillWidth: true
                    text: Shale.overview?.search || "type to search windows"
                    textFormat: Text.PlainText
                    use: "typed"
                    elide: Shale.overview?.search ? Text.ElideLeft : Text.ElideRight
                    color: Shale.overview?.search ? Colors.ink : Colors.faint
                }
            }
        }
    }
}
