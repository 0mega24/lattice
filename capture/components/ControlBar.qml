import QtQuick
import QtQuick.Effects

// Lattice: the capture bar. Left, what to capture (region, window, screen);
// then record, which turns the capture into a screen recording; then the
// options of a screenshot (show the pointer, edit it, copy only), which hide while recording.
Rectangle {
    id: root

    property string mode: "region"
    property bool recording: false
    property bool cursorActive: false
    property bool editActive: false
    property bool tempActive: false
    property var theme: null
    readonly property color text: theme ? theme.barText : "white"
    readonly property color red: "#ffa0b6"

    signal modeSelected(string mode)
    signal recordToggled
    signal cursorToggled
    signal editToggled
    signal tempToggled

    height: 44
    width: row.implicitWidth + 8
    radius: 12
    color: theme ? theme.barBackground : "transparent"
    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: "#99000000"
        shadowBlur: 0.8
        shadowVerticalOffset: 4
    }
    Behavior on width {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    // One segment: an icon, a label and its key. `on` fills it.
    component Segment: Rectangle {
        id: seg
        property string icon
        property string label
        property string key
        property bool on: false
        property color fill: root.theme ? root.theme.accent : "white"
        property color onText: root.theme ? root.theme.accentText : "black"
        signal clicked
        width: content.implicitWidth + 24
        height: 36
        radius: 8 // concentric: the bar's 12 minus the 4 px inset
        color: on ? fill : hover.hovered ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: 140
            }
        }
        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: seg.clicked()
        }
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: seg.icon + "  " + seg.label
                color: seg.on ? seg.onText : root.text
                font.weight: seg.on ? Font.Bold : Font.Medium
                font.pixelSize: 14
                font.family: "0xProto Nerd Font Propo"
            }
            KeyChip {
                anchors.verticalCenter: parent.verticalCenter
                key: seg.key
                active: seg.on
                theme: root.theme
            }
        }
    }
    // A thin rule between groups, with room on both sides.
    component Gap: Item {
        width: 17
        height: 36
        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 20
            color: root.text
            opacity: 0.15
        }
    }

    Row {
        id: row
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Segment {
            icon: "󰒉"
            label: "Region"
            key: "r"
            on: root.mode === "region"
            onClicked: root.modeSelected("region")
        }
        Segment {
            icon: "󱂬"
            label: "Window"
            key: "w"
            on: root.mode === "window"
            onClicked: root.modeSelected("window")
        }
        Segment {
            icon: "󰍹"
            label: "Screen"
            key: "s"
            on: root.mode === "screen"
            onClicked: root.modeSelected("screen")
        }
        Gap {}
        Segment {
            icon: "󰑊"
            label: "Record"
            key: "v"
            on: root.recording
            fill: root.red
            onText: "#3a0d18"
            onClicked: root.recordToggled()
        }
        Gap {
            visible: !root.recording
        }
        Segment {
            visible: !root.recording
            icon: "󰇀"
            label: "Cursor"
            key: "p"
            on: root.cursorActive
            onClicked: root.cursorToggled()
        }
        Segment {
            visible: !root.recording
            icon: "󰏫"
            label: "Edit"
            key: "e"
            on: root.editActive
            onClicked: root.editToggled()
        }
        Segment {
            visible: !root.recording
            icon: "󰅇"
            label: "Copy only"
            key: "c"
            on: root.tempActive
            onClicked: root.tempToggled()
        }
    }
}
