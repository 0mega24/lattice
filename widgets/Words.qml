import QtQuick
import qs.components
import qs.theme

// Words straight on the wallpaper: light in both modes. The window gives them their shadow.
Label {
    property bool bold: false

    weight: bold ? Font.Bold : Font.Normal
    font.pixelSize: Theme.textBody
    color: Colors.wallInk
}
