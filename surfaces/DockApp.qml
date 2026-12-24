import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// An app in the dock: a press goes to its window or starts it. A slanted slice lies behind the one that has the keys, a mark below
// each that runs.
Item {
    id: root
    required property var modelData
    readonly property var entry: modelData.entry
    readonly property var toplevel: modelData.toplevel
    readonly property string name: entry?.name ?? toplevel?.title ?? ""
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
        visible: source !== ""
        size: Math.round(Config.dockSize * 0.68)
        source: Quickshell.iconPath(root.entry?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
    }
    // The icon theme has none for it.
    Icon {
        anchors.centerIn: parent
        visible: Quickshell.iconPath(root.entry?.icon ?? "", true) === "" && Quickshell.iconPath("application-x-executable", true) === ""
        name: "app-window"
        size: Math.round(Config.dockSize * 0.5)
        color: Colors.glassBright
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
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: if (containsMouse)
            root.dock.over = root;
        else if (root.dock.over === root)
            root.dock.over = null
        onClicked: {
            if (root.toplevel)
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
