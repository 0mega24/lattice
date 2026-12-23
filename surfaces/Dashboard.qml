pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

ColumnLayout {
    id: root
    spacing: Theme.gap
    width: 744
    Component.onCompleted: {
        SystemStats.detailUsers++;
        Media.positionUsers++;
    }
    Component.onDestruction: {
        SystemStats.detailUsers--;
        Media.positionUsers--;
    }

    component Card: Rectangle {
        // Concentric with the panel around it.
        radius: Theme.inner(Theme.radiusPanel, Theme.gap)
        color: Colors.layer2
    }
    // Config.dashboardTabs lists the tabs by name, in order; ShellState.dashTab is an index into it.
    readonly property var tabInfo: ({
            overview: {
                icon: "󰕮",
                name: "Overview"
            },
            system: {
                icon: "󰍛",
                name: "System"
            },
            storage: {
                icon: "󰋊",
                name: "Storage"
            },
            graphics: {
                icon: "󰢮",
                name: "Graphics"
            },
            processes: {
                icon: "list_alt",
                name: "Processes"
            },
            work: {
                icon: "󰃖",
                name: "Work"
            }
        })
    readonly property var tabs: Config.dashboardTabs.map(n => tabInfo[n])
    readonly property int tab: Math.min(ShellState.dashTab, tabs.length - 1)
    // Long lists of parts fold; "o" opens them.
    property bool unfolded: false
    // Height for a page: the screen without the bar, the panel's title, tabs and footer.
    readonly property real room: (QsWindow.window?.screen.height ?? 1080) - Theme.barHeight - 190
    readonly property bool scrolls: pages.visible && pages.contentHeight > pages.height + 1
    function scroll(step) {
        pages.contentY = Math.max(0, Math.min(pages.contentHeight - pages.height, pages.contentY + step * 120));
    }
    onTabNameChanged: pages.contentY = 0
    readonly property bool folds: tabName === "system" && (SystemStats.loads.length > 4 || SystemStats.memories.length > 3 || SystemStats.drives.length > 6) || tabName === "graphics" && SystemStats.hw.gpus.length > 2
    readonly property string tabName: Config.dashboardTabs[tab] ?? ""

    // Tabs: a key chip each; the selection is a tonal highlight that slides
    // between them. Scroll over the row to switch.
    Item {
        Layout.alignment: Qt.AlignLeft
        implicitWidth: tabRow.implicitWidth
        implicitHeight: 32
        Rectangle {
            readonly property Item current: tabRepeater.count > 0 ? tabRepeater.itemAt(root.tab) : null
            x: current?.x ?? 0
            width: current?.width ?? 0
            height: parent.height
            radius: Theme.radiusRow
            color: Colors.selected
            Behavior on x {
                Anim {
                    easing.bezierCurve: Motion.standard
                }
            }
            Behavior on width {
                Anim {}
            }
        }
        Row {
            id: tabRow
            spacing: 4
            Repeater {
                id: tabRepeater
                model: root.tabs
                Item {
                    id: tab
                    required property var modelData
                    required property int index
                    width: tabLabel.implicitWidth + 24
                    height: 32
                    Row {
                        id: tabLabel
                        anchors.centerIn: parent
                        spacing: 8
                        KeyChip {
                            anchors.verticalCenter: parent.verticalCenter
                            key: String(tab.index + 1)
                            active: tab.index === root.tab
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.name
                            color: tab.index === root.tab ? Colors.ink : Colors.dim
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.dashTab = tab.index
                    }
                }
            }
        }
        WheelHandler {
            onWheel: e => ShellState.dashTab = Math.max(0, Math.min(root.tabs.length - 1, root.tab + (e.angleDelta.y < 0 ? 1 : -1)))
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: root.tabName === "overview"
        spacing: Theme.gap

        // Greeting, time and uptime.
        Card {
            Layout.preferredWidth: 168
            Layout.fillHeight: true
            implicitHeight: 236
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 4
                Label {
                    text: {
                        const h = Clock.hours;
                        return h < 5 ? "good night" : h < 12 ? "good morning" : h < 18 ? "good afternoon" : "good evening";
                    }
                    color: Colors.dim
                }
                Label {
                    text: Qt.formatDateTime(Clock.date, Config.use24Hour ? "HH:mm" : "h:mm")
                    mono: true
                    font.pixelSize: 40
                    font.weight: Font.Bold
                }
                Label {
                    text: Qt.formatDateTime(Clock.date, "dddd\nd MMMM").toLowerCase()
                    color: Colors.dim
                }
                Item {
                    Layout.fillHeight: true
                }
                Label {
                    text: "up " + SystemStats.formatUptime()
                    mono: true
                    font.pixelSize: Theme.textSmall
                    color: Colors.dim
                }
            }
        }

        Card {
            id: calendar
            Layout.preferredWidth: 236
            Layout.fillHeight: true
            implicitHeight: 236
            property int offset: 0
            // A string only signals when the day changes, so the grid is not
            // rebuilt on every clock tick.
            readonly property string todayKey: Clock.date.getFullYear() + "-" + Clock.date.getMonth() + "-" + Clock.date.getDate()
            // Built from numbers: Qt's JS engine cannot parse date strings
            // like toDateString(), which produced NaN dates.
            readonly property date today: {
                const [y, m, d] = todayKey.split("-").map(Number);
                return new Date(y, m, d);
            }
            readonly property date month: new Date(today.getFullYear(), today.getMonth() + offset, 1)
            readonly property var days: {
                const first = (month.getDay() + 6) % 7;
                const start = new Date(month.getFullYear(), month.getMonth(), 1 - first);
                const out = [];
                for (let i = 0; i < 42; i++) {
                    const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
                    out.push({
                        day: d.getDate(),
                        inMonth: d.getMonth() === month.getMonth(),
                        today: d.toDateString() === today.toDateString()
                    });
                }
                return out;
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Label {
                        Layout.fillWidth: true
                        text: Qt.formatDate(calendar.month, "MMMM yyyy")
                        font.weight: Font.DemiBold
                    }
                    Button {
                        implicitWidth: 24
                        implicitHeight: 24
                        icon: "chevron-left"
                        onClicked: calendar.offset--
                    }
                    Button {
                        implicitWidth: 24
                        implicitHeight: 24
                        icon: "chevron-right"
                        onClicked: calendar.offset++
                        // Right-click returns to this month.
                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: calendar.offset = 0
                        }
                    }
                }
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 7
                    rowSpacing: 2
                    columnSpacing: 2
                    Repeater {
                        model: ["m", "t", "w", "t", "f", "s", "s"]
                        Label {
                            required property string modelData
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            mono: true
                            color: Colors.faint
                            font.pixelSize: Theme.textSmall
                        }
                    }
                    Repeater {
                        model: calendar.days
                        Rectangle {
                            id: dayCell
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            implicitHeight: 22
                            radius: Theme.radiusChip
                            color: modelData.today ? Colors.accent : "transparent"
                            Label {
                                anchors.centerIn: parent
                                text: dayCell.modelData.day
                                mono: true
                                font.pixelSize: Theme.textSmall
                                font.weight: dayCell.modelData.today ? Font.Bold : Font.Normal
                                color: dayCell.modelData.today ? Colors.onAccent : dayCell.modelData.inMonth ? Colors.ink : Colors.faint
                            }
                        }
                    }
                }
            }
            WheelHandler {
                onWheel: e => calendar.offset += e.angleDelta.y > 0 ? -1 : 1
            }
        }

        // Now playing, then the weather.
        Card {
            id: media
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            implicitHeight: 236
            readonly property var player: Media.active
            // Switches between players, out of the text's way.
            Button {
                z: 1
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 6
                implicitWidth: 24
                implicitHeight: 24
                visible: Media.players.length > 1
                icon: "arrow-right-left"
                onClicked: {
                    const list = Media.players;
                    Media.manual = list[(list.indexOf(Media.active) + 1) % list.length];
                }
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    ClippingRectangle {
                        implicitWidth: 120
                        implicitHeight: 120
                        radius: Theme.radiusChip
                        color: Colors.layer3
                        Icon {
                            anchors.centerIn: parent
                            visible: art.status !== Image.Ready
                            name: "music"
                            size: 22
                            color: Colors.dim
                        }
                        Image {
                            id: art
                            anchors.fill: parent
                            source: Media.art
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 240
                            sourceSize.height: 240
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.alignment: Qt.AlignBottom
                        spacing: 2
                        Label {
                            Layout.fillWidth: true
                            text: media.player ? Media.title || "unknown title" : "nothing playing"
                            color: media.player ? Colors.ink : Colors.dim
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: media.player !== null
                            text: Media.artist || media.player?.identity || ""
                            color: Colors.dim
                            elide: Text.ElideRight
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 4
                    radius: 2
                    color: Colors.layer3
                    visible: (media.player?.lengthSupported ?? false) && media.player.length > 0
                    Rectangle {
                        height: parent.height
                        radius: 2
                        width: parent.width * Math.min(1, (media.player?.position ?? 0) / Math.max(1, media.player?.length ?? 1))
                        color: Colors.accent
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        enabled: media.player?.canSeek ?? false
                        onClicked: e => media.player.position = media.player.length * e.x / width
                    }
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    visible: media.player !== null
                    spacing: 6
                    Button {
                        icon: "skip-back"
                        enabled: media.player?.canGoPrevious ?? false
                        onClicked: media.player.previous()
                    }
                    Button {
                        icon: Media.playing ? "pause" : "play"
                        kind: "primary"
                        enabled: media.player?.canTogglePlaying ?? false
                        onClicked: media.player.togglePlaying()
                    }
                    Button {
                        icon: "skip-forward"
                        enabled: media.player?.canGoNext ?? false
                        onClicked: media.player.next()
                    }
                }
                Item {
                    Layout.fillHeight: true
                }
                // Weather, when a place is set in settings › general.
                RowLayout {
                    Layout.fillWidth: true
                    visible: Weather.enabled
                    spacing: 8
                    Glyph {
                        text: Weather.glyph
                        size: 16
                        color: Colors.yellow
                    }
                    Label {
                        visible: Weather.ready
                        text: Math.round(Weather.temperature) + "°"
                        mono: true
                        font.weight: Font.DemiBold
                    }
                    Label {
                        Layout.fillWidth: true
                        text: Weather.ready ? [Weather.place, Weather.summary].filter(s => s).join(" · ") : Weather.error || "weather…"
                        color: Colors.dim
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // The part pages scroll when a machine has more parts than the screen has room for.
    Flickable {
        id: pages
        Layout.fillWidth: true
        visible: ["system", "storage", "graphics"].includes(root.tabName)
        implicitHeight: Math.min(contentHeight, root.room)
        contentHeight: page.implicitHeight
        clip: root.scrolls
        interactive: root.scrolls
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: page
            width: pages.width
            SystemTab {
                Layout.fillWidth: true
                visible: root.tabName === "system"
                unfolded: root.unfolded
                onToggled: root.unfolded = !root.unfolded
            }
            StorageTab {
                Layout.fillWidth: true
                visible: root.tabName === "storage"
            }
            GraphicsTab {
                Layout.fillWidth: true
                visible: root.tabName === "graphics"
                unfolded: root.unfolded
                onToggled: root.unfolded = !root.unfolded
            }
        }
        Behavior on contentY {
            enabled: !pages.moving
            Anim {}
        }
    }

    // Processes: top-style list, sortable by CPU or memory.
    Card {
        id: procCard
        Layout.fillWidth: true
        visible: root.tabName === "processes"
        implicitHeight: procColumn.implicitHeight + 32
        property bool byMem: false
        readonly property var rows: (byMem ? SystemStats.processes.byMem : SystemStats.processes.byCpu) ?? []
        // Bars are relative to the busiest listed process; labels stay exact.
        readonly property real maxCpu: Math.max(1, ...rows.map(r => r.cpu))
        readonly property real maxMem: Math.max(1, ...rows.map(r => r.mem))
        // Shared column widths so headers and rows line up.
        readonly property int pidWidth: 56
        readonly property int valueWidth: 64
        readonly property int gap: 14

        ColumnLayout {
            id: procColumn
            anchors.fill: parent
            anchors.margins: 16
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 6
                Glyph {
                    name: "list_alt"
                    size: 18
                    color: Colors.accent
                }
                Label {
                    Layout.fillWidth: true
                    text: "Processes"
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.rightMargin: 5
                    text: (SystemStats.processes.count ?? 0) + " running · CPU % of one core"
                    color: Colors.dim
                    font.pixelSize: Theme.textSmall
                }
                Repeater {
                    model: [["CPU", false], ["Memory", true]]
                    Button {
                        required property var modelData
                        implicitHeight: 28
                        text: modelData[0]
                        kind: procCard.byMem === modelData[1] ? "primary" : "secondary"
                        onClicked: procCard.byMem = modelData[1]
                    }
                }
            }
            // Columns: name | pid | cpu bar + value | memory bar + value.
            // Name and the two bar columns share the free width equally.
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                spacing: procCard.gap
                Head {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: "Name"
                }
                Head {
                    Layout.preferredWidth: procCard.pidWidth
                    horizontalAlignment: Text.AlignRight
                    text: "PID"
                }
                Head {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: "CPU"
                    color: procCard.byMem ? Colors.dim : Colors.accent
                }
                Item {
                    Layout.preferredWidth: procCard.valueWidth
                }
                Head {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: "Memory"
                    color: procCard.byMem ? Colors.accent : Colors.dim
                }
                Item {
                    Layout.preferredWidth: procCard.valueWidth
                }
            }
            // Rows keyed by position: updates change values in place.
            Repeater {
                model: 12
                Rectangle {
                    id: proc
                    required property int index
                    readonly property var row: procCard.rows[index] ?? null
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: Theme.radiusRow
                    color: index % 2 ? "transparent" : Colors.alpha(Colors.layer3, 0.5)
                    visible: row !== null
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: procCard.gap
                        Label {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            text: proc.row?.name ?? ""
                            font.pixelSize: Theme.textSmall + 1
                        }
                        Mono {
                            Layout.preferredWidth: procCard.pidWidth
                            horizontalAlignment: Text.AlignRight
                            text: proc.row?.pid ?? ""
                            color: Colors.dim
                        }
                        Bar {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            fraction: (proc.row?.cpu ?? 0) / procCard.maxCpu
                            tint: (proc.row?.cpu ?? 0) >= 80 ? Colors.red : Colors.accent
                        }
                        Mono {
                            Layout.preferredWidth: procCard.valueWidth
                            horizontalAlignment: Text.AlignRight
                            text: (proc.row?.cpu ?? 0).toFixed(1) + "%"
                        }
                        Bar {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            fraction: (proc.row?.mem ?? 0) / procCard.maxMem
                        }
                        Mono {
                            Layout.preferredWidth: procCard.valueWidth
                            horizontalAlignment: Text.AlignRight
                            readonly property real mb: proc.row?.mem ?? 0
                            text: mb >= 1024 ? (mb / 1024).toFixed(2) + " GB" : mb.toFixed(0) + " MB"
                        }
                    }
                }
            }
        }
    }

    component Bar: Rectangle {
        property real fraction: 0
        property color tint: Colors.accent
        implicitHeight: 6
        radius: 3
        color: Colors.layer3
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, parent.fraction))
            height: parent.height
            radius: 3
            color: parent.tint
            Behavior on width {
                Anim {}
            }
        }
    }
    component Head: Label {
        color: Colors.dim
        font.pixelSize: Theme.textSmall
        font.weight: Font.DemiBold
    }
    component Mono: Label {
        font.family: Theme.mono
        font.pixelSize: Theme.textSmall
    }
    WorkTab {
        Layout.fillWidth: true
        Layout.preferredHeight: 320
        visible: root.tabName === "work"
    }
}
