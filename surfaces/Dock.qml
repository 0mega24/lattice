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
    required property var screen
    property bool hovered: false
    readonly property bool open: hovered || ShellState.panel === "dock" && ShellState.sameScreen(ShellState.screen, screen)
    property var over: null

    // The pinned ones in their order, then the most launched, Config.dockApps in all.
    readonly property var pinned: {
        DesktopEntries.applications.values.length; // read again when the list of apps is there
        const own = Config.dockPinned, often = Config.dockFrequent ? Object.entries(Store.launchCounts).sort((a, b) => b[1] - a[1]).map(e => e[0]).filter(id => !own.includes(id)) : [];
        const find = ids => ids.map(id => DesktopEntries.byId(id)).filter(e => e);
        return find(own).concat(find(often).filter(e => !e.noDisplay).slice(0, Math.max(0, Config.dockApps - own.length)));
    }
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

    visible: Config.dock
    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: Config.dockSize + 60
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
            item: root.open ? zone : null
        }
    }
    Item {
        id: zone
        x: dock.x
        width: dock.width
        height: parent.height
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
    // The name of the app under the pointer.
    Piece {
        readonly property var cell: root.over
        visible: cell !== null && root.open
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
