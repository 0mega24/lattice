pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// Over Shale's own Overview (`shalec overview`): the app, the title and the workspace under each card, a mark on the chosen one, and the search
// text. Shale draws the cards and has the keys and the pointer; nothing here takes input. The windows exist only while
// it is open. They are above the cards by a rule of Shale, see the help of the setting.
Variants {
    id: root
    model: Config.overviewTitles && Shale.overview ? Quickshell.screens : []

    PanelWindow {
        id: win
        required property var modelData
        readonly property var screenBox: Shale.screenFor(modelData.name)?.box ?? null
        readonly property var area: Shale.areaOf(modelData)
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
            Item {
                id: card
                required property int modelData
                readonly property var box: Shale.cards[modelData]?.box ?? null
                readonly property var window: Shale.windows[modelData] ?? null
                readonly property var entry: DesktopEntries.heuristicLookup(window?.app_id ?? "")
                readonly property string app: entry?.name || (window?.app_id ?? "")
                readonly property string title: Shale.titleOf(window)
                readonly property bool chosen: Shale.overview?.selected === modelData
                readonly property bool roomy: width > 240
                x: (box?.x ?? 0) - (win.screenBox?.x ?? 0) - win.area.x
                y: (box?.y ?? 0) - (win.screenBox?.y ?? 0) - win.area.y
                width: box?.width ?? 0
                height: box?.height ?? 0
                Behavior on x {
                    Move {}
                }
                Behavior on y {
                    Move {}
                }
                Behavior on width {
                    Move {}
                }
                Behavior on height {
                    Move {}
                }
                // A new card comes from its window, so the title waits until it rests.
                opacity: 0
                SequentialAnimation on opacity {
                    PauseAnimation {
                        duration: Shale.overview?.move ?? 0
                    }
                    Anim {
                        to: 1
                        duration: Motion.moderate1
                    }
                }
                Rectangle {
                    visible: card.chosen
                    anchors.fill: parent
                    anchors.margins: -border.width
                    color: "transparent"
                    border.width: Theme.focusWidth
                    border.color: Colors.accent
                }
                Rectangle {
                    anchors.top: parent.bottom
                    anchors.topMargin: Theme.focusWidth
                    anchors.horizontalCenter: parent.horizontalCenter
                    // The gap of Shale between two cards is 20 by default.
                    width: Math.min(title.implicitWidth + 12, parent.width + 16)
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
                            // A small card has room for a word only.
                            visible: source !== "" && card.width > 120
                            size: Theme.textSmall
                            source: Quickshell.iconPath(card.entry?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                        }
                        Label {
                            visible: card.title === "" || card.roomy && card.title !== card.app
                            Layout.maximumWidth: card.width / 2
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
                            visible: card.width > 120
                            text: Shale.subspaces[card.window?.subspace]?.name ?? ""
                            textFormat: Text.PlainText
                            font.pixelSize: Theme.textSmall
                            color: card.chosen ? Colors.onAccent : Colors.dim
                        }
                    }
                }
            }
        }

        // In the gap that Shale leaves above the cards.
        Rectangle {
            visible: Shale.overview?.mode === "expose" && Shale.focusedScreen === win.modelData.name
            anchors.horizontalCenter: parent.horizontalCenter
            y: 2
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

    // As Shale moves its cards: in the time that it gives, with its curve 3t² - 2t³.
    component Move: NumberAnimation {
        duration: Shale.overview?.move ?? 0
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [1 / 3, 0, 2 / 3, 1, 1, 1]
    }
}
