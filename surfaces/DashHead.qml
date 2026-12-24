pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.components

// The first line of an open piece: its name, large, the pages it has when they do not fit beside each other, and a word about it.
Upright {
    id: root
    property string name
    property string about
    // [[key, name], ...] and which one shows; none, and there are no pages to choose.
    property var pages: []
    property string page
    signal chosen(string name)
    readonly property real k: Config.textScale
    height: Math.round(40 * k)
    DashText {
        id: title
        width: Math.min(implicitWidth, parent.width)
        height: parent.height
        text: root.name
        weight: Font.Bold
        font.pixelSize: Math.round(28 * root.k)
    }
    Row {
        id: choice
        x: title.width + 14 * root.k
        height: parent.height
        spacing: 2
        Repeater {
            model: root.pages
            Rectangle {
                id: one
                required property var modelData
                readonly property bool on: modelData[1] === root.page
                anchors.verticalCenter: parent.verticalCenter
                width: words.implicitWidth + 20 * root.k
                height: Math.round(30 * root.k)
                radius: Theme.radiusBar
                color: on ? Colors.glassChosen : Colors.alpha(Colors.accent, touch.containsMouse ? 0.16 : 0)
                Behavior on color {
                    ColorAnimation {
                        duration: Motion.fast2
                    }
                }
                DashText {
                    id: words
                    anchors.centerIn: parent
                    text: Tr.has("dash.page." + one.modelData[1]) ? Tr.t("dash.page." + one.modelData[1]) : one.modelData[1]
                    weight: one.on ? Font.Bold : Font.Normal
                    opacity: ShellState.altHeld ? 0 : 1
                    color: one.on ? Colors.glassInk : Colors.glassDim
                }
                DashText {
                    anchors.centerIn: parent
                    visible: ShellState.altHeld
                    use: "key"
                    text: one.modelData[0]
                    color: Colors.glassBright
                }
                MouseArea {
                    id: touch
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.chosen(one.modelData[1])
                }
            }
        }
    }
    DashText {
        x: parent.width - width
        width: Math.max(0, Math.min(implicitWidth, parent.width - choice.x - choice.width - 12 * root.k))
        visible: width > 40
        height: parent.height
        text: root.about
        color: Colors.glassDim
    }
}
