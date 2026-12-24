import QtQuick
import qs.config
import qs.services

// A layout of the displays that is being made: what settings change until it is tested and kept (DisplaysMap.qml draws it).
// Keys: [ ] pick a screen (digits pick sections), Shift+hjkl nudge it, t tests the layout, y keeps it, n reverts, u undoes the draft.
Item {
    id: root
    property var draft: []
    property string selectedConnector: ""
    property bool dirty: false
    property var dragMapping: null
    readonly property var selected: draft.find(o => o.connector === selectedConnector) ?? null
    readonly property bool editable: !Displays.pending && !Displays.busy
    readonly property var orientations: [Tr.t("turn.landscape"), Tr.t("turn.portrait90"), Tr.t("turn.landscape180"), Tr.t("turn.portrait270"), Tr.t("turn.mirrored"), Tr.t("turn.mirrored90"), Tr.t("turn.mirrored180"), Tr.t("turn.mirrored270")]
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
                label: Math.round(scale * 100) + " %" + (scale === 1 ? "" : ", " + (whole ? "" : "≈ ") + Math.round(size.width) + " × " + Math.round(size.height))
            };
        });
    }
    readonly property var rates: selected ? selected.modes.filter(m => m.width === selected.width && m.height === selected.height).map(m => ({
                label: m.refresh > 0 ? (m.refresh / 1000).toFixed(2).replace(/\.00$/, "") + " Hz" : Tr.t("displays.noRate"),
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
    // The size of the map that shows it.
    property size room: Qt.size(600, 300)
    readonly property real fit: Math.min((room.width - 48) / bounds.width, (room.height - 60) / bounds.height)
    readonly property var mapping: dragMapping || {
        factor: fit,
        x: bounds.x,
        y: bounds.y,
        left: (room.width - bounds.width * fit) / 2,
        top: (room.height - bounds.height * fit) / 2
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
                return false;
            return true;
        }
        if ((k === Qt.Key_BracketLeft || k === Qt.Key_BracketRight) && draft.length) {
            const i = draft.findIndex(o => o.connector === selectedConnector);
            selectedConnector = draft[(i + (k === Qt.Key_BracketLeft ? -1 : 1) + draft.length) % draft.length].connector;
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
        return false;
    }
}
