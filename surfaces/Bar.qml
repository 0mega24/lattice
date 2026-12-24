pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import qs.config
import qs.theme
import qs.services
import qs.components

// Each module is a slice of glass (BarPiece), in one line with the island in the
// centre. In band mode (Config.barStyle) the slices lose their fill and one
// full-width bar carries them, so a gapless monocle window meets the bar edge to edge. Config.bar lists the modules; Config.barOpacity
// sets the fill.
Item {
    id: root
    required property var screen
    required property Item island
    required property bool band
    implicitHeight: Theme.barHeight
    // Same in both styles, so switching between monocle and tiled moves nothing.
    readonly property real groupY: Theme.barInset

    // Opens the piece of the ribbon that a slice is.
    function openPiece(name, item) {
        ShellState.section = name;
        if (!(ShellState.panel === "controls" && ShellState.sameScreen(ShellState.screen, root.screen)))
            openFrom("controls", item);
    }
    // Opens a panel growing out of `item`.
    function openFrom(name, item) {
        const p = item.mapToItem(null, 0, 0);
        ShellState.open(name, root.screen, Qt.rect(p.x, p.y, item.width, item.height));
    }

    // Only Shale's primary has the full bar; the others show the workspaces, centred.
    readonly property bool primary: Shale.isPrimary(screen.name)
    // Where the right groups begin: the island ends before it.
    readonly property alias rightStart: right.x

    // Each display has its own modules: the primary Config.bar, the others Config.barScreens by the name of the output, or what is for all of them.
    readonly property var set: primary ? Config.bar : Config.barScreens[screen.name] ?? Config.barScreens.side ?? {}

    // How far the ribbon is out of the bar (Ribbon.qml): its pieces stand for these slices then.
    property real out: 0
    property Item statusItem: null
    // The modules that are a piece of the ribbon, from the left, and where each stands.
    readonly property var pieceNames: {
        const found = [];
        for (const m of set.right ?? [])
            m === "status" ? found.push(...(statusItem?.names ?? [])) : found.push(m);
        return found;
    }
    function placeOf(name) {
        const own = statusItem?.places[name];
        if (own)
            return {
                x: right.x + statusItem.parent.x + own.x,
                w: own.w
            };
        const at = (set.right ?? []).indexOf(name), item = at < 0 ? null : rightOnes.itemAt(at);
        return item?.visible ? {
            x: right.x + item.x,
            w: item.width
        } : undefined;
    }

    // Where the slice of a workspace stands: the overview grows out of it (SpaceBand.qml), and it is not here while that is out.
    property Item spacesItem: null
    property bool opened: false
    function spaceAt(name) {
        const own = spacesItem?.places[name];
        return own ? {
            x: spacesItem.mapToItem(root, own.x, 0).x,
            w: own.w
        } : undefined;
    }

    // Only for the unused workspacesC below.
    readonly property bool markJoins: {
        const l = set.left ?? [];
        const i = l.indexOf("mark");
        return i >= 0 && l[i + 1] === "workspaces";
    }
    readonly property var modules: ({
            mark: markC,
            workspaces: spacesC,
            window: titleC,
            clock: clockC,
            recording: recordingC,
            tray: trayC,
            status: statusC,
            stats: statsC,
            privacy: privacyC,
            weather: weatherC,
            authix: authixC,
            notifications: notificationsC,
            power: powerC
        })

    // Whether no slice that shows is before (-1) or after (1) this one of the group.
    function last(group, index, step) {
        for (let i = index + step; i >= 0 && i < group.count; i += step)
            if (group.itemAt(i)?.visible)
                return false;
        return true;
    }
    // What is left up to the island for one module of the left side. The title gives way to all the others.
    function roomFor(name) {
        let others = 0;
        for (let i = 0; i < leftOnes.count && leftOnes.made >= 0; i++) {
            const one = leftOnes.itemAt(i);
            if (one && one.modelData !== name && one.modelData !== "window" && one.visible)
                others += one.width + Theme.barInset;
        }
        // The two sides never touch the middle.
        return centreGap.x - 2 * Theme.barInset - 28 - others;
    }
    RowLayout {
        anchors.left: parent.left
        anchors.leftMargin: Theme.barInset
        anchors.top: parent.top
        anchors.topMargin: root.groupY
        anchors.right: centreGap.left
        spacing: Theme.barInset
        Repeater {
            id: leftOnes
            // itemAt tells nobody when a slice is made: this does.
            property int made: 0
            onItemAdded: made++
            model: root.set.left ?? []
            Loader {
                id: slot
                required property string modelData
                required property int index
                Binding {
                    target: slot.item
                    property: "atLeft"
                    value: root.last(leftOnes, slot.index, -1)
                    when: slot.item?.atLeft !== undefined
                }
                Binding {
                    target: slot.item
                    property: "closes"
                    value: root.last(leftOnes, slot.index, 1)
                    when: slot.item?.closes !== undefined
                }
                sourceComponent: root.modules[modelData] ?? null
                // "plugin:<name>" loads plugins/<name>/Bar.qml (see plugins/README.md).
                source: modelData.startsWith("plugin:") ? Qt.resolvedUrl("../plugins/" + modelData.slice(7) + "/Bar.qml") : ""
                // A hidden module must not leave a gap in the row.
                visible: item?.shown ?? item?.visible ?? false
                Layout.maximumWidth: modelData === "window" ? root.width * Config.barTitle : -1
            }
        }
        Item {
            Layout.fillWidth: true
        }
    }
    // Keeps the left group clear of the island: a title gets shorter while the island is wide.
    Item {
        id: centreGap
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(root.island.restWidth, 2 * root.island.reachLeft) + 2 * Theme.barInset + (root.islandAt > 0 && middle.width > 0 ? 2 * (middle.width + Theme.barInset) : 0)
        height: parent.height
    }
    RowLayout {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: Theme.barInset
        anchors.top: parent.top
        anchors.topMargin: root.groupY
        spacing: Theme.barInset
        Repeater {
            id: rightOnes
            model: root.set.right ?? []
            Loader {
                id: slot
                required property string modelData
                required property int index
                Binding {
                    target: slot.item
                    property: "opens"
                    value: root.last(rightOnes, slot.index, -1)
                    when: slot.item?.opens !== undefined
                }
                Binding {
                    target: slot.item
                    property: "atRight"
                    value: root.last(rightOnes, slot.index, 1)
                    when: slot.item?.atRight !== undefined
                }
                sourceComponent: root.modules[modelData] ?? null
                // "plugin:<name>" loads plugins/<name>/Bar.qml (see plugins/README.md).
                source: modelData.startsWith("plugin:") ? Qt.resolvedUrl("../plugins/" + modelData.slice(7) + "/Bar.qml") : ""
                // A hidden module must not leave a gap in the row.
                // The pieces of the ribbon stand where these were; the rest makes room.
                opacity: root.pieceNames.includes(modelData) || modelData === "status" ? (root.out > 0 ? 0 : 1) : Math.max(0, 1 - 3 * root.out)
                enabled: root.out === 0
                visible: item?.shown ?? item?.visible ?? false
            }
        }
    }

    // In the middle. Where the island is, what comes before it in the list stands to its left and the rest to its right, and they move
    // with it.
    readonly property var centre: set.center ?? []
    readonly property int islandAt: centre.indexOf("island")
    BarMiddle {
        id: middle
        bar: root
        names: root.islandAt < 0 ? root.centre : root.centre.slice(0, root.islandAt)
        x: root.islandAt < 0 ? (root.width - width) / 2 : root.width / 2 - root.island.reachLeft - Theme.barInset - width
    }
    BarMiddle {
        id: beyond
        bar: root
        names: root.islandAt < 0 ? [] : root.centre.slice(root.islandAt + 1)
        x: root.width / 2 + root.island.reachLeft + Theme.barInset
    }
    // What stands to the right of the island, with its gap.
    readonly property real beside: beyond.width > 0 ? beyond.width + Theme.barInset : 0
    Component {
        id: clockC
        BarPiece {
            band: root.band
            implicitWidth: time.implicitWidth + 28
            Label {
                id: time
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: parent.nudge
                text: Qt.formatTime(Clock.date, Config.use24Hour ? "HH:mm" : "h:mm ap")
                weight: Font.Bold
                font.pixelSize: Math.round(Config.islandClock * Config.textScale)
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    ShellState.dash = "today";
                    root.openFrom("dashboard", parent);
                }
            }
        }
    }

    // What the slices of the workspaces and the title show, from services/Spaces.qml.
    Component {
        id: spacesC
        BarSpaces {
            id: spaces
            readonly property var all: Spaces.on(root.screen.name)
            band: root.band
            opacity: root.opened ? 0 : 1
            spaces: all.map(s => ({
                        name: s.name,
                        active: s.active,
                        use: s.use
                    }))
            // As far as the island, less what else is on the left.
            room: root.roomFor("workspaces")
            Component.onCompleted: root.spacesItem = spaces
            // The current one opens into the overview.
            onPicked: i => i === active ? ShellState.toggleOverview(root.screen) : Spaces.go(root.screen.name, all[i].name)
            onStepped: by => {
                const next = active + by;
                if (next >= 0 && next < all.length)
                    Spaces.go(root.screen.name, all[next].name);
            }
        }
    }
    Component {
        id: titleC
        BarTitle {
            // The window in front on this display.
            readonly property var front: Spaces.on(root.screen.name).find(s => s.active)?.front ?? null
            band: root.band
            name: front ? Spaces.nameOf(front.app) : ""
            title: Spaces.titleOf(front)
            shown: front !== null && root.width > 1000 && most > 70
            most: Math.min(root.width * Config.barTitle, root.roomFor("window"))
        }
    }

    Component {
        id: markC
        BarPiece {
            id: mark
            band: root.band
            implicitWidth: implicitHeight
            over: markMouse.containsMouse
            ArtixMark {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: mark.nudge
                size: 16
                color: Colors.glassBright
            }
            MouseArea {
                id: markMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openFrom("launcher", parent)
            }
        }
    }

    // Not in use: BarSpaces and BarTitle show these two now. They stay as they were until the move to the new Shale, because branch
    // `stream` changes them; then they go, and spacesC and titleC take the data from there (docs/retheme.md).
    Component {
        id: workspacesC
        BarPiece {
            id: ws
            band: root.band
            readonly property var desktops: Shale.desktopsFor(root.screen.name)
            readonly property int active: desktops.findIndex(d => d.letter === d.letter.toLowerCase())
            readonly property int cell: Theme.barGroup - 6
            // Room for the joined Artix mark and the rule after it.
            readonly property int lead0: root.markJoins ? 34 : 0
            // The pill sits 5 px from the group's edge on every side (3 px
            // padding + 2 px inside its cell), so its radius is concentric.
            readonly property int pad: 3
            readonly property int pillInset: (Theme.barGroup - (cell - 4)) / 2
            implicitWidth: lead0 + desktops.length * cell + 2 * pad
            // The active mark stretches to the next workspace and then shrinks
            // onto it: its leading edge moves first.
            readonly property real target: Math.max(0, active) * cell
            property real lead: target
            property real trail: target
            Behavior on lead {
                NumberAnimation {
                    duration: Motion.fast2
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.standard
                }
            }
            Behavior on trail {
                NumberAnimation {
                    duration: Motion.moderate2
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.standard
                }
            }
            Rectangle {
                visible: ws.active >= 0
                x: ws.pad + 2 + ws.lead0 + Math.min(ws.lead, ws.trail)
                width: Math.abs(ws.lead - ws.trail) + ws.cell - 4
                height: ws.cell - 4
                anchors.verticalCenter: parent.verticalCenter
                radius: Theme.inner(Theme.radiusGroup, ws.pillInset)
                color: Colors.accent
            }
            Item {
                visible: root.markJoins
                width: ws.lead0
                height: parent.height
                ArtixMark {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    size: 16
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 14
                    color: Colors.rule
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openFrom("launcher", parent)
                }
            }
            Row {
                x: ws.pad + ws.lead0
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: ws.desktops
                    Item {
                        id: cellItem
                        required property var modelData
                        required property int index
                        readonly property bool isActive: index === ws.active
                        readonly property string state: modelData.letter.toLowerCase()
                        width: ws.cell
                        height: ws.cell
                        Label {
                            anchors.centerIn: parent
                            text: cellItem.modelData.name
                            font.pixelSize: Theme.textSmall
                            weight: cellItem.isActive ? Font.DemiBold : Font.Normal
                            color: cellItem.isActive ? Colors.onAccent : cellItem.state === "u" ? Colors.red : cellItem.state === "o" ? Colors.ink : Colors.faint
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Shale.focus(root.screen.name, cellItem.modelData.name)
                        }
                    }
                }
            }
            WheelHandler {
                onWheel: e => {
                    const next = ws.active + (e.angleDelta.y > 0 ? -1 : 1);
                    if (next >= 0 && next < ws.desktops.length)
                        Shale.focus(root.screen.name, ws.desktops[next].name);
                }
            }
        }
    }

    Component {
        id: windowC
        BarPiece {
            id: win
            band: root.band
            readonly property var toplevel: ToplevelManager.activeToplevel
            readonly property string title: toplevel?.title ?? ""
            readonly property string appId: toplevel?.appId ?? ""
            shown: title !== "" && root.width > 1000
            implicitWidth: Math.min(winRow.implicitWidth + 2 * Theme.gap + 4, root.width * Config.barTitle)
            RowLayout {
                id: winRow
                anchors.fill: parent
                anchors.leftMargin: Theme.gap + 2
                anchors.rightMargin: Theme.gap + 2
                spacing: Theme.gap
                AppIcon {
                    size: 16
                    source: Quickshell.iconPath(DesktopEntries.heuristicLookup(win.appId)?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                }
                Label {
                    Layout.fillWidth: true
                    text: Theme.clip(win.title)
                    color: Colors.dim
                    font.pixelSize: Theme.textSmall + 1
                }
            }
        }
    }

    Component {
        id: recordingC
        BarPiece {
            band: root.band
            shown: Recorder.recording
            implicitWidth: recRow.implicitWidth + 20
            fill: Colors.alpha(Colors.red, 0.16)
            RowLayout {
                id: recRow
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: parent.nudge
                spacing: 6
                Rectangle {
                    implicitWidth: 8
                    implicitHeight: 8
                    radius: 4
                    color: Colors.red
                    SequentialAnimation on opacity {
                        running: Recorder.recording
                        loops: Animation.Infinite
                        NumberAnimation {
                            to: 0.3
                            duration: Motion.slow2
                        }
                        NumberAnimation {
                            to: 1
                            duration: Motion.slow2
                        }
                    }
                }
                Label {
                    text: Tr.t("record.stop", {
                        time: Recorder.format(Recorder.elapsed)
                    })
                    font.pixelSize: Theme.textBar
                    color: Colors.red
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Recorder.stop()
            }
        }
    }

    Component {
        id: trayC
        BarPiece {
            id: tray
            band: root.band
            shown: SystemTray.items.values.length > 0
            implicitWidth: trayRow.implicitWidth + 12
            Row {
                id: trayRow
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: parent.nudge
                spacing: 6
                Repeater {
                    model: SystemTray.items
                    Item {
                        id: trayItem
                        required property var modelData
                        width: 18
                        height: 18
                        AppIcon {
                            anchors.fill: parent
                            source: trayItem.modelData.icon
                            size: 18
                        }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: m => {
                                const item = trayItem.modelData;
                                if (m.button === Qt.LeftButton && !item.onlyMenu) {
                                    item.activate();
                                } else if (item.hasMenu) {
                                    ShellState.trayItem = item;
                                    root.openFrom("traymenu", trayItem);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // The icons of Config.barStatus, a slice each.
    Component {
        id: statusC
        Row {
            id: status
            property bool shown: true
            // As a BarPiece, for its first and its last one.
            property bool opens: false
            property bool atRight: false
            Component.onCompleted: root.statusItem = status
            spacing: Theme.barInset
            readonly property var names: Config.barStatus.filter(n => Switches.all[n]?.sheet && (Switches.all[n].there ?? true))
            // {x, w} of each, for the ribbon.
            readonly property var places: {
                const found = {};
                for (let i = 0; i < slices.count; i++) {
                    const s = slices.itemAt(i);
                    if (s)
                        found[s.name] = {
                            x: s.x,
                            w: s.width
                        };
                }
                return found;
            }
            Repeater {
                id: slices
                model: status.names
                StatusSlice {
                    required property string modelData
                    required property int index
                    name: modelData
                    band: root.band
                    opens: index === 0 && status.opens
                    atRight: index === status.names.length - 1 && status.atRight
                    onPressed: root.openPiece(name, this)
                }
            }
        }
    }

    // Optional: add "weather" to Config.bar; needs Config.weatherLocation.
    Component {
        id: weatherC
        BarPiece {
            band: root.band
            shown: Weather.ready
            implicitWidth: weatherRow.implicitWidth + 20
            RowLayout {
                id: weatherRow
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: parent.nudge
                spacing: 6
                Glyph {
                    text: Weather.glyph
                    size: 16
                    color: Colors.glassBright
                }
                Label {
                    text: Math.round(Weather.temperature) + "°"
                    font.pixelSize: Theme.textBar
                }
            }
        }
    }

    // A dot for each capture device in use: mic, camera.
    Component {
        id: privacyC
        BarPiece {
            band: root.band
            shown: Privacy.active
            implicitWidth: privacyRow.implicitWidth + 20
            fill: Colors.alpha(Colors.yellow, 0.16)
            RowLayout {
                id: privacyRow
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: parent.nudge
                spacing: 8
                Glyph {
                    visible: Privacy.mic
                    text: "󰍬"
                    size: 16
                    color: Colors.yellow
                }
                Glyph {
                    visible: Privacy.camera
                    text: "󰄀"
                    size: 16
                    color: Colors.yellow
                }
            }
        }
    }

    // CPU and memory readout; the dashboard's System tab has the details.
    Component {
        id: statsC
        BarPiece {
            id: stats
            band: root.band
            readonly property bool numbers: Config.showStats && root.width > 1100
            readonly property bool watched: Config.showBusy
            readonly property var parts: watched ? SystemStats.attention.slice(0, 2) : []
            shown: numbers || parts.length > 0
            implicitWidth: statsRow.implicitWidth + 20
            over: statsMouse.containsMouse
            // Readings run only for what shows: every 2 s for the numbers, every 10 s to watch.
            property int asUser: 0
            property int asWatcher: 0
            function count(user, watcher) {
                SystemStats.users += user - asUser;
                SystemStats.watchers += watcher - asWatcher;
                asUser = user;
                asWatcher = watcher;
            }
            onNumbersChanged: count(numbers ? 1 : 0, watched ? 1 : 0)
            onWatchedChanged: count(numbers ? 1 : 0, watched ? 1 : 0)
            Component.onCompleted: count(numbers ? 1 : 0, watched ? 1 : 0)
            Component.onDestruction: count(0, 0)
            RowLayout {
                id: statsRow
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: parent.nudge
                spacing: 6
                Glyph {
                    visible: stats.numbers
                    text: "󰍛"
                    size: 16
                    color: Colors.glassBright
                }
                Label {
                    visible: stats.numbers
                    text: Math.round(SystemStats.cpu) + "%"
                    font.pixelSize: Theme.textBar
                }
                Glyph {
                    visible: stats.numbers
                    Layout.leftMargin: 6 // sets the pair apart from the CPU value
                    text: "󰘚"
                    size: 16
                    color: Colors.glassBright
                }
                Label {
                    visible: stats.numbers
                    text: SystemStats.memUsed.toFixed(1) + "G"
                    font.pixelSize: Theme.textBar
                }
                // A part shows up only while it is busy or nearly full.
                Repeater {
                    model: stats.parts.length
                    RowLayout {
                        id: part
                        required property int index
                        readonly property var info: stats.parts[index] ?? {
                            name: "",
                            value: "",
                            level: 0
                        }
                        Layout.leftMargin: index > 0 || stats.numbers ? 8 : 0
                        spacing: 6
                        Label {
                            text: Theme.clip(part.info.name)
                            color: Colors.glassDim
                            font.pixelSize: Theme.textBar
                        }
                        Label {
                            text: part.info.value
                            color: [Colors.ink, Colors.yellow, Colors.red][part.info.level]
                            font.pixelSize: Theme.textBar
                        }
                    }
                }
            }
            MouseArea {
                id: statsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    ShellState.dash = "system";
                    root.openFrom("dashboard", stats);
                }
            }
        }
    }

    Component {
        id: authixC
        PieceSlice {
            bar: root
            name: "authix"
            // The second button locks the vault.
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: Authix.lock()
            }
        }
    }
    Component {
        id: notificationsC
        PieceSlice {
            bar: root
            name: "notifications"
        }
    }
    Component {
        id: powerC
        PieceSlice {
            bar: root
            name: "power"
        }
    }
}
