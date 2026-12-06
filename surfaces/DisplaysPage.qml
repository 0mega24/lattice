pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

Item {
    id: root
    property var screen: null
    width: Math.min(920, (screen?.width ?? 1040) - 48)
    implicitHeight: Math.min(720, (screen?.height ?? 900) - Theme.barHeight - 64)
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
    ColumnLayout {
        anchors.fill: parent
        spacing: 12
        PageHeader {
            Layout.fillWidth: true
            visible: extraCount > 0
            IconButton {
                icon: "refresh"
                tooltip: "Refresh displays"
                enabled: !Displays.refreshing
                onClicked: Displays.refresh()
            }
        }
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: body.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            ColumnLayout {
                id: body
                width: parent.width
                spacing: 12
                Label {
                    Layout.fillWidth: true
                    text: "Arrange your workspace"
                    font.pixelSize: 22
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    text: "Drag a screen to move it. Edges and centres snap together. Drop a screen onto another to mirror the area it covers. Changes are tested before saving."
                    color: Colors.dim
                    wrapMode: Text.Wrap
                }
                Rectangle {
                    id: map
                    Layout.fillWidth: true
                    implicitHeight: 230
                    radius: Theme.radiusRow
                    color: Colors.alpha(Colors.ground, 0.6)
                    border.color: Colors.rule
                    clip: true
                    Repeater {
                        model: Math.ceil(map.width / 24)
                        Rectangle {
                            required property int index
                            x: index * 24
                            width: 1
                            height: map.height
                            color: Colors.alpha(Colors.rule, 0.18)
                        }
                    }
                    Repeater {
                        model: Math.ceil(map.height / 24)
                        Rectangle {
                            required property int index
                            y: index * 24
                            height: 1
                            width: map.width
                            color: Colors.alpha(Colors.rule, 0.18)
                        }
                    }
                    Repeater {
                        model: root.draft.length
                        Rectangle {
                            id: monitor
                            objectName: "display-" + output.connector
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
                            radius: 6
                            // Mirrors sit above their source so they stay grabbable.
                            z: (chosen ? 2 : 0) + (mirrorOf ? 1 : 0) + 1
                            color: chosen ? Colors.selected : Colors.layer2
                            border.width: chosen ? 2 : 1
                            border.color: chosen ? Colors.accent : Colors.rule
                            Rectangle {
                                x: 8
                                y: 8
                                width: 3
                                height: Math.max(0, parent.height - 16)
                                radius: 1
                                color: monitor.chosen ? Colors.accent : Colors.dim
                            }
                            Column {
                                anchors.centerIn: parent
                                width: Math.max(0, parent.width - 28)
                                spacing: 4
                                Label {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: monitor.output.connector
                                    color: monitor.chosen ? Colors.accent : Colors.ink
                                    font.weight: Font.Bold
                                }
                                Label {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: monitor.output.width + " × " + monitor.output.height
                                    color: Colors.dim
                                    font.pixelSize: Theme.textSmall
                                }
                                Label {
                                    width: parent.width
                                    visible: monitor.mirrorOf !== ""
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "Mirrors " + monitor.mirrorOf
                                    color: Colors.accent
                                    font.pixelSize: Theme.textSmall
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
                        text: Displays.refreshing ? "Reading displays…" : "No displays available"
                        color: Colors.dim
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: root.draft
                        ActionButton {
                            required property var modelData
                            text: modelData.connector + (modelData.enabled ? "" : " · Off")
                            selected: root.selectedConnector === modelData.connector
                            onClicked: root.selectedConnector = modelData.connector
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        text: root.selected?.description || root.selected?.connector || "Select a display"
                        font.weight: Font.DemiBold
                    }
                    Label {
                        text: "Enabled"
                        color: Colors.dim
                    }
                    Toggle {
                        checked: root.selected?.enabled ?? false
                        enabled: root.selected !== null && root.editable
                        onToggled: root.update("enabled", !root.selected.enabled)
                    }
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: root.width > 700 ? 3 : 2
                    columnSpacing: 12
                    rowSpacing: 10
                    enabled: root.selected !== null && root.editable
                    ColumnLayout {
                        Layout.fillWidth: true
                        Label {
                            text: "Resolution"
                            color: Colors.dim
                            font.pixelSize: Theme.textSmall
                        }
                        SelectField {
                            Layout.fillWidth: true
                            Accessible.name: "Resolution"
                            model: root.resolutions
                            textRole: "label"
                            currentIndex: root.resolutions.findIndex(m => m.width === root.selected?.width && m.height === root.selected?.height)
                            onActivated: index => {
                                const r = root.resolutions[index];
                                const mode = root.selected.modes.find(m => m.width === r.width && m.height === r.height && m.refresh === root.selected.refresh) || root.selected.modes.find(m => m.width === r.width && m.height === r.height && m.preferred) || root.selected.modes.find(m => m.width === r.width && m.height === r.height);
                                root.setMode(mode.width, mode.height, mode.refresh);
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Label {
                            text: "Refresh rate"
                            color: Colors.dim
                            font.pixelSize: Theme.textSmall
                        }
                        SelectField {
                            Layout.fillWidth: true
                            Accessible.name: "Refresh rate"
                            objectName: "refresh-rate"
                            enabled: root.rates.length > 1 || (root.rates[0]?.refresh ?? 0) > 0
                            model: root.rates
                            textRole: "label"
                            currentIndex: root.rates.findIndex(m => m.refresh === root.selected?.refresh)
                            onActivated: index => root.update("refresh", root.rates[index].refresh)
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Label {
                            text: "Orientation"
                            color: Colors.dim
                            font.pixelSize: Theme.textSmall
                        }
                        SelectField {
                            objectName: "orientation"
                            Layout.fillWidth: true
                            Accessible.name: "Orientation"
                            model: root.orientations
                            currentIndex: root.selected?.transform ?? 0
                            onActivated: index => root.update("transform", index)
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Label {
                            text: "Scale"
                            color: Colors.dim
                            font.pixelSize: Theme.textSmall
                        }
                        SelectField {
                            objectName: "scale"
                            Layout.fillWidth: true
                            Accessible.name: "Scale"
                            model: root.scales
                            textRole: "label"
                            currentIndex: root.scales.findIndex(o => Math.abs(o.scale - (root.selected?.scale ?? 1)) < 0.005)
                            onActivated: index => root.update("scale", root.scales[index].scale)
                        }
                    }
                    Repeater {
                        model: ["x", "y"]
                        ColumnLayout {
                            required property string modelData
                            Layout.fillWidth: true
                            Label {
                                text: "Position " + parent.modelData.toUpperCase()
                                color: Colors.dim
                                font.pixelSize: Theme.textSmall
                            }
                            TextBox {
                                Layout.fillWidth: true
                                implicitHeight: 36
                                text: String(root.selected?.[parent.modelData] ?? 0)
                                validator: IntValidator {
                                    bottom: -32768
                                    top: 32767
                                }
                                onEditingFinished: if (acceptableInput)
                                    root.update(parent.modelData, Number(text))
                            }
                        }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    text: (root.selected && root.selected.refresh <= 0 ? "Shale has not reported a fixed refresh rate for this mode. " : "") + "Scale shows the resulting logical size; ≈ means it does not divide evenly. " + "Apps with fractional-scale support stay sharp, X11 apps are upscaled. Positions are logical pixels."
                    color: Colors.dim
                    font.pixelSize: Theme.textSmall
                    wrapMode: Text.Wrap
                }
            }
        }
        Label {
            Layout.fillWidth: true
            visible: Displays.error.length > 0
            text: Displays.error
            color: Colors.red
            wrapMode: Text.Wrap
        }
        Rectangle {
            Layout.fillWidth: true
            visible: Displays.pending !== null
            implicitHeight: confirmation.implicitHeight + 24
            radius: Theme.radiusRow
            color: Colors.selected
            RowLayout {
                id: confirmation
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12
                Label {
                    Layout.fillWidth: true
                    text: "Keep this layout? Reverting in " + Displays.remaining + "s"
                    wrapMode: Text.Wrap
                    font.weight: Font.DemiBold
                }
                ActionButton {
                    text: "Revert"
                    enabled: !Displays.busy
                    onClicked: Displays.revert()
                }
                ActionButton {
                    text: "Keep & save"
                    style: "filled"
                    enabled: !Displays.busy
                    onClicked: Displays.keep()
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: !Displays.pending
            Label {
                Layout.fillWidth: true
                text: root.dirty ? "Unsaved changes" : Displays.hasSaved ? "Saved layout · restores on reconnect" : "No saved layout for these displays"
                color: Colors.dim
                font.pixelSize: Theme.textSmall
                wrapMode: Text.Wrap
            }
            ActionButton {
                text: "Reset"
                enabled: root.dirty && !Displays.busy
                onClicked: root.reset()
            }
            ActionButton {
                text: Displays.busy ? "Applying…" : "Test layout"
                style: "filled"
                enabled: root.dirty && !Displays.busy
                onClicked: Displays.test(root.draft)
            }
        }
    }
}
