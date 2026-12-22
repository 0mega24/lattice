import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme

// A list setting with `choices` (data/settings.json): a row per choice, the chosen ones first, in
// their order. space turns one on or off; h / l move it earlier or later, unless `ordered` is false.
ColumnLayout {
    id: root
    required property var spec
    readonly property bool fixed: Config.fixed.includes(spec.key)
    readonly property bool isList: spec.type === "list"
    readonly property var current: isList ? Config[spec.key] : []
    readonly property var names: isList ? current.concat(spec.choices.map(c => c[0]).filter(n => !current.includes(n))) : []

    // The focus follows the moved row, as in the bar editor.
    function focusRow(name) {
        let panel = root.parent;
        while (panel && typeof panel.setFocus !== "function")
            panel = panel.parent;
        if (panel)
            Qt.callLater(() => panel.setFocus(panel.targets().findIndex(t => t.listKey === root.spec.key && t.name === name)));
    }

    Layout.fillWidth: true
    spacing: Theme.mini
    Label {
        Layout.leftMargin: Theme.gap + 2
        Layout.topMargin: Theme.mini
        text: root.spec.label + (root.fixed ? " · set in nix" : root.spec.ordered === false ? "" : " · h l order")
        mono: true
        font.pixelSize: Theme.textHint
        color: Colors.faint
    }
    Repeater {
        model: root.names
        Entry {
            required property string modelData
            required property int index
            readonly property string listKey: root.spec.key
            readonly property string name: modelData
            readonly property bool on: root.current.includes(modelData)
            enabled: !root.fixed
            key: ""
            keySpace: true
            icon: root.spec.icon
            label: (root.spec.choices.find(c => c[0] === modelData) ?? [modelData, modelData])[1]
            chip: on ? 1 : 0
            onActivated: {
                const next = on ? root.current.filter(n => n !== modelData) : root.current.concat([modelData]);
                if (next.length < (root.spec.min ?? 0))
                    return;
                Config[root.spec.key] = next;
                root.focusRow(modelData);
            }
            onAdjusted: d => {
                const j = index + d;
                if (!on || root.spec.ordered === false || j < 0 || j >= root.current.length)
                    return;
                const next = [...root.current];
                [next[index], next[j]] = [next[j], next[index]];
                Config[root.spec.key] = next;
                root.focusRow(modelData);
            }
        }
    }
}
