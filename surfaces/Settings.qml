pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// One settings window: a section rail on the left, the section on the right,
// and / searches the rows of every section. Displays is a section here, never
// a second window. Digits or Tab pick a section; inside it the Panel keys work
// (row keys, arrows, h l, space). Each section's rows are plain Entries, so
// search finds them without a separate index.
Item {
    id: root
    readonly property var sections: [["General", "grid"], ["Appearance", "image"], ["Displays", "monitor"], ["Bar", "maximize"], ["Keys", "keyboard"], ["Lock", "lock"]]
    readonly property var sectionItems: [general, appearance, displays, bar, keys, lock]
    readonly property int section: Math.max(0, Math.min(sections.length - 1, ShellState.settingsTab))
    readonly property bool searching: search.text.trim() !== ""
    property var results: []

    implicitWidth: 920
    implicitHeight: 620

    function setSection(i) {
        ShellState.settingsTab = (i + sections.length) % sections.length;
        panel.setFocus(-1);
        scroller.contentY = 0;
    }
    // Every row of every section, found the way Panel finds them, but hidden
    // sections included.
    function findRows() {
        const found = [];
        function walk(item, i) {
            for (const child of item.children) {
                if (typeof child.activate === "function" && child.key !== undefined) {
                    if (child.label)
                        found.push({
                            section: i,
                            label: child.label,
                            item: child
                        });
                } else
                    walk(child, i);
            }
        }
        sectionItems.forEach((s, i) => walk(s, i));
        return found;
    }
    function runSearch() {
        const term = search.text.trim().replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
        // Word starts only: "lock" finds "Lock after", not "24-hour clock".
        const re = new RegExp("\\b" + term, "i");
        results = term ? findRows().filter(r => re.test(r.label + " " + sections[r.section][0])).slice(0, 12) : [];
        panel.setFocus(results.length ? 0 : -1);
    }
    function jump(r) {
        if (!r)
            return;
        search.text = "";
        root.forceActiveFocus();
        setSection(r.section);
        Qt.callLater(() => panel.setFocus(panel.targets().indexOf(r.item)));
    }
    function handleKey(event) {
        const k = event.key;
        if (search.input.activeFocus) {
            if (k === Qt.Key_Down || k === Qt.Key_Up)
                return panel.handleKey(event);
            // An empty field must not go back (close) on Backspace.
            return k === Qt.Key_Backspace;
        }
        const plain = !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier));
        if (event.text === "/") {
            search.focusInput();
            return true;
        }
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            setSection(section + (k === Qt.Key_Tab ? 1 : -1));
            return true;
        }
        if (plain && k >= Qt.Key_1 && k < Qt.Key_1 + sections.length) {
            setSection(k - Qt.Key_1);
            return true;
        }
        if (section === 2 && displays.handleKey(event))
            return true;
        if (section === 3 && bar.handleKey(event))
            return true;
        return panel.handleKey(event);
    }

    // Keeps the focused row in view.
    Connections {
        target: panel
        function onFocusIndexChanged() {
            const t = panel.targets()[panel.focusIndex];
            if (!t || root.searching)
                return;
            const y = t.mapToItem(scroller.contentItem, 0, 0).y;
            if (y < scroller.contentY)
                scroller.contentY = Math.max(0, y - Theme.gap);
            else if (y + t.height > scroller.contentY + scroller.height)
                scroller.contentY = Math.min(scroller.contentHeight - scroller.height, y + t.height - scroller.height + Theme.gap);
        }
    }

    component Heading: Label {
        Layout.fillWidth: true
        Layout.topMargin: Theme.gap
        Layout.leftMargin: Theme.gap + 2
        Layout.bottomMargin: Theme.mini
        mono: true
        font.pixelSize: Theme.textHint
        color: Colors.faint
    }
    component Section: ColumnLayout {
        required property int index
        width: scroller.width
        visible: !root.searching && root.section === index
        spacing: Theme.mini
    }
    // A value stepped by its key (wrapping) and by h l.
    component Level: Meter {
        implicitWidth: 120
        steps: 10
    }

    Panel {
        id: panel
        width: root.width
        crumb: "settings"
        title: root.searching ? "search" : root.sections[root.section][0].toLowerCase()
        shortcut: "super alt v"
        keys: root.searching ? [["↑↓", "move"], ["↵", "go"], ["esc", "clear"]] : [["1-6", "section"], ["↑↓", "move"], ["h l", "change"], ["space", "toggle"]].concat(root.section === 2 ? displays.keys : root.section === 3 ? [["⇧ j k", "reorder"], ["⇧ h l", "side"]] : []).concat([["/", "search"]])

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 620 - 44 - 2 - 36 - 2 * Theme.gap
            spacing: 0

            // Section rail.
            ColumnLayout {
                Layout.preferredWidth: 200
                Layout.maximumWidth: 200
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.rightMargin: Theme.gap
                spacing: Theme.mini
                Field {
                    id: search
                    Layout.fillWidth: true
                    Layout.bottomMargin: Theme.gap
                    implicitHeight: 34
                    prompt: "/"
                    placeholder: "search settings"
                    onTextChanged: root.runSearch()
                    onAccepted: root.jump(root.results[Math.max(0, panel.focusIndex)])
                    Keys.onEscapePressed: {
                        text = "";
                        root.forceActiveFocus();
                    }
                }
                Repeater {
                    model: root.sections
                    Rectangle {
                        id: railRow
                        required property var modelData
                        required property int index
                        readonly property bool current: !root.searching && root.section === index
                        Layout.fillWidth: true
                        implicitHeight: Theme.rowHeight
                        radius: Theme.radiusRow
                        color: current ? Colors.selected : railMouse.containsMouse ? Colors.layer2 : "transparent"
                        Behavior on color {
                            ColorAnimation {
                                duration: Motion.fast1
                            }
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.gap + 2
                            anchors.rightMargin: Theme.gap + 2
                            spacing: 10
                            KeyChip {
                                key: String(railRow.index + 1)
                                active: railRow.current
                            }
                            Icon {
                                name: railRow.modelData[1]
                                color: railRow.current ? Colors.accent : Colors.dim
                            }
                            Label {
                                Layout.fillWidth: true
                                text: railRow.modelData[0]
                                color: railRow.current ? Colors.ink : Colors.dim
                            }
                        }
                        MouseArea {
                            id: railMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setSection(railRow.index)
                        }
                    }
                }
                Item {
                    Layout.fillHeight: true
                }
            }
            Rectangle {
                Layout.fillHeight: true
                implicitWidth: 1
                color: Colors.rule
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: Theme.gap

                // Search results: every matching row, with its section.
                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    visible: root.searching
                    spacing: Theme.mini
                    Repeater {
                        model: root.results
                        Entry {
                            required property var modelData
                            key: ""
                            icon: modelData.item.icon
                            label: modelData.label
                            value: root.sections[modelData.section][0].toLowerCase()
                            onActivated: root.jump(modelData)
                        }
                    }
                    Label {
                        Layout.leftMargin: Theme.gap + 2
                        visible: root.results.length === 0
                        text: "no setting matches"
                        mono: true
                        color: Colors.faint
                    }
                }

                Flickable {
                    id: scroller
                    anchors.fill: parent
                    visible: !root.searching
                    clip: true
                    contentWidth: width
                    contentHeight: (root.sectionItems[root.section]?.implicitHeight ?? 0) + Theme.gap
                    boundsBehavior: Flickable.StopAtBounds

                    Section {
                        id: general
                        index: 0
                        Heading {
                            text: "time and screen"
                        }
                        Entry {
                            key: "c"
                            icon: "command"
                            label: "24-hour clock"
                            chip: Config.use24Hour ? 1 : 0
                            onActivated: Config.use24Hour = !Config.use24Hour
                        }
                        Entry {
                            key: "n"
                            icon: "moon"
                            label: "Night light"
                            value: Extras.hasWlsunset ? "" : "needs wlsunset"
                            chip: Config.nightLight ? 1 : 0
                            enabled: Extras.hasWlsunset
                            onActivated: Config.nightLight = !Config.nightLight
                        }
                        Entry {
                            key: "t"
                            icon: "sun"
                            label: "Night light warmth"
                            value: Config.nightLightTemp + " K"
                            valueReserve: "5500 K"
                            visible: Config.nightLight && Extras.hasWlsunset
                            // 2500 K is very warm, 5500 K barely warm.
                            onActivated: Config.nightLightTemp = Config.nightLightTemp >= 5500 ? 2500 : Config.nightLightTemp + 500
                            onAdjusted: d => Config.nightLightTemp = Math.max(2500, Math.min(5500, Config.nightLightTemp + 100 * d))
                        }
                        Entry {
                            key: "a"
                            icon: "coffee"
                            label: "Keep awake"
                            chip: ShellState.caffeine ? 1 : 0
                            onActivated: ShellState.caffeine = !ShellState.caffeine
                        }
                        Entry {
                            key: "d"
                            icon: "bell-off"
                            label: "Do not disturb"
                            chip: Config.doNotDisturb ? 1 : 0
                            onActivated: Config.doNotDisturb = !Config.doNotDisturb
                        }
                        Entry {
                            key: "i"
                            icon: "keyboard"
                            label: "On-screen keyboard"
                            value: Extras.hasWtype ? "" : "needs wtype"
                            chip: Extras.keyboard ? 1 : 0
                            enabled: Extras.hasWtype
                            onActivated: Extras.keyboard = !Extras.keyboard
                        }
                        Entry {
                            key: "x"
                            icon: "monitor"
                            label: "Turn screens off"
                            value: Extras.hasWlopm ? "" : "needs wlopm"
                            enabled: Extras.hasWlopm
                            onActivated: {
                                ShellState.close();
                                Extras.screenOff();
                            }
                        }
                        Heading {
                            text: "desktop widgets"
                        }
                        Entry {
                            key: "u"
                            icon: "sun"
                            label: "Weather units"
                            value: Config.weatherUnits
                            onActivated: Config.weatherUnits = Config.weatherUnits === "celsius" ? "fahrenheit" : "celsius"
                            onAdjusted: activated()
                        }
                        SettingField {
                            icon: "search"
                            label: "Weather place"
                            value: Config.weatherLocation
                            placeholder: "city · enter saves"
                            onSaved: t => Config.weatherLocation = t
                        }
                        SettingField {
                            icon: "clipboard"
                            label: "Notes file"
                            value: Config.notesFile
                            onSaved: t => Config.notesFile = t
                        }
                        SettingField {
                            icon: "terminal"
                            label: "Terminal"
                            value: Config.terminal
                            onSaved: t => Config.terminal = t
                        }
                    }

                    Section {
                        id: appearance
                        index: 1
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: Theme.gap + 2
                            Layout.rightMargin: Theme.gap + 2
                            Layout.topMargin: Theme.gap
                            spacing: 6
                            Label {
                                Layout.fillWidth: true
                                text: "theme · colours come from the wallpaper"
                                mono: true
                                font.pixelSize: Theme.textHint
                                color: Colors.faint
                            }
                            Repeater {
                                model: [Colors.ground, Colors.layer2, Colors.layer3, Colors.accent, Colors.red, Colors.green, Colors.yellow]
                                Rectangle {
                                    required property color modelData
                                    implicitWidth: 18
                                    implicitHeight: 18
                                    radius: Theme.radiusChip
                                    color: modelData
                                }
                            }
                        }
                        Entry {
                            key: "w"
                            icon: "image"
                            label: "Wallpaper"
                            value: Config.wallpaper.split("/").pop()
                            chevron: true
                            // A hand-off: settings closes, and closing the picker comes back here.
                            onActivated: {
                                ShellState.wallpapersFrom = "settings";
                                ShellState.close();
                                ShellState.wallpapers = true;
                            }
                        }
                        Entry {
                            key: "m"
                            icon: Config.mode === "dark" ? "moon" : "sun"
                            label: "Mode"
                            value: Config.mode
                            onActivated: Config.mode = Config.mode === "dark" ? "light" : "dark"
                            onAdjusted: activated()
                        }
                        SettingField {
                            icon: "grid"
                            label: "Wallpaper folder"
                            value: Config.wallpaperDirectory
                            onSaved: t => Config.wallpaperDirectory = t
                        }
                        Heading {
                            text: "surfaces"
                        }
                        Entry {
                            key: "p"
                            icon: "app-window"
                            label: "Panel opacity"
                            value: Math.round(Config.panelOpacity * 100) + " %"
                            valueReserve: "100 %"
                            // 30 % is the least that stays readable over a busy wallpaper.
                            onActivated: Config.panelOpacity = Config.panelOpacity >= 1 ? 0.3 : Math.min(1, Math.round((Config.panelOpacity + 0.1) * 10) / 10)
                            onAdjusted: d => Config.panelOpacity = Math.max(0.3, Math.min(1, Math.round((Config.panelOpacity + 0.05 * d) * 100) / 100))
                            Level {
                                value: (Config.panelOpacity - 0.3) / 0.7
                                onMoved: v => Config.panelOpacity = Math.round((0.3 + v * 0.7) * 100) / 100
                            }
                        }
                        Entry {
                            key: "b"
                            icon: "maximize"
                            label: "Bar opacity"
                            value: Math.round(Config.barOpacity * 100) + " %"
                            valueReserve: "100 %"
                            onActivated: Config.barOpacity = Config.barOpacity >= 1 ? 0 : Math.min(1, Math.round((Config.barOpacity + 0.1) * 10) / 10)
                            onAdjusted: d => Config.barOpacity = Math.max(0, Math.min(1, Math.round((Config.barOpacity + 0.05 * d) * 100) / 100))
                            Level {
                                value: Config.barOpacity
                                onMoved: v => Config.barOpacity = Math.round(v * 100) / 100
                            }
                        }
                        Entry {
                            readonly property var styles: ["auto", "float", "band"]
                            key: "y"
                            icon: "grid"
                            label: "Bar style"
                            value: Config.barStyle === "auto" ? "auto · band in monocle" : Config.barStyle === "float" ? "floating" : "band"
                            onActivated: adjusted(1)
                            onAdjusted: d => Config.barStyle = styles[(styles.indexOf(Config.barStyle) + d + styles.length) % styles.length]
                        }
                        Entry {
                            key: "r"
                            icon: "activity"
                            label: "Reduce motion"
                            chip: Config.reduceMotion ? 1 : 0
                            onActivated: Config.reduceMotion = !Config.reduceMotion
                        }
                        Heading {
                            text: "desktop"
                        }
                        Entry {
                            readonly property var modes: ["always", "desktop", "off"]
                            key: "d"
                            icon: "command"
                            label: "Desktop widgets"
                            value: Config.desktopWidgets === "desktop" ? "empty desktop only" : Config.desktopWidgets
                            onActivated: adjusted(1)
                            onAdjusted: d => Config.desktopWidgets = modes[(modes.indexOf(Config.desktopWidgets) + d + modes.length) % modes.length]
                        }
                        Entry {
                            key: "o"
                            icon: "app-window"
                            label: "Dock"
                            value: Config.dockApps + " apps"
                            chip: Config.dock ? 1 : 0
                            onActivated: Config.dock = !Config.dock
                            onAdjusted: d => Config.dockApps = Math.max(3, Math.min(16, Config.dockApps + d))
                        }
                        Entry {
                            key: "i"
                            icon: "music"
                            label: "Lyrics in the island"
                            chip: Config.lyrics ? 1 : 0
                            onActivated: Config.lyrics = !Config.lyrics
                        }
                    }

                    DisplaysSection {
                        id: displays
                        width: scroller.width
                        visible: !root.searching && root.section === 2
                    }

                    Section {
                        id: bar
                        index: 3
                        // shortcut: must follow Bar.modules by hand; add a name there and here.
                        readonly property var known: ["mark", "workspaces", "window", "privacy", "stats", "recording", "tray", "authix", "status", "notifications", "weather", "power"]
                        readonly property var hidden: known.filter(n => !(Config.bar.left ?? []).includes(n) && !(Config.bar.right ?? []).includes(n))
                        function setGroups(left, right, focusName) {
                            Config.bar = Object.assign({}, Config.bar, {
                                left,
                                right
                            });
                            Qt.callLater(() => panel.setFocus(panel.targets().findIndex(t => t.module === focusName)));
                        }
                        function toggle(group, name) {
                            const left = (Config.bar.left ?? []).filter(n => n !== name);
                            const right = (Config.bar.right ?? []).filter(n => n !== name);
                            if (group === "hidden")
                                right.push(name);
                            setGroups(left, right, name);
                        }
                        // Shift+J/K reorder the focused module, Shift+H/L move it to the left or right group.
                        function handleKey(event) {
                            const t = panel.targets()[panel.focusIndex];
                            if (!(event.modifiers & Qt.ShiftModifier) || !t?.module || t.group === "hidden")
                                return false;
                            const left = [...(Config.bar.left ?? [])], right = [...(Config.bar.right ?? [])];
                            const list = t.group === "left" ? left : right;
                            const i = list.indexOf(t.module);
                            const k = event.key;
                            if (k === Qt.Key_J || k === Qt.Key_K) {
                                const j = i + (k === Qt.Key_J ? 1 : -1);
                                if (j < 0 || j >= list.length)
                                    return true;
                                [list[i], list[j]] = [list[j], list[i]];
                            } else if (k === Qt.Key_H && t.group === "right") {
                                right.splice(i, 1);
                                left.push(t.module);
                            } else if (k === Qt.Key_L && t.group === "left") {
                                left.splice(i, 1);
                                right.unshift(t.module);
                            } else
                                return false;
                            setGroups(left, right, t.module);
                            return true;
                        }
                        Entry {
                            key: "s"
                            icon: "cpu"
                            label: "CPU and memory in the bar"
                            chip: Config.showStats ? 1 : 0
                            onActivated: Config.showStats = !Config.showStats
                        }
                        Repeater {
                            model: [["left", Config.bar.left ?? []], ["right", Config.bar.right ?? []], ["hidden", bar.hidden]]
                            ColumnLayout {
                                id: groupCol
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: Theme.mini
                                Heading {
                                    text: groupCol.modelData[0] + (groupCol.modelData[0] === "hidden" ? " · space shows" : "")
                                }
                                Repeater {
                                    model: groupCol.modelData[1]
                                    Entry {
                                        required property string modelData
                                        readonly property string module: modelData
                                        readonly property string group: groupCol.modelData[0]
                                        key: ""
                                        keySpace: true
                                        icon: "grid"
                                        label: modelData
                                        chip: group === "hidden" ? 0 : 1
                                        onActivated: bar.toggle(group, modelData)
                                    }
                                }
                            }
                        }
                    }

                    Section {
                        id: keys
                        index: 4
                        Component.onCompleted: Keybinds.refresh()
                        Repeater {
                            model: ["shell", "windows", "scratchpads", "apps", "media"]
                            ColumnLayout {
                                id: keyGroup
                                required property string modelData
                                readonly property var binds: Keybinds.binds.filter(b => b.group === modelData)
                                Layout.fillWidth: true
                                visible: binds.length > 0
                                spacing: Theme.mini
                                Heading {
                                    text: keyGroup.modelData
                                }
                                Repeater {
                                    model: keyGroup.binds
                                    Entry {
                                        id: bindRow
                                        required property var modelData
                                        key: ""
                                        keySpace: true
                                        label: modelData.label
                                        implicitHeight: Theme.rowHeight - 4
                                        onActivated: {
                                            ShellState.close();
                                            Quickshell.execDetached(["sh", "-c", modelData.command]);
                                        }
                                        Label {
                                            text: bindRow.modelData.keys
                                            mono: true
                                            font.pixelSize: Theme.textSmall
                                            color: Colors.accent
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Section {
                        id: lock
                        index: 5
                        readonly property var timeouts: [60, 120, 300, 600, 900, 1800]
                        Entry {
                            key: "a"
                            icon: "lock"
                            label: "Lock automatically"
                            chip: Config.idleLock ? 1 : 0
                            onActivated: Config.idleLock = !Config.idleLock
                        }
                        Entry {
                            key: "t"
                            icon: "coffee"
                            label: "Lock after"
                            value: Math.round(Config.lockTimeout / 60) + " min idle"
                            enabled: Config.idleLock
                            onActivated: adjusted(1)
                            onAdjusted: d => {
                                const i = lock.timeouts.indexOf(Config.lockTimeout);
                                Config.lockTimeout = lock.timeouts[(Math.max(0, i) + d + lock.timeouts.length) % lock.timeouts.length];
                            }
                        }
                        SettingField {
                            icon: "power"
                            label: "Suspend command"
                            value: Config.suspendCommand
                            onSaved: t => Config.suspendCommand = t
                        }
                    }
                }
            }
        }
    }
}
