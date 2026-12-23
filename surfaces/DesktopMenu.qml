pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// Right-click on an empty desktop: most of the shell, one key away.
Item {
    id: root
    implicitWidth: Math.round(300 * Config.panelScale)
    implicitHeight: panel.implicitHeight
    readonly property string latticectl: Qt.resolvedUrl("../bin/latticectl").toString().replace("file://", "")

    function handleKey(event) {
        return panel.handleKey(event);
    }
    function settings(section) {
        ShellState.settingsTab = section;
        ShellState.go("settings");
    }

    Panel {
        id: panel
        width: root.width
        crumb: "desktop"
        title: Shale.desktopsFor(ShellState.screen?.name ?? "").find(d => d.letter === d.letter.toLowerCase())?.name ?? ""
        shortcut: "right click"
        keys: [["↑↓", "move"], ["esc", "close"]]

        Entry {
            key: "d"
            icon: "search"
            label: "Launch"
            value: "super d"
            onActivated: ShellState.go("launcher")
        }
        Entry {
            key: "t"
            icon: "terminal"
            label: "Terminal"
            onActivated: {
                ShellState.close();
                Quickshell.execDetached([Config.terminal]);
            }
        }
        Heading {
            text: "this desktop"
        }
        Entry {
            key: "w"
            icon: "image"
            label: "Wallpapers"
            onActivated: ShellState.open("wallpapers")
        }
        Entry {
            key: "e"
            icon: "grid"
            label: "Edit widgets"
            onActivated: ShellState.open("widgets")
        }
        Entry {
            key: "c"
            icon: "camera"
            label: "Screenshot"
            // After the menu has gone, so it is not in the frozen frame.
            onActivated: {
                ShellState.close();
                Quickshell.execDetached(["sh", "-c", 'sleep 0.25; exec "$1" screenshot region', "sh", root.latticectl]);
            }
        }
        Heading {
            text: "shell"
        }
        Entry {
            key: "s"
            icon: "settings"
            label: "Settings"
            onActivated: root.settings(0)
        }
        Entry {
            key: "p"
            icon: "monitor"
            label: "Displays"
            onActivated: root.settings(2)
        }
        Entry {
            key: "n"
            icon: "moon"
            label: "Night light"
            chip: Config.nightLight ? 1 : 0
            enabled: Extras.hasWlsunset
            onActivated: Config.nightLight = !Config.nightLight
        }
        Entry {
            key: "a"
            icon: "coffee"
            label: "Keep awake"
            chip: ShellState.caffeine ? 1 : 0
            onActivated: ShellState.caffeine = !ShellState.caffeine
        }
        Entry {
            key: "L"
            icon: "lock"
            label: "Lock"
            onActivated: {
                ShellState.close();
                Session.lock();
            }
        }
    }

    component Heading: Label {
        leftPadding: Theme.gap + 2
        topPadding: Theme.gap
        bottomPadding: Theme.mini
        text: ""
        mono: true
        font.pixelSize: Theme.textHint
        color: Colors.faint
    }
}
