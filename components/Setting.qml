import QtQuick
import qs.config
import qs.services

// One row of the settings panel, made from an entry of data/settings.json (`spec`).
// bool: a chip; choice: cycles its labels; number: h / l steps, the key jumps and wraps;
// text and path: a field the key focuses, saved with Enter.
Entry {
    id: root
    required property var spec
    readonly property var current: Config[spec.key]
    readonly property bool typed: spec.type === "text" || spec.type === "path"
    // A setting that needs a tool says so instead of showing a value.
    readonly property bool missing: spec.needs ? !(Extras["has" + spec.needs[0].toUpperCase() + spec.needs.slice(1)] ?? true) : false

    // Set in Nix as final (Config.fixed): shown, but not changed here.
    readonly property bool fixed: Config.fixed.includes(spec.key)

    function set(v) {
        Config[spec.key] = v;
    }
    function choose(delta) {
        const values = spec.choices.map(c => c[0]);
        set(values[(values.indexOf(current) + delta + values.length) % values.length]);
    }
    // Steps land on the grid of `step`, so 0.05 steps never drift to 0.8500000001.
    function clamp(v) {
        return Math.max(spec.min, Math.min(spec.max, Number((Math.round(v / spec.step) * spec.step).toFixed(4))));
    }

    // SettingGroup hides a list's Setting; `shown` is the rule for the rest.
    readonly property bool shown: (!spec.when || Config[spec.when]) && !(missing && spec.when)
    enabled: !missing && !fixed
    key: spec.row ?? ""
    keySpace: true
    icon: spec.icon
    label: spec.label + (fixed ? " · set in nix" : "")
    chip: spec.type === "bool" ? (current ? 1 : 0) : -1
    valueReserve: spec.percent ? "100 %" : ""
    value: {
        if (missing)
            return "needs " + spec.needs;
        if (spec.type === "choice")
            return (spec.choices.find(c => c[0] === current) ?? [current, String(current)])[1];
        if (spec.type === "number")
            return spec.percent ? Math.round(current * 100) + " %" : current + (spec.unit ?? "");
        return "";
    }
    onActivated: {
        if (spec.type === "bool")
            set(!current);
        else if (spec.type === "choice")
            choose(1);
        else if (spec.type === "number")
            set(current >= spec.max ? spec.min : clamp(current + spec.jump));
        else if (typed)
            field.focusInput();
    }
    onAdjusted: d => {
        if (spec.type === "bool")
            set(!current);
        else if (spec.type === "choice")
            choose(d);
        else if (spec.type === "number")
            set(clamp(current + d * spec.step));
    }

    // A Row, so the hidden one of the two takes no width.
    Row {
        visible: root.spec.slider === true || root.typed
        Meter {
            visible: root.spec.slider === true
            implicitWidth: 120
            steps: 10
            value: (root.current - root.spec.min) / (root.spec.max - root.spec.min)
            onMoved: v => root.set(root.clamp(root.spec.min + v * (root.spec.max - root.spec.min)))
        }
        Field {
            id: field
            visible: root.typed
            implicitWidth: 300
            implicitHeight: 32
            prompt: ""
            text: root.typed ? root.current : ""
            placeholder: root.spec.placeholder ?? ""
            onAccepted: root.set(text)
        }
    }
}
