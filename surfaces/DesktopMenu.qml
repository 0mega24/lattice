pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services

// Right-click on an empty desktop: most of the shell, one key away, in the rows of the ribbon.
MenuSheet {
    id: root
    function settings(section) {
        ShellState.settingsTab = section;
        ShellState.go("settings");
    }

    Column {
        width: parent.width
        spacing: 2
        RibbonRow {
            panel: root
            // The bar has a button for it.
            visible: !ShellState.inBar("mark")
            key: "d"
            icon: "search"
            words: Tr.t("menu.launcher")
            onUsed: ShellState.go("launcher")
        }
        RibbonRow {
            panel: root
            key: "t"
            icon: "terminal"
            words: Tr.t("menu.terminal")
            onUsed: {
                ShellState.close();
                Quickshell.execDetached([Config.terminal]);
            }
        }
        Item {
            width: 1
            height: 10
        }
        RibbonRow {
            panel: root
            key: "w"
            icon: "image"
            words: Tr.t("menu.wallpaper")
            onUsed: ShellState.open("wallpapers")
        }
        RibbonRow {
            panel: root
            key: "e"
            icon: "grid"
            words: Tr.t("menu.widgets")
            onUsed: ShellState.open("widgets")
        }
        RibbonRow {
            panel: root
            key: "h"
            icon: "plus"
            words: Tr.t("menu.shortcut")
            enabled: !Config.fixed.includes("shortcuts")
            onUsed: ShellState.pick("desktop")
        }
        RibbonRow {
            panel: root
            key: "c"
            icon: "camera"
            words: Tr.t("menu.screenshot")
            // After the menu has gone, so it is not in the frozen frame.
            onUsed: {
                ShellState.close();
                Quickshell.execDetached(["sh", "-c", 'sleep 0.25; exec "$1" screenshot region', "sh", Config.ctl]);
            }
        }
        Item {
            width: 1
            height: 10
        }
        RibbonRow {
            panel: root
            key: "s"
            icon: "settings"
            words: Tr.t("switch.settings")
            onUsed: root.settings(0)
        }
        RibbonRow {
            panel: root
            key: "p"
            icon: "monitor"
            words: Tr.t("menu.displays")
            onUsed: root.settings(2)
        }
        RibbonRow {
            panel: root
            key: "n"
            icon: "moon"
            words: Tr.t("switch.night")
            about: Extras.hasWlsunset ? Config.nightLight ? Tr.t("state.on") : Tr.t("state.off") : Tr.t("state.needs", {
                name: "wlsunset"
            })
            tone: Config.nightLight ? Colors.accent : Colors.glassBright
            enabled: Extras.hasWlsunset
            onUsed: Config.nightLight = !Config.nightLight
        }
        RibbonRow {
            panel: root
            key: "a"
            icon: "coffee"
            words: Tr.t("switch.awake")
            about: ShellState.caffeine ? Tr.t("state.on") : Tr.t("state.off")
            tone: ShellState.caffeine ? Colors.accent : Colors.glassBright
            onUsed: ShellState.caffeine = !ShellState.caffeine
        }
        RibbonRow {
            panel: root
            key: "L"
            icon: "lock"
            words: Tr.t("switch.lock")
            onUsed: {
                ShellState.close();
                Session.lock();
            }
        }
    }
}
