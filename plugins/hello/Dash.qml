import QtQuick
import qs.components
import qs.services
import qs.surfaces

// Example plugin: a piece of the dashboard.
Item {
    readonly property Component folded: DashFold {
        name: "Hello"
        large: Qt.formatDate(Clock.date, "ddd")
    }
    readonly property Component opened: Item {
        DashHead {
            id: head
            name: "Hello"
            about: "from a plugin"
        }
        // The piece leans; a row in an Upright does not.
        Upright {
            y: head.height + 12
            height: 28
            DashText {
                text: "This piece is plugins/hello/Dash.qml."
            }
        }
    }
}
