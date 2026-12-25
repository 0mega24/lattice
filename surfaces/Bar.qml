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
// center. In band mode (Config.barStyle) the slices lose their fill and one
// full-width bar carries them, so a gapless monocle window meets the bar edge to edge. Config.bar lists the modules; Config.barOpacity
// sets the fill.
Item {
    id: root
    required property var screen
    // Its name.
    required property string output
    required property Item island
    required property bool band
    implicitHeight: Theme.barHeight
    // Same in both styles, so switching between monocle and tiled moves nothing.
    readonly property real groupY: Theme.barInset

    readonly property bool ribbonHere: ShellState.panel === "controls" && ShellState.sameScreen(ShellState.screen, root.screen)
    // Opens the piece of the ribbon that a slice is: alone, or with all the others (Config.controlsAlone).
    function openPiece(name, item) {
        if (ribbonHere && ShellState.alone && ShellState.section === name)
            ShellState.close();
        else
            openRibbon(name, item, ribbonHere ? ShellState.alone : Config.controlsAlone);
    }
    // `alone`: only the piece `name`; or all of them, with that one open.
    function openRibbon(name, item, alone) {
        ShellState.section = name;
        if (!ribbonHere)
            openFrom("controls", item);
        ShellState.alone = alone;
    }
    // Opens a panel growing out of `item`.
    function openFrom(name, item) {
        const p = item.mapToItem(null, 0, 0);
        ShellState.open(name, root.screen, Qt.rect(p.x, p.y, item.width, item.height));
    }

    // Only Shale's primary has the full bar; the others show the workspaces, centered.
    readonly property bool primary: Shale.isPrimary(output)
    // Where the right groups begin: the island ends before it.
    readonly property alias rightStart: right.x

    // Each display has its own modules: the primary Config.bar, the others Config.barScreens by the name of the output, or what is for all of them.
    readonly property var set: primary ? Config.bar : Config.barScreens[output] ?? Config.barScreens.side ?? {}

    // What is left of a slice while the open dashboard has a piece for the same.
    function told(piece) {
        return Config.dashboardTabs.includes(piece) ? 1 - island.given : 1;
    }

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
        const at = (set.right ?? []).indexOf(name), item = at < 0 || rightOnes.made < 0 ? null : rightOnes.itemAt(at);
        return item?.visible ? {
            x: right.x + item.x,
            w: item.width
        } : undefined;
    }

    // Slices of one group of Config.barBlocks that stand side by side share one ground: [[name, ...], ...].
    readonly property var blocks: {
        const found = [];
        let before = -1;
        for (const name of pieceNames) {
            if (!(Switches.all[name]?.there ?? modules[name] !== undefined))
                continue;
            const group = Config.barBlocks.findIndex(b => b.includes(name));
            if (group >= 0 && group === before)
                found[found.length - 1].push(name);
            else
                found.push([name]);
            before = group;
        }
        return found.filter(b => b.length > 1);
    }
    function joined(name) {
        return blocks.some(b => b.includes(name));
    }
    // Whether it is the first (0) or the last (-1) of its block.
    function ends(name, at) {
        return blocks.some(b => b[at < 0 ? b.length - 1 : 0] === name);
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
                // "plugin:<name>" loads Bar.qml of that plugin (see plugins/README.md).
                source: modelData.startsWith("plugin:") ? Plugins.url(modelData, "Bar") : ""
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
    Repeater {
        model: root.blocks.length
        BarPiece {
            required property int index
            readonly property var first: root.placeOf(root.blocks[index]?.[0] ?? "")
            readonly property var last: root.placeOf(root.blocks[index]?.slice(-1)[0] ?? "")
            visible: root.out === 0 && !!first && !!last
            x: first?.x ?? 0
            y: root.groupY
            width: last ? last.x + last.w - x : 0
            band: root.band
            opens: x <= right.x + 1
            atRight: x + width >= right.x + right.width - 1
        }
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
            property int made: 0
            onItemAdded: made++
            model: root.set.right ?? []
            Loader {
                id: place
                required property string modelData
                required property int index
                Binding {
                    target: place.item
                    property: "opens"
                    value: root.last(rightOnes, place.index, -1)
                    when: place.item?.opens !== undefined
                }
                Binding {
                    target: place.item
                    property: "atRight"
                    value: root.last(rightOnes, place.index, 1)
                    when: place.item?.atRight !== undefined
                }
                sourceComponent: root.modules[modelData] ?? null
                // "plugin:<name>" loads Bar.qml of that plugin (see plugins/README.md).
                source: modelData.startsWith("plugin:") ? Plugins.url(modelData, "Bar") : ""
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
            readonly property var all: Spaces.on(root.output)
            band: root.band
            block: Config.barBlocks.some(b => b.includes("workspaces"))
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
            onPicked: i => i === active ? ShellState.toggleOverview(root.screen) : Spaces.go(root.output, all[i].name)
            onStepped: by => {
                const next = active + by;
                if (next >= 0 && next < all.length)
                    Spaces.go(root.output, all[next].name);
            }
        }
    }
    Component {
        id: titleC
        BarTitle {
            // The window in front on this display. Its picture in the overview has the title too.
            opacity: root.opened ? 0 : 1
            readonly property var front: Spaces.frontOn(root.output)
            band: root.band
            name: front ? Spaces.nameOf(front.app) || Spaces.titleOf(front) : ""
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
            implicitWidth: trayRow.implicitWidth + 2 * Config.barPad + 2
            Row {
                id: trayRow
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: parent.nudge
                spacing: 12
                Repeater {
                    model: SystemTray.items
                    Item {
                        id: trayItem
                        required property var modelData
                        width: 18
                        height: 18
                        AppIcon {
                            anchors.fill: parent
                            source: Spaces.themed(trayItem.modelData.icon)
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
                    bar: root
                    band: root.band
                    inside: root.joined(modelData)
                    leads: root.ends(modelData, 0)
                    trails: root.ends(modelData, -1)
                    opens: index === 0 && status.opens
                    atRight: index === status.names.length - 1 && status.atRight
                    onPressed: root.openPiece(name, this)
                    onPressedTwice: root.openRibbon(name, this, false)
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
            // The dashboard has a piece for it.
            opacity: root.told("weather")
            implicitWidth: weatherRow.implicitWidth + 20
            RowLayout {
                id: weatherRow
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: parent.nudge
                spacing: 6
                Icon {
                    name: Weather.icon
                    size: 16
                    color: Colors.glassBright
                }
                Label {
                    text: Math.round(Weather.temperature) + "°"
                    font.pixelSize: Theme.textBar
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    ShellState.dash = "weather";
                    root.openFrom("dashboard", parent);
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
                Icon {
                    visible: Privacy.mic
                    name: "mic"
                    size: 16
                    color: Colors.yellow
                }
                Icon {
                    visible: Privacy.camera
                    name: "camera"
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
            opacity: root.told("system")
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
                Icon {
                    visible: stats.numbers
                    name: "cpu"
                    size: 16
                    color: Colors.glassBright
                }
                Label {
                    visible: stats.numbers
                    text: Math.round(SystemStats.cpu) + "%"
                    font.pixelSize: Theme.textBar
                }
                Icon {
                    visible: stats.numbers
                    Layout.leftMargin: 6 // sets the pair apart from the CPU value
                    name: "memory-stick"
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
