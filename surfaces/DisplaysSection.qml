pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// Screens: a map you drag (edges and centres snap; a screen dropped on a
// larger one mirrors it), then one row per setting. Keys: 1-9 pick a screen,
// Shift+hjkl nudge it, the row keys (or h/l on a focused row) cycle a value,
// t tests the layout, y keeps it, n reverts, u undoes the draft.
Item {
    id: root
    implicitWidth: Theme.panelWide
    implicitHeight: panel.implicitHeight
    property var draft: []
    property string selectedConnector: ""
    property bool dirty: false
    property var dragMapping: null
    readonly property var selected: draft.find(o => o.connector === selectedConnector) ?? null
    readonly property bool editable: !Displays.pending && !Displays.busy
    readonly property var orientations: ["Landscape", "Portrait · 90°", "Landscape · 180°", "Portrait · 270°", "Mirrored", "Mirrored · 90°", "Mirrored · 180°", "Mirrored · 270°"]
    function reset() {
        draft = JSON.parse(JSON.stringify(Displays.outputs));
        if (!draft.some(o => o.connector === selectedConnector))
            selectedConnector = draft[0]?.connector ?? "";
        dirty = false;
    }
    function update(field, value) {
        if (!selected || !editable)
            return;
        draft = draft.map(o => o.connector === selectedConnector ? Object.assign({}, o, {
                [field]: value
            }) : o);
        dirty = true;
    }
    function setMode(width, height, refresh) {
        draft = draft.map(o => o.connector === selectedConnector ? Object.assign({}, o, {
                width,
                height,
                refresh
            }) : o);
        dirty = true;
    }
    function logicalSize(o) {
        return o.transform % 2 ? Qt.size(o.height / o.scale, o.width / o.scale) : Qt.size(o.width / o.scale, o.height / o.scale);
    }
    readonly property var resolutions: {
        if (!selected)
            return [];
        const seen = new Set();
        return selected.modes.filter(m => {
            const key = m.width + "x" + m.height;
            if (seen.has(key))
                return false;
            seen.add(key);
            return true;
        }).map(m => ({
                    label: m.width + " × " + m.height,
                    width: m.width,
                    height: m.height
                }));
    }
    // Common steps plus any custom value already set from Lua or IPC. The
    // logical size is what windows and the layout map see at that scale.
    readonly property var scales: {
        if (!selected)
            return [];
        const current = selected.scale ?? 1;
        const steps = [1, 1.25, 1.5, 1.75, 2, 2.5, 3, 4];
        if (!steps.some(s => Math.abs(s - current) < 0.005))
            steps.push(current);
        return steps.sort((a, b) => a - b).map(scale => {
            const size = logicalSize(Object.assign({}, selected, {
                scale
            }));
            const whole = Math.abs(size.width - Math.round(size.width)) < 0.01 && Math.abs(size.height - Math.round(size.height)) < 0.01;
            return {
                scale,
                label: Math.round(scale * 100) + "% · " + (whole ? "" : "≈") + Math.round(size.width) + " × " + Math.round(size.height)
            };
        });
    }
    readonly property var rates: selected ? selected.modes.filter(m => m.width === selected.width && m.height === selected.height).map(m => ({
                label: m.refresh > 0 ? (m.refresh / 1000).toFixed(2).replace(/\.00$/, "") + " Hz" : "Not reported",
                refresh: m.refresh
            })) : []
    readonly property var bounds: {
        const enabled = draft.filter(o => o.enabled);
        if (!enabled.length)
            return {
                x: 0,
                y: 0,
                width: 1920,
                height: 1080
            };
        const x = Math.min(...enabled.map(o => o.x)), y = Math.min(...enabled.map(o => o.y));
        return {
            x,
            y,
            width: Math.max(...enabled.map(o => o.x + logicalSize(o).width)) - x,
            height: Math.max(...enabled.map(o => o.y + logicalSize(o).height)) - y
        };
    }
    // Shale turns a screen placed over a larger one into a mirror of the area
    // it covers, so overlapping is how screens are mirrored.
    readonly property var mirrors: {
        const hosts = [], result = {};
        const area = o => logicalSize(o).width * logicalSize(o).height;
        for (const o of draft.filter(o => o.enabled).sort((a, b) => area(b) - area(a))) {
            const s = logicalSize(o);
            const host = hosts.find(h => {
                const t = logicalSize(h);
                return o.x < h.x + t.width && h.x < o.x + s.width && o.y < h.y + t.height && h.y < o.y + s.height;
            });
            if (host)
                result[o.connector] = host.connector;
            else
                hosts.push(o);
        }
        return result;
    }
    readonly property var mapping: dragMapping || {
        factor: Math.min((map.width - 64) / bounds.width, (map.height - 48) / bounds.height),
        x: bounds.x,
        y: bounds.y,
        left: (map.width - bounds.width * Math.min((map.width - 64) / bounds.width, (map.height - 48) / bounds.height)) / 2,
        top: (map.height - bounds.height * Math.min((map.width - 64) / bounds.width, (map.height - 48) / bounds.height)) / 2
    }
    function move(x, y) {
        x = Math.round(x / 8) * 8;
        y = Math.round(y / 8) * 8;
        const size = logicalSize(selected), threshold = 8 / mapping.factor;
        let dx = threshold, dy = threshold;
        for (const other of draft.filter(o => o.enabled && o.connector !== selectedConnector)) {
            const s = logicalSize(other);
            const centreX = other.x + (s.width - size.width) / 2, centreY = other.y + (s.height - size.height) / 2;
            for (const candidate of [other.x, other.x + s.width, other.x - size.width, other.x + s.width - size.width, centreX]) {
                if (Math.abs(candidate - x) < dx) {
                    dx = Math.abs(candidate - x);
                    x = candidate;
                }
            }
            for (const candidate of [other.y, other.y + s.height, other.y - size.height, other.y + s.height - size.height, centreY]) {
                if (Math.abs(candidate - y) < dy) {
                    dy = Math.abs(candidate - y);
                    y = candidate;
                }
            }
        }
        draft = draft.map(o => o.connector === selectedConnector ? Object.assign({}, o, {
                x: Math.round(x),
                y: Math.round(y)
            }) : o);
        dirty = true;
    }
    Component.onCompleted: {
        reset();
        // Background polling is slow now; read fresh state on open.
        Displays.refresh();
    }
    Connections {
        target: Displays
        function onOutputsChanged() {
            if (!root.dirty)
                root.reset();
        }
        function onApplied() {
            root.reset();
        }
    }
    // Picks the next value of a list from the one in use.
    function cycle(list, index, delta) {
        return list.length ? list[(Math.max(0, index) + delta + list.length) % list.length] : null;
    }
    function cycleResolution(delta) {
        const r = cycle(resolutions, resolutions.findIndex(m => m.width === selected?.width && m.height === selected?.height), delta);
        if (!r)
            return;
        const mode = selected.modes.find(m => m.width === r.width && m.height === r.height && m.refresh === selected.refresh) || selected.modes.find(m => m.width === r.width && m.height === r.height && m.preferred) || selected.modes.find(m => m.width === r.width && m.height === r.height);
        setMode(mode.width, mode.height, mode.refresh);
    }
    function cycleRate(delta) {
        const r = cycle(rates, rates.findIndex(m => m.refresh === selected?.refresh), delta);
        if (r)
            update("refresh", r.refresh);
    }
    function cycleScale(delta) {
        const s = cycle(scales, scales.findIndex(o => Math.abs(o.scale - (selected?.scale ?? 1)) < 0.005), delta);
        if (s)
            update("scale", s.scale);
    }
    function nudge(dx, dy) {
        if (selected && editable)
            move(selected.x + dx, selected.y + dy);
    }
    function handleKey(event) {
        const k = event.key;
        if (Displays.pending) {
            if (k === Qt.Key_Y)
                Displays.keep();
            else if (k === Qt.Key_N)
                Displays.revert();
            else
                return false;
            return true;
        }
        if (event.modifiers & Qt.ShiftModifier) {
            // Larger than the snap distance, so a nudge is not pulled back.
            const step = Math.round(16 / Math.max(0.001, mapping.factor));
            if (k === Qt.Key_H)
                nudge(-step, 0);
            else if (k === Qt.Key_L)
                nudge(step, 0);
            else if (k === Qt.Key_K)
                nudge(0, -step);
            else if (k === Qt.Key_J)
                nudge(0, step);
            else
                return panel.handleKey(event);
            return true;
        }
        if (k >= Qt.Key_1 && k <= Qt.Key_9 && k - Qt.Key_1 < draft.length) {
            selectedConnector = draft[k - Qt.Key_1].connector;
            return true;
        }
        if (k === Qt.Key_T && dirty && !Displays.busy) {
            Displays.test(draft);
            return true;
        }
        if (k === Qt.Key_U && dirty) {
            reset();
            return true;
        }
        return panel.handleKey(event);
    }

    Panel {
        id: panel
        width: root.width
        crumb: "controls"
        title: "displays"
        shortcut: "super alt p"
        keys: Displays.pending ? [["y", "keep"], ["n", "revert"]] : [["1-9", "screen"], ["⇧ hjkl", "move"], ["h l", "change"], ["t", "test"], ["u", "undo"], ["⌫", "back"]]

        Rectangle {
            id: map
            Layout.fillWidth: true
            implicitHeight: 220
            radius: Theme.radiusRow
            color: Colors.ground
            clip: true
            // The Lattice grid, faint, so a screen's position reads at a glance.
            Repeater {
                model: Math.ceil(map.width / 24)
                Rectangle {
                    required property int index
                    x: index * 24
                    width: 1
                    height: map.height
                    color: Colors.alpha(Colors.rule, 0.35)
                }
            }
            Repeater {
                model: Math.ceil(map.height / 24)
                Rectangle {
                    required property int index
                    y: index * 24
                    height: 1
                    width: map.width
                    color: Colors.alpha(Colors.rule, 0.35)
                }
            }
            Repeater {
                model: root.draft.length
                Rectangle {
                    id: monitor
                    required property int index
                    readonly property var output: root.draft[index]
                    readonly property bool chosen: output.connector === root.selectedConnector
                    readonly property size logical: root.logicalSize(output)
                    readonly property string mirrorOf: root.mirrors[output.connector] ?? ""
                    visible: output.enabled
                    x: root.mapping.left + (output.x - root.mapping.x) * root.mapping.factor
                    y: root.mapping.top + (output.y - root.mapping.y) * root.mapping.factor
                    width: logical.width * root.mapping.factor
                    height: logical.height * root.mapping.factor
                    radius: Theme.radiusRow
                    // Mirrors sit above their source so they stay grabbable.
                    z: (chosen ? 2 : 0) + (mirrorOf ? 1 : 0) + 1
                    color: chosen ? Colors.selected : Colors.layer2
                    border.width: chosen ? Theme.focusWidth : 1
                    border.color: chosen ? Colors.accent : Colors.rule
                    KeyChip {
                        x: 8
                        y: 8
                        key: String(monitor.index + 1)
                        active: monitor.chosen
                    }
                    Column {
                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - 20)
                        spacing: 2
                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: monitor.output.connector
                            font.weight: Font.DemiBold
                            color: monitor.chosen ? Colors.accent : Colors.ink
                        }
                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: monitor.mirrorOf ? "mirrors " + monitor.mirrorOf : monitor.output.width + "×" + monitor.output.height
                            mono: true
                            font.pixelSize: Theme.textHint
                            color: monitor.mirrorOf ? Colors.accent : Colors.dim
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.editable
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property point origin
                        property point start
                        onPressed: mouse => {
                            root.selectedConnector = monitor.output.connector;
                            root.dragMapping = Object.assign({}, root.mapping);
                            origin = mapToItem(map, mouse.x, mouse.y);
                            start = Qt.point(monitor.output.x, monitor.output.y);
                        }
                        onPositionChanged: mouse => {
                            if (!pressed)
                                return;
                            const point = mapToItem(map, mouse.x, mouse.y);
                            root.move(start.x + (point.x - origin.x) / root.mapping.factor, start.y + (point.y - origin.y) / root.mapping.factor);
                        }
                        onReleased: root.dragMapping = null
                        onCanceled: root.dragMapping = null
                    }
                }
            }
            Label {
                anchors.centerIn: parent
                visible: root.draft.length === 0
                text: Displays.refreshing ? "reading displays" : "no displays"
                mono: true
                color: Colors.faint
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.topMargin: Theme.gap
            Layout.leftMargin: Theme.gap + 2
            text: root.selected ? (root.selected.description || root.selected.connector) : "no screen selected"
            font.weight: Font.DemiBold
        }
        Entry {
            key: "e"
            icon: "monitor"
            label: "Enabled"
            chip: root.selected?.enabled ? 1 : 0
            enabled: root.selected !== null && root.editable
            onActivated: root.update("enabled", !root.selected.enabled)
        }
        Entry {
            key: "r"
            icon: "maximize"
            label: "Resolution"
            value: root.selected ? root.selected.width + " × " + root.selected.height : ""
            enabled: root.selected !== null && root.editable && root.resolutions.length > 1
            onActivated: root.cycleResolution(1)
            onAdjusted: d => root.cycleResolution(d)
        }
        Entry {
            key: "f"
            icon: "activity"
            label: "Refresh rate"
            value: root.rates.find(m => m.refresh === root.selected?.refresh)?.label ?? ""
            enabled: root.selected !== null && root.editable && root.rates.length > 1
            onActivated: root.cycleRate(1)
            onAdjusted: d => root.cycleRate(d)
        }
        Entry {
            key: "s"
            icon: "zoom-in"
            label: "Scale"
            value: root.scales.find(o => Math.abs(o.scale - (root.selected?.scale ?? 1)) < 0.005)?.label ?? ""
            enabled: root.selected !== null && root.editable
            onActivated: root.cycleScale(1)
            onAdjusted: d => root.cycleScale(d)
        }
        Entry {
            key: "o"
            icon: "rotate"
            label: "Orientation"
            value: root.orientations[root.selected?.transform ?? 0]
            enabled: root.selected !== null && root.editable
            onActivated: root.update("transform", ((root.selected.transform ?? 0) + 1) % root.orientations.length)
            onAdjusted: d => root.update("transform", ((root.selected.transform ?? 0) + d + root.orientations.length) % root.orientations.length)
        }
        Entry {
            icon: "move"
            label: "Position"
            value: root.selected ? root.selected.x + ", " + root.selected.y : ""
            enabled: false
            opacity: 1
        }

        Label {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.gap + 2
            visible: Displays.error.length > 0
            text: Displays.error
            color: Colors.red
            wrapMode: Text.Wrap
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Theme.gap
            Layout.leftMargin: Theme.gap + 2
            spacing: Theme.gap
            Label {
                Layout.fillWidth: true
                text: Displays.pending ? "keep this layout? reverts in " + Displays.remaining + " s" : root.dirty ? "unsaved changes" : Displays.hasSaved ? "saved · restores on reconnect" : "no saved layout for these screens"
                mono: true
                font.pixelSize: Theme.textSmall
                color: Displays.pending ? Colors.yellow : Colors.dim
            }
            Button {
                visible: !Displays.pending
                text: "Undo"
                key: "u"
                enabled: root.dirty && !Displays.busy
                onClicked: root.reset()
            }
            Button {
                visible: !Displays.pending
                text: Displays.busy ? "Applying" : "Test"
                key: "t"
                kind: "primary"
                enabled: root.dirty && !Displays.busy
                onClicked: Displays.test(root.draft)
            }
            Button {
                visible: Displays.pending !== null
                text: "Revert"
                key: "n"
                enabled: !Displays.busy
                onClicked: Displays.revert()
            }
            Button {
                visible: Displays.pending !== null
                text: "Keep"
                key: "y"
                kind: "primary"
                enabled: !Displays.busy
                onClicked: Displays.keep()
            }
        }
    }
}
