pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// Right-click on an empty desktop: most of the shell, one key away, in the rows of the ribbon.
Item {
    id: root
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int rowTall: Math.round(Config.controlsHeight * Config.textScale) - 2
    implicitWidth: Math.round(280 * Config.textScale)
    implicitHeight: rows.implicitHeight + 16

    // The row the keys are for.
    property var chosen: null
    function choose(row) {
        chosen = row;
    }
    function handleKey(event) {
        const k = event.key, all = rows.children.filter(r => r.visible && r.enabled && typeof r.activate === "function");
        const up = k === Qt.Key_Up || k === Qt.Key_Backtab, down = k === Qt.Key_Down || k === Qt.Key_Tab;
        if (up || down) {
            const at = all.indexOf(chosen);
            chosen = all[at < 0 ? up ? all.length - 1 : 0 : (at + (up ? -1 : 1) + all.length) % all.length];
        } else if (chosen && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)) {
            chosen.activate();
        } else {
            const text = event.modifiers & (Qt.ControlModifier | Qt.AltModifier) ? "" : event.text;
            const hit = text && (all.find(r => r.key === text) ?? all.find(r => r.key.toLowerCase() === text.toLowerCase()));
            if (!hit)
                return false;
            hit.activate();
        }
        return true;
    }
    function settings(section) {
        ShellState.settingsTab = section;
        ShellState.go("settings");
    }

    Column {
        id: rows
        x: 10
        y: 8
        width: parent.width - 20
        Label {
            x: 14
            height: root.rowTall
            text: Shale.desktopsFor(ShellState.screen?.name ?? "").find(d => d.letter === d.letter.toLowerCase())?.name || Tr.t("menu.title")
            weight: Font.Bold
            font.pixelSize: root.letters
            color: Colors.glassInk
        }
        RibbonRow {
            panel: root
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
