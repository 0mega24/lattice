pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import "../services/labels.js" as Labels

// A key on every window that shows, on all displays (`latticectl labels ACTION`): the key, or a click on the label, runs the action
// on that window. Anything else closes the labels. Shale keeps its own keys, so the change to another TTY works while they show.
Scope {
    id: root
    readonly property int wide: Math.round(240 * Config.textScale)
    readonly property int tall: Math.round(44 * Config.textScale)
    // {id, screen, x, y, key, box}: as the windows were when the labels opened.
    property var labels: []

    Connections {
        target: ShellState
        function onLabelsChanged() {
            // shortcut: a window past the last key gets no label, two-key labels when 26 are too few.
            root.labels = ShellState.labels === "" ? [] : Labels.place(Shale.monitors, Shale.windows, root.wide, root.tall, Config.pieceGap).slice(0, Config.labelKeys.length).map((label, i) => Object.assign(label, {
                    key: Config.labelKeys[i],
                    box: JSON.stringify(Shale.windows[label.id]?.box)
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
                WindowKey {
                    id: label
                    required property var modelData
                    readonly property var window: Shale.windows[modelData.id] ?? null
                    visible: window !== null
                    // Its place is that of a wide one.
                    x: modelData.x - (win.area?.x ?? 0) + (root.wide - width) / 2
                    y: modelData.y - (win.area?.y ?? 0)
                    key: modelData.key
                    // A window says itself what it is; one that lies behind another in the same place does not.
                    readonly property bool shared: root.labels.some(l => l.id !== modelData.id && l.box === modelData.box)
                    width: shared ? root.wide : implicitWidth
                    picture: shared ? Spaces.iconOf(window?.app_id ?? "") || Quickshell.iconPath("application-x-executable", true) : ""
                    words: shared ? Shale.titleOf(window) || Spaces.nameOf(window?.app_id ?? "") : ""
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.choose(label.modelData)
                    }
                }
            }
        }
    }
}
