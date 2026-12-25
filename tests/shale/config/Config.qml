pragma Singleton
import Quickshell

// The settings that the store and the glass rule read, for tests/shale.mjs.
Singleton {
    property bool hidePrivateTitles: true
    property bool tabTitles: true
    property bool ready: false
    property string glassShows: "windows"
    property real glassBlur: 3
}
