import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// An app in the dock: a press goes to its window or starts it, a drag puts it elsewhere or, up and away, unpins it. A slanted slice lies behind the one that has the keys, a mark below
// each that runs.
Item {
    id: root
    required property var modelData
    readonly property var entry: modelData.entry
    readonly property var toplevel: modelData.toplevel
    readonly property string name: entry?.name ?? (toplevel?.appId || toplevel?.title || "")
    readonly property bool chosen: toplevel?.activated ?? false
    readonly property var dock: QsWindow.window
    width: Config.dockSize + 8
    height: Config.dockSize
    Piece {
        anchors.fill: parent
        before: Theme.tanChosen
        radius: Theme.radiusRow
        color: root.chosen ? Colors.glassChosen : Colors.alpha(Colors.glassInk, hand.containsMouse ? 0.12 : 0)
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
    AppIcon {
        anchors.centerIn: parent
        opacity: root.entry && root.dock?.carried?.id === root.entry.id ? 0.35 : 1
        size: Math.round(Config.dockSize * 0.68)
        source: Quickshell.iconPath(root.entry?.icon ?? "", true)
    }
    Rectangle {
        visible: root.toplevel !== null && !root.chosen
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -3
        width: 14
        height: 3
        radius: 1.5
        color: Colors.glassBright
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: if (root.dock && containsMouse)
            root.dock.over = root
        else if (root.dock?.over === root)
            root.dock.over = null
        property point from
        property bool moved: false
        onPressed: m => {
            from = Qt.point(m.x, m.y);
            moved = false;
        }
        onPositionChanged: m => {
            if (!(pressedButtons & Qt.LeftButton) || !root.entry || DockApps.fixed)
                return;
            moved = moved || Math.hypot(m.x - from.x, m.y - from.y) > 10;
            if (moved && pressed)
                root.dock.carry(root, m.x, m.y);
        }
        onReleased: if (root.dock?.carried)
            root.dock.drop()
        onCanceled: if (root.dock)
            root.dock.carried = null
        onClicked: m => {
            // The end of a drag is not a press.
            if (moved)
                return;
            if (m.button === Qt.RightButton) {
                const screen = root.dock.screen, at = root.mapToItem(null, 0, 0);
                ShellState.dockItem = root.modelData;
                ShellState.open("dock", screen, Qt.rect(at.x, root.dock.menuY, root.width, 1));
            } else if (root.toplevel)
                root.toplevel.activate();
            else if (root.entry) {
                Store.recordLaunch(root.entry.id);
                root.entry.execute();
            }
        }
    }
    Component.onDestruction: if (dock?.over === root)
        dock.over = null
}
