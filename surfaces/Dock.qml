pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// Auto-hiding dock on the bottom edge: the most launched apps, then running
// apps that are not among them. Rest the pointer on the edge to show it.
// Off by default (Config.dock).
PanelWindow {
    id: root
    required property var screen
    property bool open: false

    // Most launched first; at most Config.dockApps of them.
    readonly property var pinned: {
        DesktopEntries.applications.values.length; // read again when the list of apps is there
        return Object.entries(Store.launchCounts).sort((a, b) => b[1] - a[1]).map(e => DesktopEntries.byId(e[0])).filter(e => e && !e.noDisplay).slice(0, Config.dockApps);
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
    implicitHeight: Config.dockSize + 32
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
        onHoveredChanged: {
            if (hovered) {
                leave.stop();
                root.open = true;
            } else {
                leave.restart();
            }
        }
    }
    Timer {
        id: leave
        interval: Config.hideDelay * 1000
        onTriggered: root.open = false
    }

    Piece {
        id: dock
        visible: root.items.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.open ? parent.height - height - Config.pieceGap : parent.height + 4
        width: row.implicitWidth + 12
        height: Config.dockSize + 12
        color: Colors.glass
        Behavior on y {
            NumberAnimation {
                duration: root.open ? Motion.slow1 : Motion.moderate2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.open ? Motion.enter : Motion.exit
            }
        }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: Theme.mini
            Repeater {
                model: root.items
                Item {
                    id: cell
                    required property var modelData
                    width: Config.dockSize
                    height: Config.dockSize
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusBar
                        color: Colors.alpha(Colors.accent, cellMouse.containsMouse ? 0.16 : 0)
                    }
                    AppIcon {
                        anchors.centerIn: parent
                        size: Math.round(Config.dockSize * 0.68)
                        source: Quickshell.iconPath(cell.modelData.entry?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                    }
                    Rectangle {
                        visible: cell.modelData.toplevel !== null
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: cell.modelData.toplevel?.activated ? 14 : 5
                        height: 3
                        radius: 2
                        color: Colors.glassBright
                    }
                    MouseArea {
                        id: cellMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (cell.modelData.toplevel)
                                cell.modelData.toplevel.activate();
                            else if (cell.modelData.entry) {
                                Store.recordLaunch(cell.modelData.entry.id);
                                cell.modelData.entry.execute();
                            }
                        }
                    }
                }
            }
        }
    }
}
