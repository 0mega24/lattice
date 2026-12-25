import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

// The time and the date straight on the wallpaper. With the big clock on, only the date: it stands below the digits.
ColumnLayout {
    readonly property bool ready: true
    spacing: 0
    BigTime {
        visible: !DeepClock.on
        text: DeepClock.text
        face: Theme.faces.clockStrong
        pixels: 96
        ink: Colors.wallInk
    }
    DateWidget {}
}
