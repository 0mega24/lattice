import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme

// The launcher: one line at the bottom of the main screen, see-through to a blur of what is below it. What does
// not fit a line rises out of it as a sheet of slanted columns. ShellWindow keeps this window until `gone`.
PanelWindow {
    id: root
    property bool asked: false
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
        duration: Motion.moderate2
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.enter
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
            duration: Motion.fast2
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
    LauncherLine {
        id: line
        // From one side of the screen to the other, off its bottom.
        anchors.fill: parent
        anchors.bottomMargin: Config.launcherGap
        open: 0
    }
}
