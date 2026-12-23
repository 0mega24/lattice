pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components
import "../services/labels.js" as Labels

// A key on every window that shows, on all screens (`latticectl labels ACTION`): the key, or a click on
// the label, runs the action on that window. Anything else closes the labels. Shale keeps its own keys, so
// the change to another TTY works while they show.
Scope {
    id: root
    readonly property int labelWidth: 220
    readonly property int labelHeight: 44
    // {id, screen, x, y, key}: as the windows were when the labels opened.
    property var labels: []

    Connections {
        target: ShellState
        function onLabelsChanged() {
            // shortcut: a window past the last key gets no label, two-key labels when 26 are too few.
            root.labels = ShellState.labels === "" ? [] : Labels.place(Shale.monitors, Shale.windows, root.labelWidth, root.labelHeight, Theme.gap).slice(0, Config.labelKeys.length).map((label, i) => Object.assign(label, {
                    key: Config.labelKeys[i]
                }));
            if (root.labels.length === 0)
                ShellState.labels = "";
        }
    }
    function choose(label) {
        const words = ShellState.labels.split(" ").filter(w => w !== "");
        // Shale waits with a focus change until the labels have let the keyboard go.
        if (label)
            Shale.run(words.map(w => w.replace("{}", label.id)));
        ShellState.labels = "";
    }

    Variants {
        model: root.labels.length > 0 ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            readonly property var area: Shale.screenFor(modelData.name)?.area ?? null
            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-labels"
            WlrLayershell.keyboardFocus: ShellState.sameScreen(modelData, ShellState.screenOr(null)) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: root.choose(null)
            }
            Item {
                focus: true
                Keys.onPressed: event => {
                    event.accepted = true;
                    // The modifiers of the bind that opened the labels can still be down.
                    if (![Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R].includes(event.key))
                        root.choose(root.labels.find(l => l.key.toLowerCase() === event.text.toLowerCase()));
                }
            }
            Repeater {
                model: root.labels.filter(l => l.screen === win.modelData.name)
                Rectangle {
                    id: label
                    required property var modelData
                    readonly property var window: Shale.windows[modelData.id] ?? null
                    readonly property var entry: DesktopEntries.heuristicLookup(window?.app_id ?? "")
                    visible: window !== null
                    x: modelData.x - (win.area?.x ?? 0)
                    y: modelData.y - (win.area?.y ?? 0)
                    width: root.labelWidth
                    height: root.labelHeight
                    radius: Theme.radiusRow
                    color: Colors.layer1
                    border.width: Config.focusWidth
                    border.color: Colors.accent
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.choose(label.modelData)
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10
                        Label {
                            Layout.minimumWidth: 20
                            text: label.modelData.key.toUpperCase()
                            use: "key"
                            font.pixelSize: Theme.textBody * 1.6
                            color: Colors.accent
                        }
                        AppIcon {
                            visible: source !== ""
                            size: 18
                            source: Quickshell.iconPath(label.entry?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                        }
                        Label {
                            Layout.fillWidth: true
                            text: Shale.titleOf(label.window) || label.entry?.name || (label.window?.app_id ?? "")
                            textFormat: Text.PlainText
                            font.pixelSize: Theme.textSmall
                        }
                    }
                }
            }
        }
    }
}
