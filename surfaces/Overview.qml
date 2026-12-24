pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.theme
import qs.services
import qs.components

// Not in use: Workspaces.qml is the overview now. This and services/Snapshots.qml stay as they were until the move to the new Shale,
// because branch `stream` changes them; then they go, and services/Spaces.qml takes the data from there.
//
// Full-screen overview: workspace cards on top, then every window on this
// screen, captured individually (including windows on hidden workspaces).
// Type to filter, arrows to choose, Enter or click to go there, Escape to
// close.
PanelWindow {
    id: root
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-overview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    // Shown once the current workspace has a fresh snapshot, so the
    // overview never photographs itself.
    visible: ready
    property bool ready: false
    onReadyChanged: Snapshots.paused = ready
    // Desktop chosen from a workspace card. Switched to only once this
    // surface is gone: Shale restores focus to the previous window when an
    // exclusive layer unmaps, and that window (still mid hide-animation)
    // would pull the old desktop back.
    property string pendingScreen: ""
    property string pendingDesk: ""
    Component.onDestruction: {
        Snapshots.paused = false;
        if (pendingDesk)
            Shale.focus(pendingScreen, pendingDesk);
    }

    readonly property string screenName: screen?.name ?? ""
    readonly property var desktops: Shale.desktopsFor(screenName)
    readonly property var current: desktops.find(d => d.letter === d.letter.toLowerCase()) ?? null
    readonly property string currentName: current?.name ?? ""
    readonly property var shown: desktops.filter(d => d.name === currentName || d.letter.toLowerCase() !== "f")
    property var windows: []
    property int selected: 0
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var matches: windows.filter(w => !query || w.title.toLowerCase().includes(query) || w.appId.toLowerCase().includes(query))
    onMatchesChanged: selected = Math.min(selected, Math.max(0, matches.length - 1))
    onSelectedChanged: {
        const item = cards.itemAt(selected);
        if (!item)
            return;
        if (item.y < scroller.contentY)
            scroller.contentY = item.y;
        else if (item.y + item.height > scroller.contentY + scroller.height)
            scroller.contentY = item.y + item.height - scroller.height;
    }

    function shotKey(desk) {
        return screenName + "/" + desk;
    }
    function close() {
        ShellState.overview = false;
    }
    function toplevelFor(w) {
        const all = ToplevelManager.toplevels.values;
        return all.find(t => t.appId === w.appId && t.title === w.title) ?? null;
    }
    function activate(w) {
        if (!w)
            return;
        Shale.focus(screenName, w.desk);
        toplevelFor(w)?.activate();
        close();
    }
    function goTo(desk) {
        pendingScreen = screenName;
        pendingDesk = desk;
        close();
    }

    Component.onCompleted: {
        if (current)
            Snapshots.take(screenName, current.name);
        else
            ready = true;
        shots.running = true;
    }
    Connections {
        target: Snapshots
        function onTaken(key) {
            if (root.current && key === root.shotKey(root.current.name))
                root.ready = true;
        }
    }
    Timer {
        running: true
        interval: 600
        onTriggered: root.ready = true
    }

    // Each window captured on its own with grim -T, so hidden workspaces'
    // windows show too (as they last drew).
    Process {
        id: shots
        command: [Config.ctl, "run", "windows", (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/quickshell-windows"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try {
                    list = JSON.parse(text);
                } catch (e) {}
                const output = Shale.outputs.find(o => o.connector === root.screenName);
                const order = root.shown.map(d => d.name);
                const stamp = Date.now();
                root.windows = list.filter(w => !output || w.monitor?.id === output.id).map(w => ({
                            desk: w.desktop?.name ?? "",
                            w: w.rectangle.width,
                            h: w.rectangle.height,
                            appId: w.app_id || "",
                            title: w.title || "",
                            shot: w.shot ? "file://" + w.shot + "?" + stamp : ""
                        })).sort((a, b) => (a.desk === root.currentName ? -1 : 0) - (b.desk === root.currentName ? -1 : 0) || order.indexOf(a.desk) - order.indexOf(b.desk));
            }
        }
    }

    // Backdrop: the current workspace, blurred and dimmed.
    Item {
        anchors.fill: parent
        opacity: root.ready ? 1 : 0
        Behavior on opacity {
            Anim {
                duration: Motion.moderate1
            }
        }
        Image {
            id: backdrop
            anchors.fill: parent
            source: root.current ? (Snapshots.shots[root.shotKey(root.current.name)] ?? "") : ""
            fillMode: Image.PreserveAspectCrop
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: backdrop
            blurEnabled: true
            blur: 1
            blurMax: 48
            brightness: -0.35
        }
        Rectangle {
            anchors.fill: parent
            color: Colors.alpha(Colors.ground, 0.35)
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 48
        width: parent.width - 160
        height: parent.height - 96
        spacing: 28
        opacity: root.ready ? 1 : 0
        scale: root.ready ? 1 : 0.97
        Behavior on opacity {
            Anim {
                duration: Motion.moderate2
            }
        }
        Behavior on scale {
            Anim {
                duration: Motion.moderate2
            }
        }

        // Workspace cards.
        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: 16
            Repeater {
                model: root.shown
                ColumnLayout {
                    id: deskCard
                    required property var modelData
                    readonly property bool isCurrent: modelData.name === root.currentName
                    // Its snapshot, or before a visit, its first window's capture.
                    readonly property string shot: Snapshots.shots[root.shotKey(modelData.name)] ?? root.windows.find(w => w.desk === modelData.name && w.shot)?.shot ?? ""
                    spacing: 6
                    Rectangle {
                        implicitWidth: 200
                        implicitHeight: Math.round(200 * root.height / Math.max(1, root.width))
                        radius: Theme.radiusRow
                        color: Colors.layer2
                        border.width: deskCard.isCurrent ? Theme.focusWidth : 0
                        border.color: deskCard.isCurrent ? Colors.accent : Colors.rule
                        ClippingRectangle {
                            anchors.fill: parent
                            anchors.margins: deskCard.isCurrent ? Theme.focusWidth : 0
                            radius: Theme.inner(Theme.radiusRow, anchors.margins)
                            color: "transparent"
                            Image {
                                anchors.fill: parent
                                source: deskCard.shot
                                fillMode: Image.PreserveAspectCrop
                                cache: false
                                asynchronous: true
                            }
                        }
                        StateLayer {
                            onClicked: root.goTo(deskCard.modelData.name)
                        }
                    }
                    Label {
                        text: deskCard.modelData.name + (deskCard.isCurrent ? " · " + Tr.t("overview.current") : "")
                        color: deskCard.isCurrent ? Colors.accent : Colors.dim
                        font.pixelSize: Theme.textSmall
                    }
                }
            }
        }

        // Keys the text input leaves (arrows at the text's ends, Tab, Escape) reach these handlers.
        Field {
            id: search
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 440
            placeholder: Tr.t("overview.filter")
            Component.onCompleted: focusInput()
            onAccepted: root.activate(root.matches[root.selected])
            Keys.onEscapePressed: root.close()
            Keys.onLeftPressed: root.selected = Math.max(0, root.selected - 1)
            Keys.onRightPressed: root.selected = Math.min(root.matches.length - 1, root.selected + 1)
            Keys.onUpPressed: root.selected = Math.max(0, root.selected - grid.columns)
            Keys.onDownPressed: root.selected = Math.min(root.matches.length - 1, root.selected + grid.columns)
            Keys.onTabPressed: root.selected = (root.selected + 1) % Math.max(1, root.matches.length)
        }

        // Windows, cut from their workspace snapshots.
        Flickable {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: grid.implicitHeight
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            visible: root.matches.length > 0
            GridLayout {
                id: grid
                x: (scroller.width - implicitWidth) / 2
                columns: Math.max(1, Math.min(3, root.matches.length))
                columnSpacing: 28
                rowSpacing: 24
                readonly property real cardWidth: Math.min(440, (root.width - 160 - (columns - 1) * 28) / columns)
                Repeater {
                    id: cards
                    model: root.matches
                    ColumnLayout {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool isSelected: index === root.selected
                        readonly property string shot: modelData.shot
                        spacing: 8
                        Rectangle {
                            implicitWidth: grid.cardWidth
                            implicitHeight: Math.round(Math.max(grid.cardWidth * 0.45, Math.min(grid.cardWidth * 0.7, grid.cardWidth * card.modelData.h / Math.max(1, card.modelData.w))))
                            radius: Theme.radiusPanel
                            color: Colors.layer2
                            border.width: card.isSelected ? Theme.focusWidth : 0
                            border.color: card.isSelected ? Colors.accent : Colors.rule
                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: card.isSelected ? Theme.focusWidth : 0
                                radius: Theme.inner(Theme.radiusPanel, anchors.margins)
                                color: "transparent"
                                Image {
                                    anchors.fill: parent
                                    visible: card.shot !== ""
                                    source: card.shot
                                    cache: false
                                    asynchronous: true
                                    fillMode: Image.PreserveAspectCrop
                                }
                                AppIcon {
                                    anchors.centerIn: parent
                                    visible: card.shot === ""
                                    size: 48
                                    source: Quickshell.iconPath(DesktopEntries.heuristicLookup(card.modelData.appId)?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                                }
                            }
                            StateLayer {
                                onClicked: root.activate(card.modelData)
                                onContainsMouseChanged: if (containsMouse)
                                    root.selected = card.index
                            }
                        }
                        RowLayout {
                            Layout.preferredWidth: grid.cardWidth
                            spacing: 8
                            AppIcon {
                                size: 18
                                source: Quickshell.iconPath(DesktopEntries.heuristicLookup(card.modelData.appId)?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                            }
                            Label {
                                text: DesktopEntries.heuristicLookup(card.modelData.appId)?.name ?? card.modelData.appId
                                weight: Font.DemiBold
                            }
                            Label {
                                Layout.fillWidth: true
                                text: card.modelData.title
                                color: Colors.dim
                            }
                            Label {
                                text: card.modelData.desk
                                color: Colors.dim
                                font.pixelSize: Theme.textSmall
                            }
                        }
                    }
                }
            }
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillHeight: true
            verticalAlignment: Text.AlignTop
            visible: root.matches.length === 0
            text: root.windows.length === 0 ? Tr.t("overview.none") : Tr.t("overview.noMatch")
            color: Colors.dim
        }
    }
}
