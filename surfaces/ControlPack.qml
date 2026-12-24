import QtQuick

// Short rows of the controls side by side on one line, each as wide as its words; what is left over they share.
Item {
    id: root
    property var panel
    default property alias rows: line.data
    readonly property bool packs: true
    readonly property var used: [...line.children].filter(c => c.there === true)
    readonly property real wish: used.reduce((sum, c) => sum + c.wish, Math.max(0, used.length - 1) * line.spacing)
    readonly property real spare: used.length ? (width - wish) / used.length : 0
    width: parent?.width ?? 0
    height: panel?.rowTall ?? 0
    visible: used.length > 0
    Row {
        id: line
        spacing: root.panel?.gap ?? 0
    }
}
