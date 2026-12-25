pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components
import "../services/labels.js" as Labels
import "../services/messages.js" as Messages

// The words on Shale's tabs (windows that share a cell): the icon and the title of each. Shale draws the fields below, moves them
// and has the pointer; nothing here takes input. One window for each row, as large as the row.
Scope {
    id: root
    // The Overview has a card for each tab, and no row.
    readonly property var rows: Config.tabTitles && !Shale.overview ? Messages.tabRows(Shale.tabs, Shale.monitors) : ({})

    // What Shale has for each of these. An empty color of a tab is that of a border.
    readonly property var names: ["tabs.focused_color", "tabs.shown_color", "tabs.hidden_color", "tabs.urgent_color", "focused_border_color", "unfocused_border_color", "urgent_border_color"]
    property var given: ({})
    // shortcut: a color that config_for() sets for one workspace is not seen, ask for each subspace when somebody uses that.
    readonly property int loads: Shale.live ? Shale.session.config.loads : -1
    onLoadsChanged: {
        for (const name of loads < 0 ? [] : names)
            Shale.run(["config", name], answer => {
                if (answer.ok)
                    given = Object.assign({}, given, {
                        [name]: answer.output
                    });
            });
    }
    // The color of a field as it looks: `part` of it over what is behind. That is the wallpaper, which counts as dark in both modes, as it
    // does for all words on it.
    function field(tab, border, part) {
        const own = Messages.colorOf(given[tab]), c = own ?? Messages.colorOf(given[border]) ?? [0, 0, 0, 0];
        return Colors.mix(Colors.shade(Colors.glassSat, 0.16), Qt.rgba(c[0], c[1], c[2], 1), c[3] * (own ? 1 : part));
    }
    readonly property color focused: field("tabs.focused_color", "focused_border_color", 1)
    readonly property color shown: field("tabs.shown_color", "unfocused_border_color", 1)
    readonly property color hidden: field("tabs.hidden_color", "unfocused_border_color", 0.5)
    readonly property color urgent: field("tabs.urgent_color", "urgent_border_color", 1)

    Variants {
        model: Object.keys(root.rows)
        PanelWindow {
            id: win
            required property string modelData
            // Its last place while it goes.
            property var kept: null
            readonly property var row: root.rows[modelData] ?? kept
            onRowChanged: kept = row
            readonly property var area: Shale.screenFor(row.connector)?.area ?? null
            readonly property int letters: Math.round(Math.min(Theme.textBar, row.box.height * 0.7))
            screen: Quickshell.screens.find(s => s.name === row.connector) ?? null
            anchors {
                top: true
                left: true
            }
            margins {
                left: row.box.x - (area?.x ?? 0)
                top: row.box.y - (area?.y ?? 0)
            }
            implicitWidth: row.box.width
            implicitHeight: row.box.height
            color: "transparent"
            mask: Region {}
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "quickshell-tabs"

            Repeater {
                model: ScriptModel {
                    values: win.row.tabs
                }
                Item {
                    id: tab
                    required property int modelData
                    readonly property var place: Shale.tabs[modelData] ?? null
                    readonly property var window: Shale.windows[modelData] ?? null
                    readonly property bool shown: place?.shown ?? false
                    readonly property bool urgent: window?.flags.includes("urgent") ?? false
                    readonly property color ground: urgent ? root.urgent : !shown ? root.hidden : Shale.focus.window === modelData ? root.focused : root.shown
                    // Dark or white, whichever reads better.
                    readonly property color ink: Colors.luminance(ground) > 0.18 ? Colors.veil : Colors.wallInk
                    x: (place?.box.x ?? 0) - win.row.box.x
                    width: place?.box.width ?? 0
                    height: win.height
                    clip: true
                    // The field comes with its window, the words when it is there.
                    opacity: 0
                    Anim on opacity {
                        to: 1
                        duration: Motion.moderate2
                    }
                    AppIcon {
                        id: icon
                        visible: Config.tabIcons
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        size: win.letters + 1
                        opacity: words.opacity
                        line: tab.ink
                        source: Spaces.iconOf(tab.window?.app_id ?? "")
                    }
                    Label {
                        id: words
                        x: icon.visible ? icon.x + icon.width + 6 : 8
                        width: tab.width - x - 8
                        height: parent.height
                        readonly property string app: Spaces.nameOf(tab.window?.app_id ?? "")
                        // The icon says whose it is.
                        text: (Config.tabIcons ? Labels.bare(Shale.titleOf(tab.window), app) : Shale.titleOf(tab.window)) || app
                        textFormat: Text.PlainText
                        maximumLineCount: 1
                        font.pixelSize: win.letters
                        color: tab.ink
                        opacity: tab.shown || tab.urgent ? 1 : 0.75
                    }
                }
            }
        }
    }
}
