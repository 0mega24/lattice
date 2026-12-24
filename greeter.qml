pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "lock"
import "services" as Shell

// The login screen: greetd's compositor runs only this (spec/decisions/0003-greeter.md).
// QS_GREETER_USER logs in, QS_GREETER_SESSION is the command it starts, and QS_GREETER_RUN gets
// the files `ready` (the prompt is on screen) and `ok` (greetd took the session).
// Exit without `ok` (also F1) means: give the host's text login.
ShellRoot {
    id: root
    readonly property string run: Quickshell.env("QS_GREETER_RUN") || ""
    property string primaryName: ""
    property bool asked: false
    // The first screen when the primary one is off or unknown: the prompt is never nowhere.
    readonly property var primary: Quickshell.screens.find(s => s.name === primaryName) ?? Quickshell.screens[0] ?? null
    Component.onCompleted: Quickshell.watchFiles = false

    // One FileView per file: a write right after a `path` change is dropped.
    component Marker: FileView {
        required property string name
        path: root.run === "" ? "" : root.run + "/" + name
        blockWrites: true
        printErrors: false
    }
    Marker {
        id: readyFile
        name: "ready"
    }
    Marker {
        id: okFile
        name: "ok"
    }
    Shell.Stream {
        onReceived: message => {
            if (message.type !== "full")
                return;
            root.primaryName = Object.values(message.monitors).find(s => s.primary)?.connector ?? "";
            root.asked = true;
        }
    }
    // Without an answer the prompt comes on the first screen.
    Timer {
        running: !root.asked
        interval: 1000
        onTriggered: root.asked = true
    }
    GreeterContext {
        id: greeter
        user: Quickshell.env("QS_GREETER_USER") || ""
        session: (Quickshell.env("QS_GREETER_SESSION") || "").split(" ")
        onLaunched: {
            okFile.setText("1\n");
            Qt.quit();
        }
    }
    Variants {
        model: root.asked ? Quickshell.screens : []
        PanelWindow {
            id: window
            required property var modelData
            readonly property bool primary: modelData === root.primary
            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: LockTheme.background
            WlrLayershell.namespace: "quickshell-greeter"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            onBackingWindowVisibleChanged: if (backingWindowVisible && primary)
                readyFile.setText("1\n")
            LockSurface {
                anchors.fill: parent
                context: greeter
                greeter: true
                prompt: window.primary
            }
            Shortcut {
                sequence: "F1"
                context: Qt.ApplicationShortcut
                onActivated: Qt.exit(1)
            }
        }
    }
}
