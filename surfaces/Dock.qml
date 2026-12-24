pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// Auto-hiding dock on the bottom edge: the pinned apps (Config.dockPinned) and the most launched, then in a piece of their own the
// running ones that are not among them, cut from each other as the slices of the bar are. Rest the pointer on the
// edge to show it. Off by default (Config.dock).
PanelWindow {
    id: root
    property bool hovered: false
    // Only when nothing else is open: it would show from behind that.
    readonly property bool alone: !(ShellState.overview || Extras.keyboard) && (ShellState.panel === "" || ShellState.panel === "dock" || !ShellState.sameScreen(ShellState.screen, screen))
    readonly property bool open: alone && (hovered || ShellState.panel === "dock" && ShellState.sameScreen(ShellState.screen, screen) || carried !== null)
    Covers {
        name: "dock"
        screen: root.screen
        on: root.visible && root.open && root.items.length > 0
        area: Qt.rect(dock.x, (root.screen?.height ?? 0) - dock.height - Config.pieceGap, dock.width, dock.height)
    }
    property var over: null
    // The app that is dragged: {id, icon, x, y}, and the place it would go to: a number, or -1 above the dock, which unpins it.
    property var carried: null
    readonly property int place: {
        if (!carried)
            return 0;
        if (carried.y < dock.y - 50)
            return -1;
        return Math.max(0, Math.min(pinned.length, Math.round((carried.x - dock.x - 12) / (Config.dockSize + 8 + Theme.mini))));
    }
    function carry(item, x, y) {
        const p = item.mapToItem(null, x, y);
        carried = {
            id: item.entry.id,
            icon: item.entry.icon,
            x: p.x,
            y: p.y
        };
    }
    function drop() {
        const id = carried.id, to = place;
        carried = null;
        if (to >= 0)
            DockApps.put(id, to);
        else if (DockApps.has(id))
            DockApps.toggle(id);
    }

    readonly property var pinned: DockApps.all
    readonly property var running: ToplevelManager.toplevels.values
    readonly property var items: {
        const out = pinned.map(entry => ({
                    entry,
                    toplevel: running.find(t => DesktopEntries.heuristicLookup(t.appId)?.id === entry.id) ?? null
                }));
        for (const t of running) {
            const entry = DesktopEntries.heuristicLookup(t.appId);
            if (!out.some(i => i.entry?.id === entry?.id))
                out.push({
                    entry,
                    toplevel: t
                });
        }
        return out;
    }

    readonly property real menuY: (screen?.height ?? 0) - Config.dockSize - 12 - 2 * Config.pieceGap
    visible: Config.dock
    anchors {
        bottom: true
        left: true
        right: true
    }
    // Room above it for an app that is dragged away.
    implicitHeight: Config.dockSize + 180
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-dock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Only the trigger strip takes input while hidden. It stays part of the open dock, with the gap
    // between them: else a pointer that rests on the edge has left, and the dock closes.
    mask: Region {
        item: trigger
        Region {
            item: root.carried ? all : root.open ? zone : null
        }
    }
    Item {
        id: all
        anchors.fill: parent
    }
    Item {
        id: zone
        x: dock.x
        width: dock.width
        height: Config.dockSize + 60
        anchors.bottom: parent.bottom
    }

    Item {
        id: trigger
        anchors.bottom: parent.bottom
        width: parent.width
        height: 2
    }
    HoverHandler {
        id: rests
        onHoveredChanged: {
            if (rests.hovered) {
                leave.stop();
                root.hovered = true;
            } else {
                // It was pulled out of the window: that is up and away.
                if (root.carried) {
                    root.carried.y = -1;
                    root.carriedChanged();
                    root.drop();
                }
                leave.restart();
            }
        }
    }
    Timer {
        id: leave
        interval: Config.hideDelay * 1000
        onTriggered: root.hovered = false
    }

    Item {
        id: dock
        visible: root.items.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.open ? parent.height - height - Config.pieceGap : parent.height + 4
        width: parts.width
        height: Config.dockSize + 12
        Behavior on y {
            NumberAnimation {
                duration: root.open ? Motion.slow1 : Motion.moderate2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.open ? Motion.enter : Motion.exit
            }
        }
        Row {
            id: parts
            height: parent.height
            spacing: Config.pieceGap
            Repeater {
                model: [root.items.slice(0, root.pinned.length), root.items.slice(root.pinned.length)].filter(l => l.length)
                Item {
                    id: part
                    required property var modelData
                    required property int index
                    readonly property bool first: index === 0
                    readonly property bool last: x + width >= parts.width - 1
                    width: row.width + 24
                    height: dock.height
                    Piece {
                        anchors.fill: parent
                        before: part.first ? 0 : Theme.tanChosen
                        after: part.last ? 0 : Theme.tanChosen
                        radiusBefore: part.first ? Theme.radiusPiece : Theme.radiusCut
                        radiusAfter: part.last ? Theme.radiusPiece : Theme.radiusCut
                        color: Colors.glass
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.RightButton
                        onClicked: m => {
                            ShellState.dockItem = null;
                            ShellState.open("dock", root.screen, Qt.rect(mapToItem(null, m.x, 0).x, root.menuY, 1, 1));
                        }
                    }
                    Row {
                        id: row
                        anchors.centerIn: parent
                        spacing: Theme.mini
                        Repeater {
                            model: part.modelData
                            DockApp {}
                        }
                    }
                }
            }
        }
    }
    // Where the dragged one goes, and its icon at the pointer.
    Rectangle {
        visible: root.carried !== null && root.place >= 0
        x: dock.x + 12 + root.place * (Config.dockSize + 8 + Theme.mini) - Theme.mini / 2 - width / 2
        y: dock.y + 8
        width: 3
        height: dock.height - 16
        radius: 1.5
        color: Colors.accent
    }
    AppIcon {
        visible: root.carried !== null
        x: (root.carried?.x ?? 0) - width / 2
        y: Math.max(0, (root.carried?.y ?? 0) - height / 2)
        size: Math.round(Config.dockSize * 0.68)
        opacity: root.place < 0 ? 0.5 : 1
        source: root.carried ? Quickshell.iconPath(root.carried.icon, true) : ""
    }
    // The name of the app under the pointer.
    Piece {
        readonly property var cell: root.over
        visible: cell !== null && root.open && root.carried === null && ShellState.panel !== "dock"
        width: name.implicitWidth + 24
        height: 28
        radius: Theme.radiusRow
        x: cell ? Math.max(8, Math.min(parent.width - width - 8, cell.mapToItem(null, cell.width / 2, 0).x - width / 2)) : 0
        y: dock.y - height - Config.pieceGap
        before: Theme.tanChosen
        color: Colors.glass
        Label {
            id: name
            anchors.centerIn: parent
            text: root.over?.name ?? ""
            color: Colors.glassInk
        }
    }
}
