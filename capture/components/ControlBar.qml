pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "icons.js" as Icons

// The capture bar: a picture or a recording, of what, and take it. The rest is behind Options, whose
// keys also work while they are closed.
Item {
    id: root

    property string mode: "region"
    property bool recording: false
    property bool open: false
    // [key, name, value, changed from the default]
    property var options: []
    property var theme: null
    readonly property color text: theme ? theme.barText : "white"
    readonly property color ground: theme ? theme.barBackground : "black"
    readonly property color accent: theme ? (recording ? theme.record : theme.accent) : "white"

    signal modeSelected(string mode)
    signal recordingSelected(bool on)
    signal optionPicked(string key)
    signal optionsToggled
    signal taken

    function tint(a) {
        return Qt.rgba(text.r, text.g, text.b, a);
    }

    height: 48
    width: row.implicitWidth + 12

    // Nothing under the bar is selected by a click on it.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
    }

    component Ground: Rectangle {
        radius: 14
        color: root.ground
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "#99000000"
            shadowBlur: 0.8
            shadowVerticalOffset: 4
        }
    }
    component Words: Text {
        color: root.text
        font.pixelSize: 14
        property string use: "words"
        readonly property var face: root.theme?.faces[use] ?? null
        font.family: face?.family ?? "sans"
        font.weight: face?.weight ?? Font.Normal
        font.variableAxes: face?.axes ?? ({})
        textFormat: Text.PlainText
    }
    component Key: Words {
        color: root.accent
        font.pixelSize: 11
        use: "key"
    }

    // One part: an icon or words, and its key.
    component Part: Rectangle {
        id: part
        property string icon
        property string label
        property string key
        property bool on: false
        signal clicked
        width: content.implicitWidth + 24
        height: 36
        radius: 8 // concentric: the bar's 14 minus the 6 px inset
        color: root.tint(on ? 0.14 : mouse.containsMouse ? 0.07 : 0)
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: part.clicked()
        }
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 8
            Shape {
                visible: part.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? 18 : 0
                height: 18
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: root.tint(part.on ? 1 : 0.7)
                    strokeWidth: 1.75
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    scale: Qt.size(0.75, 0.75)
                    PathSvg {
                        path: Icons.path(part.icon)
                    }
                }
            }
            Words {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                text: part.label
                color: root.tint(part.on ? 1 : 0.7)
            }
            Key {
                anchors.verticalCenter: parent.verticalCenter
                text: part.key
            }
        }
    }
    component Gap: Item {
        width: 13
        height: 36
        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 18
            color: root.tint(0.15)
        }
    }

    Ground {
        anchors.fill: parent
    }
    Row {
        id: row
        x: 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Part {
            label: "Screenshot"
            key: "c"
            on: !root.recording
            onClicked: root.recordingSelected(false)
        }
        Part {
            label: "Record"
            key: "v"
            on: root.recording
            onClicked: root.recordingSelected(true)
        }
        Gap {}
        Repeater {
            model: [["region", "crop", "r"], ["window", "app-window", "w"], ["screen", "monitor", "s"]]
            Part {
                required property var modelData
                icon: modelData[1]
                key: modelData[2]
                on: root.mode === modelData[0]
                onClicked: root.modeSelected(modelData[0])
            }
        }
        Gap {}
        Part {
            id: more
            // What is not as usual shows without opening it.
            readonly property string changed: root.options.filter(o => o[3]).map(o => o[2]).join(", ")
            label: changed || "Options"
            key: "o"
            on: root.open
            onClicked: root.optionsToggled()
        }
        Item {
            width: 4
            height: 36
        }
        Rectangle {
            width: takeRow.implicitWidth + 30
            height: 36
            radius: 8
            color: takeMouse.containsMouse ? Qt.lighter(root.accent, 1.08) : root.accent
            Row {
                id: takeRow
                anchors.centerIn: parent
                spacing: 8
                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.recording ? "Start" : "Take"
                    use: "title"
                    color: root.recording ? "#3a0d18" : root.theme?.accentText ?? "black"
                }
                Key {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "enter"
                    opacity: 0.7
                    color: root.recording ? "#3a0d18" : root.theme?.accentText ?? "black"
                }
            }
            MouseArea {
                id: takeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.taken()
            }
        }
    }

    Item {
        id: menu
        visible: opacity > 0
        opacity: root.open ? 1 : 0
        width: 300
        height: list.implicitHeight + 12
        x: Math.max(0, Math.min(root.width - width, row.x + more.x + more.width / 2 - width / 2))
        y: -height - 10 + (root.open ? 0 : 8)
        Behavior on opacity {
            NumberAnimation {
                duration: 140
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: 140
                easing.type: Easing.OutCubic
            }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
        }
        Ground {
            anchors.fill: parent
        }
        Column {
            id: list
            x: 6
            y: 6
            width: parent.width - 12
            Repeater {
                model: root.options
                Rectangle {
                    id: option
                    required property var modelData
                    width: list.width
                    height: 34
                    radius: 8
                    color: root.tint(optionMouse.containsMouse ? 0.07 : 0)
                    Key {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: option.modelData[0]
                    }
                    Words {
                        x: 34
                        anchors.verticalCenter: parent.verticalCenter
                        text: option.modelData[1]
                    }
                    Words {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: option.modelData[2]
                        color: option.modelData[3] ? root.accent : root.tint(0.6)
                    }
                    MouseArea {
                        id: optionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.optionPicked(option.modelData[0])
                    }
                }
            }
        }
    }
}
