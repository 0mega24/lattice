import QtQuick
import QtQuick.Layouts
import qs.services
import qs.theme

// The time and the date straight on the wallpaper. With the big clock on, only the date: it stands below the digits.
ColumnLayout {
    readonly property bool ready: true

    spacing: 0

    Words {
        visible: !DeepClock.on
        text: DeepClock.text
        use: "clock"
        bold: true
        font.pixelSize: 96
    }

    DateWidget {
    }

}
