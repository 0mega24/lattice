pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components
import "../components/icons.js" as Icons

// The second button on a shortcut of the desktop: its name, its icon, and away with it.
MenuSheet {
    id: root
    // Kept: the one it was opened for.
    property string open
    Component.onCompleted: open = ShellState.shortcut
    readonly property var hit: Shortcuts.list.find(s => s.open === open) ?? null
    readonly property bool can: !Config.fixed.includes("shortcuts")
    // The field that shows: name, icon or none.
    property string asks: ""
    function ask(what) {
        asks = asks === what ? "" : what;
        choose(null);
        if (asks === "name") {
            name.text = hit.name;
            name.focusInput();
            name.input.selectAll();
        } else if (asks === "icon") {
            icon.text = "";
            icon.focusInput();
        } else
            parent.forceActiveFocus();
    }
    function use(set) {
        Shortcuts.change(open, set);
        ShellState.close();
    }
    // Icons that fit the words: a file or one of the theme by its name, those of the shell, and those of apps.
    readonly property var icons: {
        const words = icon.text.trim(), low = words.toLowerCase(), path = words.replace(/^~/, Quickshell.env("HOME"));
        if (!words)
            return ["folder", "file", "image", "music", "video", "terminal", "globe", "coffee", "monitor", "camera", "calendar", "settings"];
        const themed = [path, low].filter(n => Quickshell.iconPath(n, true) !== "" || /^\/.*\.(png|svg|jpe?g|webp)$/.test(n));
        const apps = DesktopEntries.applications.values.filter(a => `${a.name} ${a.id}`.toLowerCase().includes(low)).map(a => a.icon).filter(n => n && Quickshell.iconPath(n, true) !== "");
        return [...new Set(themed.concat(Object.keys(Icons.icons).filter(n => n.includes(low)).sort((a, b) => b.startsWith(low) - a.startsWith(low) || a.length - b.length), apps))].slice(0, 12);
    }
    Column {
        width: parent.width
        spacing: 2
        RibbonRow {
            panel: root
            key: "o"
            icon: "arrow-right"
            words: Tr.t("shot.open")
            about: root.hit?.name ?? ""
            onUsed: {
                ShellState.close();
                root.hit?.run();
            }
        }
        RibbonRow {
            panel: root
            enabled: root.can
            key: "r"
            icon: "pencil"
            words: Tr.t("shortcut.rename")
            live: root.asks === "name"
            onUsed: root.ask("name")
        }
        RibbonField {
            id: name
            panel: root
            visible: root.asks === "name"
            placeholder: Tr.t("shortcut.name")
            onAccepted: root.use({
                name: text.trim()
            })
        }
        RibbonRow {
            panel: root
            enabled: root.can
            key: "i"
            icon: "image"
            words: Tr.t("shortcut.icon")
            live: root.asks === "icon"
            onUsed: root.ask("icon")
        }
        RibbonField {
            id: icon
            panel: root
            visible: root.asks === "icon"
            placeholder: Tr.t("shortcut.iconFind")
            onAccepted: root.use({
                icon: text.trim() ? root.icons[0] ?? root.hit?.icon : ""
            })
        }
        Grid {
            visible: root.asks === "icon"
            columns: 6
            topPadding: 4
            Repeater {
                model: root.asks === "icon" ? root.icons : []
                Rectangle {
                    id: one
                    required property string modelData
                    width: Math.floor(root.rows.width / 6)
                    height: root.rowTall + 4
                    radius: Theme.radiusBar
                    color: Colors.alpha(Colors.accent, over.containsMouse ? 0.16 : 0)
                    readonly property bool own: Icons.has(modelData)
                    Icon {
                        anchors.centerIn: parent
                        visible: one.own
                        name: one.own ? one.modelData : ""
                        size: 20
                        color: Colors.glassBright
                    }
                    AppIcon {
                        anchors.centerIn: parent
                        visible: !one.own
                        size: 26
                        source: one.own ? "" : one.modelData[0] === "/" ? "file://" + one.modelData : Quickshell.iconPath(one.modelData, true)
                    }
                    MouseArea {
                        id: over
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.use({
                            icon: one.modelData
                        })
                    }
                }
            }
        }
        RibbonRow {
            panel: root
            enabled: root.can
            key: "x"
            icon: "trash"
            words: Tr.t("shortcut.remove")
            onUsed: {
                Shortcuts.remove(root.open);
                ShellState.close();
            }
        }
        RibbonRow {
            panel: root
            enabled: root.can
            key: "a"
            icon: "plus"
            words: Tr.t("menu.shortcut")
            onUsed: ShellState.pick("desktop")
        }
    }
}
