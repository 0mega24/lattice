pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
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
    margins.bottom: Config.pieceGap
    implicitHeight: Extras.keyboardTall - Config.pieceGap
    Covers {
        name: "keyboard"
        screen: root.screen
        on: root.visible
        area: Qt.rect(0, (root.screen?.height ?? 0) - Extras.keyboardTall, root.width, Extras.keyboardTall)
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: implicitHeight + Config.pieceGap
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-keyboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property var letters: [["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"], ["a", "s", "d", "f", "g", "h", "j", "k", "l"], ["z", "x", "c", "v", "b", "n", "m"]]
    readonly property var symbolRows: [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"], ["-", "/", ":", ";", "(", ")", "$", "&", "@"], [".", ",", "?", "!", "'", "\"", "="]]
    readonly property var rows: symbols ? symbolRows : letters

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: Math.max(Config.pieceGap, (parent.width - 980) / 2)
        anchors.rightMargin: anchors.leftMargin
        spacing: Config.pieceGap

        Repeater {
            model: root.rows
            RowLayout {
                id: keyRow
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Config.pieceGap
                KeyboardKey {
                    visible: keyRow.index === 2
                    units: 1.5
                    icon: "arrow-big-up"
                    accent: root.shift
                    onPressed: root.shift = !root.shift
                }
                Repeater {
                    model: keyRow.modelData
                    KeyboardKey {
                        required property string modelData
                        label: root.shift && !root.symbols ? modelData.toUpperCase() : modelData
                        onPressed: {
                            Extras.type(label);
                            root.shift = false;
                        }
                    }
                }
                KeyboardKey {
                    visible: keyRow.index === 2
                    units: 1.5
                    icon: "delete"
                    onPressed: Extras.press("BackSpace")
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Config.pieceGap
            KeyboardKey {
                units: 1.5
                label: root.symbols ? "abc" : "?123"
                onPressed: root.symbols = !root.symbols
            }
            KeyboardKey {
                icon: "arrow-left"
                onPressed: Extras.press("Left")
            }
            KeyboardKey {
                units: 5
                label: Tr.t("keyboard.space")
                onPressed: Extras.type(" ")
            }
            KeyboardKey {
                icon: "arrow-right"
                onPressed: Extras.press("Right")
            }
            KeyboardKey {
                units: 1.5
                icon: "corner-down-left"
                accent: true
                onPressed: Extras.press("Return")
            }
            KeyboardKey {
                icon: "chevron-down"
                onPressed: Extras.keyboard = false
            }
        }
    }
}
