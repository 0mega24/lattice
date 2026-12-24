pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services

// Each thing that is on or off, and the few that only do something (Config.controls, in order).
Column {
    id: root
    property var panel
    spacing: 2
    Repeater {
        model: Config.controls.filter(n => Switches.all[n] && !Switches.all[n].sheet && (Switches.all[n].there ?? true))
        RibbonRow {
            required property string modelData
            readonly property var what: Switches.all[modelData]
            panel: root.panel
            height: Math.round(1.12 * root.panel.rowTall)
            lamp: true
            key: what.key
            icon: what.icon
            words: what.title
            about: what.about ?? ""
            live: what.on ?? false
            onUsed: what.act()
        }
    }
}
