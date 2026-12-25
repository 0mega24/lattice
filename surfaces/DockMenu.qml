pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// The second button on an app of the dock: what it can start, whether it stays in the dock, and closing it.
MenuSheet {
    id: root
    readonly property var entry: ShellState.dockItem?.entry ?? null
    readonly property var windows: ToplevelManager.toplevels.values.filter(t => entry ? Spaces.entryOf(t.appId)?.id === entry.id : ShellState.dockItem !== null && t === ShellState.dockItem.toplevel)
    readonly property bool pinned: entry !== null && DockApps.has(entry.id)
    Column {
        width: parent.width
        spacing: 2
        RibbonRow {
            panel: root
            told: true
            visible: ShellState.dockItem !== null
            picture: Quickshell.iconPath(root.entry?.icon ?? "", true)
            words: root.entry?.name ?? (ShellState.dockItem?.toplevel?.appId || ShellState.dockItem?.toplevel?.title || "")
            strong: true
        }
        RibbonRow {
            panel: root
            // Many programs bring one of their own.
            visible: root.entry !== null && !root.entry.actions.some(a => /^new-?window$/i.test(a.id))
            key: "n"
            icon: "plus"
            words: Tr.t("dock.new")
            onUsed: {
                ShellState.close();
                Store.recordLaunch(root.entry.id);
                root.entry.execute();
            }
        }
        Repeater {
            model: root.entry?.actions ?? []
            RibbonRow {
                required property var modelData
                panel: root
                words: modelData.name
                onUsed: {
                    ShellState.close();
                    modelData.execute();
                }
            }
        }
        RibbonRow {
            panel: root
            visible: root.entry !== null
            enabled: !DockApps.fixed
            key: "p"
            icon: root.pinned ? "pin-off" : "pin"
            words: root.pinned ? Tr.t("dock.unpin") : Tr.t("dock.pin")
            onUsed: {
                DockApps.toggle(root.entry.id);
                ShellState.close();
            }
        }
        RibbonRow {
            panel: root
            visible: root.windows.length > 0
            key: "x"
            icon: "x"
            words: root.windows.length > 1 ? Tr.t("dock.closeAll", {
                n: root.windows.length
            }) : Tr.t("dock.close")
            onUsed: {
                const all = [...root.windows];
                ShellState.close();
                all.forEach(w => w.close());
            }
        }
        Item {
            width: 1
            height: 10
            visible: ShellState.dockItem !== null
        }
        RibbonRow {
            panel: root
            enabled: !DockApps.fixed
            key: "a"
            icon: "plus"
            words: Tr.t("dock.add")
            onUsed: ShellState.pick("dock")
        }
        RibbonRow {
            panel: root
            key: "s"
            icon: "settings"
            words: Tr.t("dock.settings")
            onUsed: {
                ShellState.settingsTab = 1;
                ShellState.go("settings");
            }
        }
    }
}
