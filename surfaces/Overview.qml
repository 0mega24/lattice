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
    Component.onDestruction: Snapshots.paused = false

    readonly property string screenName: screen?.name ?? ""
    readonly property int current: Shale.shownOn(screenName)?.id ?? 0
    // The workspaces with a card, and the ids of the windows in them, those of the current subspace first.
    readonly property var workspaces: Shale.workspacesOn(screenName).filter(w => w.shown || w.use)
    readonly property var windows: [...workspaces].sort((a, b) => b.shown - a.shown).reduce((all, w) => all.concat(windowsIn(w)), [])
    // Window id -> its picture.
    property var shots: ({})
    property int selected: 0
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var matches: windows.filter(id => [Shale.windows[id]?.title, Shale.windows[id]?.app_id].some(text => text?.toLowerCase().includes(query)))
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

    function subspacesIn(workspace) {
        return [...workspace.subspaces].sort((a, b) => (b === current) - (a === current));
    }
    function windowsIn(workspace) {
        const subspaces = subspacesIn(workspace);
        return Object.values(Shale.windows).filter(w => subspaces.includes(w.subspace)).sort((a, b) => subspaces.indexOf(a.subspace) - subspaces.indexOf(b.subspace)).map(w => w.id);
    }
    // The snapshot of a subspace has its name, also in the file.
    function shotKey(subspace) {
        return screenName + "/" + (Shale.subspaces[subspace]?.name ?? "");
    }
    function close() {
        ShellState.overview = false;
    }
    function activate(window) {
        if (!window)
            return;
        Shale.focusWindow(window);
        close();
    }
    function goTo(workspace) {
        Shale.showWorkspace(workspace);
        close();
    }

    Component.onCompleted: {
        if (current)
            Snapshots.take(screenName, Shale.subspaces[current].name);
        else
            ready = true;
        capture.running = true;
    }
    Connections {
        target: Snapshots
        function onTaken(key) {
            if (root.current && key === root.shotKey(root.current))
                root.ready = true;
        }
    }
    Timer {
        running: true
        interval: 600
        onTriggered: root.ready = true
    }

    // Each window captured on its own with grim -T, so the windows of hidden
    // subspaces show too (as they last drew).
    Process {
        id: capture
        readonly property string folder: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/quickshell-windows"
        command: [Config.ctl, "run", "windows", folder, ...root.windows.map(id => Shale.windows[id].identifier)]
        stdout: StdioCollector {
            onStreamFinished: {
                const done = text.split("\n"), shots = {};
                for (const id of root.windows) {
                    const identifier = Shale.windows[id]?.identifier;
                    if (done.includes(identifier))
                        shots[id] = `file://${capture.folder}/${identifier}.png?${Date.now()}`;
                }
                root.shots = shots;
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
            source: Snapshots.shots[root.shotKey(root.current)] ?? ""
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
                model: ScriptModel {
                    values: root.workspaces.map(w => w.id)
                }
                ColumnLayout {
                    id: deskCard
                    required property int modelData
                    readonly property var workspace: root.workspaces.find(w => w.id === modelData) ?? null
                    readonly property bool isCurrent: workspace?.shown ?? false
                    // The snapshot of a subspace, or before a visit, the capture of a window.
                    readonly property string shot: workspace ? root.subspacesIn(workspace).map(id => Snapshots.shots[root.shotKey(id)]).find(Boolean) ?? root.windowsIn(workspace).map(id => root.shots[id]).find(Boolean) ?? "" : ""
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
                            onClicked: root.goTo(deskCard.workspace)
                        }
                    }
                    Label {
                        text: (Shale.workspaces[deskCard.modelData]?.name ?? "") + (deskCard.isCurrent ? " · current" : "")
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
            placeholder: "type to filter windows"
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
                    model: ScriptModel {
                        values: root.matches
                    }
                    ColumnLayout {
                        id: card
                        required property int modelData
                        required property int index
                        readonly property bool isSelected: index === root.selected
                        readonly property string shot: root.shots[modelData] ?? ""
                        readonly property var win: Shale.windows[modelData] ?? null
                        readonly property string appId: win?.app_id ?? ""
                        spacing: 8
                        Rectangle {
                            implicitWidth: grid.cardWidth
                            implicitHeight: Math.round(Math.max(grid.cardWidth * 0.45, Math.min(grid.cardWidth * 0.7, grid.cardWidth * (card.win?.box.height ?? 0) / Math.max(1, card.win?.box.width ?? 1))))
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
                                    source: Quickshell.iconPath(DesktopEntries.heuristicLookup(card.appId)?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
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
                                source: Quickshell.iconPath(DesktopEntries.heuristicLookup(card.appId)?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                            }
                            Label {
                                text: DesktopEntries.heuristicLookup(card.appId)?.name ?? card.appId
                                weight: Font.DemiBold
                            }
                            Label {
                                Layout.fillWidth: true
                                text: Shale.titleOf(card.win)
                                color: Colors.dim
                            }
                            Label {
                                text: Shale.subspaces[card.win?.subspace]?.name ?? ""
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
            text: root.windows.length === 0 ? "No windows" : "No matching windows"
            color: Colors.dim
        }
    }
}
