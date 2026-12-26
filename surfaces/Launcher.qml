import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// The launcher: one line at the bottom of the main screen, see-through to a blur of what is below it. What does
// not fit a line rises out of it as a sheet of slanted columns. ShellWindow keeps this window until `gone`.
PanelWindow {
    id: root
    property bool asked: false
    // Over one full window.
    property bool band: false
    signal gone

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    // The compositor blurs what is under quickshell-* but not under quickshell-widgets (~/.config/shale/rules.lua).
    WlrLayershell.namespace: Config.launcherBlur ? "quickshell-launcher" : "quickshell-widgets"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: asked ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onAskedChanged: asked ? leave.stop() : leave.start()
    Component.onCompleted: rise.start()
    NumberAnimation {
        id: rise
        target: line
        property: "open"
        to: 1
        duration: Motion.slow1
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.standard
    }
    SequentialAnimation {
        id: leave
        onStarted: rise.stop()
        onStopped: if (root.asked)
            rise.start()
        NumberAnimation {
            target: line
            property: "open"
            to: 0
            duration: Motion.moderate1
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.exit
        }
        ScriptAction {
            script: root.gone()
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }
    Covers {
        name: "launcher"
        screen: root.screen
        on: root.asked
        area: Qt.rect(0, line.height - line.reach, root.width, line.reach)
    }
    Binding {
        target: ShellState
        property: "listsWindows"
        value: root.asked && line.mode === "@"
    }
    Component.onDestruction: ShellState.listsWindows = false
    Covers {
        name: "peek"
        screen: root.screen
        on: root.asked && line.peek.width > 0
        area: line.peek
    }
    LauncherLine {
        id: line
        glass: root.band ? Colors.glassFull : Colors.glass
        // From one side of the screen to the other, off its bottom.
        anchors.fill: parent
        // Above the keyboard on the screen.
        anchors.bottomMargin: Config.launcherGap + (Extras.keyboard ? Extras.keyboardTall : 0)
        open: 0
    }
}
