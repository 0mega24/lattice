pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.config
import qs.services
import qs.theme
import qs.components

// The programs in the background. A press does what the program wants, the second button or `x` opens its menu in the place of the list.
Column {
    id: root
    property var panel
    spacing: 2
    // The program whose menu shows, and the way into its submenus.
    readonly property var item: ShellState.trayItem
    property var path: []
    // Only the menu of that program: there is no list to go back to.
    property bool alone: false
    function back() {
        if (path.length > 0)
            path = path.slice(0, -1);
        else if (!alone)
            ShellState.trayItem = null;
    }
    onItemChanged: path = []
    Component.onDestruction: ShellState.trayItem = null
    readonly property var menu: path.length > 0 ? path[path.length - 1] : item?.menu ?? null
    QsMenuOpener {
        id: opener
        menu: root.menu
    }
    Repeater {
        model: root.item ? [] : SystemTray.items.values
        RibbonRow {
            required property var modelData
            required property int index
            panel: root.panel
            height: Math.round(1.2 * root.panel.rowTall)
            key: index < 9 ? String(index + 1) : ""
            picture: Spaces.themed(modelData.icon)
            icon: "app-window"
            words: modelData.tooltipTitle || modelData.title || modelData.id
            about: modelData.tooltipDescription.replace(/<[^>]*>/g, "") || (modelData.onlyMenu ? Tr.t("tray.menu") : "")
            onUsed: {
                if (modelData.onlyMenu)
                    ShellState.trayItem = modelData;
                else {
                    modelData.activate();
                    ShellState.close();
                }
            }
            // `x` too.
            readonly property bool opens: modelData.hasMenu
            function dismiss() {
                if (modelData.hasMenu)
                    ShellState.trayItem = modelData;
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: parent.dismiss()
            }
        }
    }
    RibbonRow {
        panel: root.panel
        visible: root.item !== null
        told: root.alone && root.path.length === 0
        icon: told ? "" : "chevron-left"
        picture: told ? Spaces.themed(root.item?.icon ?? "") : ""
        strong: true
        words: root.path.length > 0 ? root.menu?.text ?? "" : root.item?.tooltipTitle || root.item?.title || Tr.t("tray.Menu")
        onUsed: root.back()
    }
    Repeater {
        model: root.item ? opener.children : []
        RibbonRow {
            id: entry
            required property var modelData
            panel: root.panel
            height: modelData.isSeparator ? 10 : root.panel.rowTall
            enabled: modelData.enabled && !modelData.isSeparator
            opacity: modelData.isSeparator ? 0 : enabled ? 1 : 0.55
            picture: Spaces.themed(modelData.icon)
            icon: modelData.buttonType !== QsMenuButtonType.None && modelData.checkState === Qt.Checked ? "check" : modelData.hasChildren ? "chevron-right" : ""
            words: modelData.text.replace(/_(?!_)/g, "")
            onUsed: {
                if (modelData.hasChildren)
                    root.path = root.path.concat([modelData]);
                else {
                    modelData.triggered();
                    ShellState.close();
                }
            }
        }
    }
}
