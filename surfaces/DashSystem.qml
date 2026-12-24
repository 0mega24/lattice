pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The machine: what works and how full its memory is, the processes, and the graphics cards with the compositor that draws on them. As
// many of these pages stand beside each other as there is room for; the rest is a press away.
Item {
    id: root
    property string page: "load"
    readonly property real k: Config.textScale
    readonly property real warmest: Math.max(0, ...SystemStats.loads.map(l => l.temp))
    // Only what the open piece shows is read.
    property string wants: ""
    property string asked: ""
    onWantsChanged: {
        // Another piece may ask for its own by now.
        if (wants || SystemStats.detail === asked)
            SystemStats.detail = wants;
        asked = wants;
    }
    Component.onDestruction: wants = ""

    readonly property Component folded: DashFold {
        id: fold
        name: Tr.t("dash.processor")
        large: Math.round(SystemStats.cpu) + " %"
        readonly property var cards: SystemStats.top(SystemStats.loads.slice(1), 2, l => SystemStats.mean(l.key))
        Item {
            width: parent.width
            height: Math.round((fold.cards.length > 1 ? 68 : 98) * root.k)
            Sparkline {
                y: 6
                width: parent.width
                height: parent.height - 24 * root.k
                color: Colors.glassBright
                even: true
                capacity: SystemStats.points
                values: SystemStats.history.cpu ?? []
                interval: 0
            }
        }
        Repeater {
            // By number: the readings are a new list each time, the rows stay.
            model: 1 + fold.cards.length
            Column {
                id: line
                required property int index
                readonly property var card: fold.cards[index - 1] ?? null
                width: fold.width
                bottomPadding: Math.round(13 * root.k)
                DashPair {
                    height: Math.round(26 * root.k)
                    name: line.index === 0 ? Tr.t("dash.memory") : fold.cards.length > 1 ? line.card?.name ?? "" : Tr.t("dash.graphics")
                    value: line.index === 0 ? Math.round(100 * SystemStats.memPercent) : line.card?.asleep ? Tr.t("state.asleep") : Math.round(line.card?.load ?? 0)
                }
                DashBar {
                    value: line.index === 0 ? SystemStats.memPercent : (line.card?.load ?? 0) / 100
                }
            }
        }
        DashPair {
            visible: root.warmest > 0
            name: Tr.t("dash.heat")
            value: Math.round(root.warmest) + "°"
            tone: SystemStats.heatTone(root.warmest, Colors.glassInk)
        }
        DashPair {
            name: Tr.t("dash.up")
            value: SystemStats.formatUptime().replace(/ \d+m$/, "")
        }
    }

    readonly property Component opened: Item {
        id: sheet
        readonly property real between: 44 * root.k
        readonly property var pages: [["o", "load"], ["p", "processes"], ["g", "graphics"]]
        readonly property int fit: Math.max(1, Math.min(3, Math.floor((width + between) / (520 * root.k + between))))
        readonly property int at: Math.max(0, pages.findIndex(p => p[1] === root.page))
        readonly property int from: Math.min(at, pages.length - fit)
        function shows(i) {
            return i >= from && i < from + fit;
        }
        readonly property string wants: [sheet.shows(1) ? "procs" : "", sheet.shows(2) ? "clients shale" : ""].filter(w => w).join(" ")
        onWantsChanged: root.wants = wants
        Component.onCompleted: root.wants = wants
        Component.onDestruction: root.wants = ""
        function handleKey(event) {
            const key = event.key, one = pages.find(p => p[0] === event.text.toLowerCase());
            const down = key === Qt.Key_Down || key === Qt.Key_J, up = key === Qt.Key_Up || key === Qt.Key_K;
            if (one)
                root.page = one[1];
            else if (event.text === "s" && shows(1))
                processes.byMem = !processes.byMem;
            else if (down || up) {
                // Past the end of what scrolls to the next page.
                const d = down ? 1 : -1, moved = [load, processes, graphics].filter((p, i) => shows(i) && p.step(d));
                if (moved.length === 0)
                    root.page = pages[Math.max(0, Math.min(pages.length - 1, at + d))][1];
            } else
                return false;
            return true;
        }
        DashHead {
            id: head
            name: Tr.t("dash.System")
            pages: sheet.fit < 3 ? sheet.pages : []
            page: root.page
            onChosen: name => root.page = name
            about: Tr.t("dash.upFor", {
                time: SystemStats.formatUptime().replace(sheet.width < 600 * root.k ? / \d+m$/ : "", "")
            })
        }
        readonly property real column: (width - (fit - 1) * between) / fit
        readonly property real below: head.height + 8 * root.k
        DashLoads {
            id: load
            x: 0
            y: sheet.below
            width: sheet.column
            height: sheet.height - y
            visible: sheet.shows(0)
        }
        DashProcesses {
            id: processes
            x: (1 - sheet.from) * (sheet.column + sheet.between)
            y: sheet.below
            width: sheet.column
            height: sheet.height - y
            visible: sheet.shows(1)
        }
        DashGraphics {
            id: graphics
            x: (2 - sheet.from) * (sheet.column + sheet.between)
            y: sheet.below
            width: sheet.column
            height: sheet.height - y
            visible: sheet.shows(2)
        }
    }
}
