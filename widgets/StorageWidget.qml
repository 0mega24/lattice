import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// One bar for each disk, and what is free on all of them.
ColumnLayout {
    id: root
    property bool live: false
    readonly property bool ready: SystemStats.volumes.length > 0
    spacing: 9
    Uses {
        on: root.live
        count: by => SystemStats.watchers += by
    }
    Heading {
        Layout.preferredWidth: 292 * Config.textScale
        text: "Storage"
        value: SystemStats.size(SystemStats.free) + " free"
    }
    DriveBars {
        Layout.fillWidth: true
    }
}
