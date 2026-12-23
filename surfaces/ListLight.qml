import QtQuick
import qs.config
import qs.services

// Dark or light, and the way to the displays.
Column {
    id: root
    property var panel
    Repeater {
        model: ["dark", "light"]
        ControlRow {
            required property string modelData
            required property int index
            panel: root.panel
            key: String(index + 1)
            icon: live ? "check" : ""
            live: Config.mode === modelData
            words: modelData === "dark" ? "Dark" : "Light"
            onUsed: Config.mode = modelData
        }
    }
    ControlRow {
        panel: root.panel
        key: "e"
        icon: "monitor"
        words: "Displays"
        about: Displays.outputs.filter(o => o.enabled).map(o => o.connector).join(", ")
        onUsed: root.panel.panel.displays()
    }
}
