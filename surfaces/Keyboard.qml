pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// On-screen keyboard. It never takes keyboard focus, so keys go to the
// focused window through wtype.
PanelWindow {
    id: root
    property bool shift: false
    property bool symbols: false
    anchors {
        bottom: true
        left: true
        right: true
    }
    margins.bottom: 8
    implicitHeight: 268
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: implicitHeight + 8
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-keyboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property var letters: [["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"], ["a", "s", "d", "f", "g", "h", "j", "k", "l"], ["z", "x", "c", "v", "b", "n", "m"]]
    readonly property var symbolRows: [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"], ["-", "/", ":", ";", "(", ")", "$", "&", "@"], [".", ",", "?", "!", "'", "\"", "="]]
    readonly property var rows: symbols ? symbolRows : letters

    component Key: Rectangle {
        id: key
        property string label
        property string glyph: ""
        property real units: 1
        property bool accent: false
        signal pressed
        Layout.fillWidth: true
        Layout.preferredWidth: units * 100
        Layout.fillHeight: true
        radius: Theme.radiusRow
        color: accent ? Colors.accent : Colors.layer3
        Label {
            anchors.centerIn: parent
            visible: key.glyph === ""
            text: key.label
            font.pixelSize: Theme.textLarge
            color: key.accent ? Colors.onAccent : Colors.ink
        }
        Glyph {
            anchors.centerIn: parent
            visible: key.glyph !== ""
            text: key.glyph
            size: 20
            color: key.accent ? Colors.onAccent : Colors.ink
        }
        StateLayer {
            tint: key.accent ? Colors.onAccent : Colors.ink
            onPressed: key.pressed()
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: Math.max(8, (parent.width - 980) / 2)
        anchors.rightMargin: anchors.leftMargin
        radius: Theme.radiusPanel
        color: Colors.alpha(Colors.ground, Math.max(0.85, Config.panelOpacity))
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6
            Repeater {
                model: root.rows
                RowLayout {
                    id: keyRow
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6
                    Key {
                        visible: keyRow.index === 2
                        units: 1.5
                        glyph: "󰘲"
                        accent: root.shift
                        onPressed: root.shift = !root.shift
                    }
                    Repeater {
                        model: keyRow.modelData
                        Key {
                            required property string modelData
                            label: root.shift && !root.symbols ? modelData.toUpperCase() : modelData
                            onPressed: {
                                Extras.type(label);
                                root.shift = false;
                            }
                        }
                    }
                    Key {
                        visible: keyRow.index === 2
                        units: 1.5
                        glyph: "󰭜"
                        onPressed: Extras.press("BackSpace")
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6
                Key {
                    units: 1.5
                    label: root.symbols ? "abc" : "?123"
                    onPressed: root.symbols = !root.symbols
                }
                Key {
                    glyph: "󰁍"
                    onPressed: Extras.press("Left")
                }
                Key {
                    units: 5
                    label: "space"
                    onPressed: Extras.type(" ")
                }
                Key {
                    glyph: "󰁔"
                    onPressed: Extras.press("Right")
                }
                Key {
                    units: 1.5
                    glyph: "󰌑"
                    accent: true
                    onPressed: Extras.press("Return")
                }
                Key {
                    glyph: "󰌐"
                    onPressed: Extras.keyboard = false
                }
            }
        }
    }
}
