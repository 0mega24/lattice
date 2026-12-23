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

// Each module floats as its own group, in a row with the island (see
// Island.qml) in the centre. In band mode (Config.barStyle) the groups lose
// their fill and one full-width bar carries them, so a gapless monocle window
// meets the bar edge to edge. Config.bar lists the modules; Config.barOpacity
// sets the fill.
Item {
    id: root
    required property var screen
    required property Item island
    required property bool band
    implicitHeight: Theme.barHeight
    // Same in both styles, so switching between monocle and tiled moves nothing.
    readonly property real groupY: Theme.barInset

    // Opens a panel growing out of `item`.
    function openFrom(name, item) {
        const p = item.mapToItem(null, 0, 0);
        ShellState.open(name, root.screen, Qt.rect(p.x, p.y, item.width, item.height));
    }

    // Only Shale's primary has the full bar; the others show the workspaces, centred.
    readonly property bool primary: Shale.isPrimary(screen.name)
    // Where the right groups begin: the island ends before it.
    readonly property alias rightStart: right.x

    // The controls grow out of the status group (Controls.qml): how far they are out, and what they start from.
    property real out: 0
    property Item statusItem: null
    readonly property var slices: statusItem?.slices ?? ({})
    readonly property real statusEnd: statusItem ? right.x + statusItem.parent.x + statusItem.width : width - Theme.barInset
    readonly property int statusAt: (Config.bar.right ?? []).indexOf("status")

    // The mark right before the workspaces joins their group as its first cell,
    // so it is not a lone square at the edge.
    readonly property bool markJoins: {
        const l = primary ? Config.bar.left ?? [] : [];
        const i = l.indexOf("mark");
        return i >= 0 && l[i + 1] === "workspaces";
    }
    readonly property var modules: ({
            mark: markC,
            workspaces: workspacesC,
            window: windowC,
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

    component Group: Rectangle {
        property bool band: false
        // Whether the module shows; the Loader follows it, so a hidden module leaves no gap.
        property bool shown: true
        visible: shown
        implicitHeight: Theme.barGroup
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
        radius: Theme.radiusGroup
        color: band ? "transparent" : Colors.bar
    }

    RowLayout {
        anchors.left: parent.left
        anchors.leftMargin: Theme.barInset
        anchors.top: parent.top
        anchors.topMargin: root.groupY
        anchors.right: centreGap.left
        spacing: Theme.barInset
        Repeater {
            model: root.primary ? Config.bar.left ?? [] : []
            Loader {
                required property string modelData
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
        width: Math.max(root.island.restWidth, 2 * root.island.reachLeft) + 2 * Theme.barInset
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
            model: root.primary ? Config.bar.right ?? [] : []
            Loader {
                required property string modelData
                required property int index
                sourceComponent: root.modules[modelData] ?? null
                // "plugin:<name>" loads plugins/<name>/Bar.qml (see plugins/README.md).
                source: modelData.startsWith("plugin:") ? Qt.resolvedUrl("../plugins/" + modelData.slice(7) + "/Bar.qml") : ""
                // A hidden module must not leave a gap in the row.
                // The controls take the place of the status group and of what stands before it.
                opacity: index === root.statusAt ? (root.out > 0 ? 0 : 1) : index < root.statusAt ? Math.max(0, 1 - 3 * root.out) : 1
                enabled: root.out === 0 || index > root.statusAt
                visible: item?.shown ?? item?.visible ?? false
            }
        }
    }

    Loader {
        active: !root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.groupY
        sourceComponent: workspacesC
    }

    Component {
        id: markC
        Group {
            band: root.band
            shown: !root.markJoins
            implicitWidth: implicitHeight
            ArtixMark {
                anchors.centerIn: parent
                size: 18
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openFrom("launcher", parent)
            }
        }
    }

    Component {
        id: workspacesC
        Group {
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
        Group {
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
        Group {
            band: root.band
            shown: Recorder.recording
            implicitWidth: recRow.implicitWidth + 20
            color: Colors.alpha(Colors.red, 0.16)
            RowLayout {
                id: recRow
                anchors.centerIn: parent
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
                    text: Recorder.format(Recorder.elapsed) + " stop"
                    font.pixelSize: Theme.textSmall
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
        Group {
            id: tray
            band: root.band
            shown: SystemTray.items.values.length > 0
            implicitWidth: trayRow.implicitWidth + 12
            Row {
                id: trayRow
                anchors.centerIn: parent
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
                                    root.openFrom("tray", trayItem);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: statusC
        Group {
            id: status
            band: root.band
            Component.onCompleted: root.statusItem = status
            // Each icon with its part of the group, cut half way to the next one: {w, at, from, to, more}: its width, the middle of the icon,
            // what is on it with a little room (from, to) and where a second icon is.
            readonly property var slices: {
                const parts = [["quiet", quietAt], ["network", netAt, vpnAt], ["bluetooth", bluetoothAt], ["levels", soundAt, micAt], ["battery", batteryAt]].filter(p => p[1].visible);
                const found = {};
                let from = 0;
                parts.forEach(([name, first, more], i) => {
                    const last = more?.visible ? more : first, next = parts[i + 1]?.[1];
                    const to = next ? statusRow.x + (last.x + last.width + next.x) / 2 : width;
                    found[name] = {
                        w: to - from,
                        at: statusRow.x + first.x + 8 - from,
                        from: statusRow.x + first.x - 6 - from,
                        to: statusRow.x + last.x + last.width + 6 - from,
                        more: more ? statusRow.x + more.x - from : 0
                    };
                    from = to;
                });
                return found;
            }
            readonly property var battery: UPower.displayDevice
            readonly property bool hasBattery: battery?.isLaptopBattery ?? false
            readonly property bool charging: battery?.state === UPowerDeviceState.Charging || battery?.state === UPowerDeviceState.FullyCharged
            implicitWidth: statusRow.implicitWidth + 28
            color: statusMouse.containsMouse ? Colors.barHover : root.band ? "transparent" : Colors.bar
            RowLayout {
                id: statusRow
                anchors.centerIn: parent
                spacing: 16
                Icon {
                    id: quietAt
                    visible: Config.doNotDisturb
                    name: "bell-off"
                    color: Colors.yellow
                }
                Icon {
                    id: netAt
                    name: Network.wired ? "plug" : Network.status.wifi && Network.primary ? "wifi" : "wifi-off"
                    color: Network.primary ? Colors.ink : Colors.faint
                }
                // One icon family in the group: a nerd glyph here read as a stray shape.
                Icon {
                    id: vpnAt
                    visible: Network.vpn !== null
                    name: "shield-check"
                    color: Colors.accent
                }
                Icon {
                    id: bluetoothAt
                    visible: Bt.enabled
                    name: "bluetooth"
                }
                // A value sits close to its icon and takes only its own width, so every gap
                // in the group is the same; the group grows by a digit only at 10 and 100.
                RowLayout {
                    id: soundAt
                    spacing: 5
                    Icon {
                        name: Audio.muted ? "volume-x" : "volume"
                        color: Audio.muted ? Colors.faint : Colors.ink
                    }
                    Label {
                        text: Audio.volume
                        font.pixelSize: Theme.textSmall
                        color: Audio.muted ? Colors.faint : Colors.ink
                    }
                }
                Icon {
                    id: micAt
                    visible: Audio.micMuted
                    name: "mic-off"
                    color: Colors.yellow
                }
                RowLayout {
                    id: batteryAt
                    visible: status.hasBattery
                    spacing: 5
                    // One battery shape; charging shows in green. The split charging icon read as "(5)" at 16 px.
                    Icon {
                        name: "battery"
                        color: status.charging ? Colors.green : status.battery.percentage * 100 < Config.batteryLow ? Colors.red : Colors.ink
                    }
                    Label {
                        text: Math.round((status.battery?.percentage ?? 0) * 100)
                        font.pixelSize: Theme.textSmall
                    }
                }
            }
            MouseArea {
                id: statusMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                // The piece of the icon under the pointer opens.
                onClicked: m => {
                    let x = 0;
                    for (const name in status.slices) {
                        x += status.slices[name].w;
                        if (m.x <= x) {
                            // The bell is a switch: it opens nothing.
                            if (name !== "quiet")
                                ShellState.section = name;
                            break;
                        }
                    }
                    root.openFrom("controls", status);
                }
                onWheel: w => Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 5 : -5))
            }
        }
    }

    // Optional: add "weather" to Config.bar; needs Config.weatherLocation.
    Component {
        id: weatherC
        Group {
            band: root.band
            shown: Weather.ready
            implicitWidth: weatherRow.implicitWidth + 20
            RowLayout {
                id: weatherRow
                anchors.centerIn: parent
                spacing: 6
                Glyph {
                    text: Weather.glyph
                    size: 16
                    color: Colors.accent
                }
                Label {
                    text: Math.round(Weather.temperature) + "°"
                    font.pixelSize: Theme.textSmall
                }
            }
        }
    }

    // A dot for each capture device in use: mic, camera.
    Component {
        id: privacyC
        Group {
            band: root.band
            shown: Privacy.active
            implicitWidth: privacyRow.implicitWidth + 20
            color: Colors.alpha(Colors.yellow, 0.16)
            RowLayout {
                id: privacyRow
                anchors.centerIn: parent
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
        Group {
            id: stats
            band: root.band
            readonly property bool numbers: Config.showStats && root.width > 1100
            readonly property bool watched: Config.showBusy
            readonly property var parts: watched ? SystemStats.attention.slice(0, 2) : []
            shown: numbers || parts.length > 0
            implicitWidth: statsRow.implicitWidth + 20
            color: statsMouse.containsMouse ? Colors.barHover : root.band ? "transparent" : Colors.bar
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
                spacing: 6
                Glyph {
                    visible: stats.numbers
                    text: "󰍛"
                    size: 16
                    color: Colors.accent
                }
                Label {
                    visible: stats.numbers
                    text: Math.round(SystemStats.cpu) + "%"
                    font.pixelSize: Theme.textSmall
                }
                Glyph {
                    visible: stats.numbers
                    Layout.leftMargin: 6 // sets the pair apart from the CPU value
                    text: "󰘚"
                    size: 16
                    color: Colors.accent
                }
                Label {
                    visible: stats.numbers
                    text: SystemStats.memUsed.toFixed(1) + "G"
                    font.pixelSize: Theme.textSmall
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
                            color: Colors.dim
                            font.pixelSize: Theme.textSmall
                        }
                        Label {
                            text: part.info.value
                            color: [Colors.ink, Colors.yellow, Colors.red][part.info.level]
                            font.pixelSize: Theme.textSmall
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
                    ShellState.dashTab = Math.max(0, Config.dashboardTabs.indexOf("system"));
                    root.openFrom("dashboard", stats);
                }
            }
        }
    }

    // Authenticator: accent while the vault is unlocked; right click locks it.
    Component {
        id: authixC
        Group {
            id: shield
            band: root.band
            shown: Authix.available
            implicitWidth: implicitHeight
            color: shieldMouse.containsMouse ? Colors.barHover : root.band ? "transparent" : Colors.bar
            Glyph {
                anchors.centerIn: parent
                name: "shield_lock"
                size: 17
                color: Authix.initialized && !Authix.locked ? Colors.accent : Colors.ink
            }
            MouseArea {
                id: shieldMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => m.button === Qt.RightButton ? Authix.lock() : root.openFrom("authix", shield)
            }
        }
    }

    Component {
        id: notificationsC
        Group {
            id: bell
            band: root.band
            implicitWidth: implicitHeight
            color: bellMouse.containsMouse ? Colors.barHover : root.band ? "transparent" : Colors.bar
            // Unread notifications tint the bell with the accent.
            Icon {
                anchors.centerIn: parent
                name: Config.doNotDisturb ? "bell-off" : "bell"
                color: Notifs.count > 0 && !Config.doNotDisturb ? Colors.accent : Colors.ink
            }
            MouseArea {
                id: bellMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openFrom("notifications", bell)
            }
        }
    }

    Component {
        id: powerC
        Group {
            id: power
            band: root.band
            implicitWidth: implicitHeight
            color: powerMouse.containsMouse ? Colors.barHover : root.band ? "transparent" : Colors.bar
            Icon {
                anchors.centerIn: parent
                name: "power"
                color: Colors.red
            }
            MouseArea {
                id: powerMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openFrom("session", power)
            }
        }
    }
}
