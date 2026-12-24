pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// One shell per screen. Namespaces keep the old "quickshell-" prefix so the
// Shale rules for blur and animation (~/.config/shale/rules.lua) still match.
Scope {
    id: scope
    required property var modelData
    readonly property var screen: modelData
    readonly property bool here: ShellState.sameScreen(ShellState.screen, screen)
    readonly property string panel: polkitHere ? "polkit" : here && ShellState.panel !== "launcher" ? ShellState.panel : ""
    readonly property bool polkitHere: (ShellState.polkit?.isActive ?? false) && ShellState.sameScreen(screen, ShellState.screenOr(null))
    // The bar takes no room here and comes over the window at the top edge.
    readonly property bool hides: Config.barHide.includes("monocle") && band || Config.barHide.includes("side") && !Shale.isPrimary(screen.name)
    readonly property bool interactive: panel !== ""
    // Something is open on another screen: a click here closes it.
    readonly property bool elsewhere: !here && ShellState.panel !== "" && !polkitHere
    // These take the whole screen; the others grow in the PanelHost.
    readonly property bool wide: panel === "widgets"
    readonly property bool primary: ShellState.sameScreen(screen, ShellState.screenOr(null))
    readonly property var activeToplevel: ToplevelManager.activeToplevel
    readonly property bool band: Config.barStyle === "band" || (Config.barStyle === "auto" && Shale.monocleFor(screen.name))
    readonly property bool fullscreenHere: (activeToplevel?.fullscreen ?? false) && (activeToplevel?.screens ?? []).some(s => s.name === screen.name)

    // Reserves the bar's height so tiled windows start below it.
    PanelWindow {
        screen: scope.screen
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Theme.barHeight
        // A gapless monocle window starts after the gap as well, where a tiled one starts.
        exclusiveZone: scope.hides ? 0 : scope.band ? Theme.barHeight + Theme.windowGap : Theme.barHeight
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "quickshell-spacer"
        WlrLayershell.layer: WlrLayer.Bottom
    }

    // Marks the recorded region while wf-recorder runs; takes no input.
    PanelWindow {
        screen: scope.screen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        visible: Recorder.recording
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-recording"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        RecordingOverlay {
            readonly property var content: Shale.contentFor(scope.screen)
            anchors.fill: parent
            capture: Qt.rect(Recorder.region.x - scope.screen.x - content.x, Recorder.region.y - scope.screen.y - content.y, Recorder.region.width, Recorder.region.height)
            active: Recorder.recording
        }
    }

    // It stays until its pieces are back in the bar.
    LazyLoader {
        id: overview
        readonly property bool asked: ShellState.overview && ShellState.sameScreen(scope.screen, ShellState.overviewScreen)
        onAskedChanged: if (asked)
            active = true
        Workspaces {
            screen: scope.screen
            bar: bar
            asked: overview.asked
            onGone: overview.active = false
        }
    }

    // A window of its own, over everything, on the main screen. It stays until it has gone down again.
    LazyLoader {
        id: launcher
        readonly property bool asked: ShellState.panel === "launcher" && !(ShellState.polkit?.isActive ?? false) && Shale.isPrimary(scope.screen.name)
        onAskedChanged: if (asked)
            active = true
        Launcher {
            screen: scope.screen
            asked: launcher.asked
            onGone: launcher.active = false
        }
    }

    Dock {
        screen: scope.screen
    }

    Keyboard {
        screen: scope.screen
        visible: Extras.keyboard && scope.primary
    }

    // Resting the pointer on the right edge opens the level meters.
    PanelWindow {
        screen: scope.screen
        anchors.right: true
        implicitWidth: 2
        implicitHeight: Math.round(scope.screen.height * 0.4)
        visible: !scope.interactive && !scope.fullscreenHere
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-edge"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onContainsMouseChanged: containsMouse ? dwell.restart() : dwell.stop()
        }
        Timer {
            id: dwell
            interval: 180
            onTriggered: {
                ShellState.screen = scope.screen;
                ShellState.edgeOpen = true;
            }
        }
    }

    PanelWindow {
        id: win
        screen: scope.screen
        anchors {
            top: true
            left: true
            right: true
        }
        // Full height only while something below the bar is shown; the size
        // changes when a panel opens or closes, never per animation frame.
        // Room for the open song is always there, so it never resizes the window.
        readonly property bool tall: scope.interactive || scope.elsewhere || host.visible || edge.visible
        implicitHeight: tall ? scope.screen.height : Math.round(island.deep) + 16
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        visible: !scope.fullscreenHere || scope.interactive
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-main"
        WlrLayershell.keyboardFocus: scope.interactive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        mask: Region {
            item: scope.interactive || scope.elsewhere ? everything : scope.hides ? strip : bar
            Region {
                item: island.visible ? island.pieces : null
            }
            Region {
                item: edge.visible ? edge : null
            }
        }

        IdleInhibitor {
            window: win
            enabled: ShellState.caffeine && scope.primary
        }

        Item {
            id: everything
            width: win.width
            height: scope.screen.height
            focus: true
            Keys.onReleased: event => {
                if (event.key === Qt.Key_Alt)
                    ShellState.altHeld = false;
                host.handleRelease(event);
            }
            Keys.onPressed: event => {
                ShellState.altHeld = event.key === Qt.Key_Alt || (event.modifiers & Qt.AltModifier) !== 0;
                if (event.key === Qt.Key_Escape) {
                    if (scope.polkitHere)
                        ShellState.polkit.flow?.cancelAuthenticationRequest();
                    else
                        ShellState.close();
                    event.accepted = true;
                    return;
                }
                if (scope.wide ? full.item?.handleKey(event) : host.handleKey(event)) {
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Backspace) {
                    ShellState.close();
                    event.accepted = true;
                }
            }
            Connections {
                target: scope
                function onPanelChanged() {
                    if (scope.panel !== "")
                        everything.forceActiveFocus();
                    else
                        ShellState.altHeld = false;
                }
            }

            // Below everything else: a click that no panel, bar or island takes closes the panel.
            MouseArea {
                anchors.fill: parent
                enabled: (scope.interactive || scope.elsewhere) && !scope.polkitHere
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: ShellState.close()
            }
            // The rest of the screen steps back behind the dashboard. Shale blurs below each pixel that is there, however thin (GlassRule), so
            // a fade would blur the screen at once: it comes down with the band.
            Rectangle {
                width: parent.width
                height: parent.height * host.band
                visible: height > 0 && opacity > 0
                opacity: Config.dashboardDim
                color: Colors.veil
            }
            Loader {
                id: full
                anchors.fill: parent
                active: false
                // It stays until its lines are back in the bar.
                readonly property bool wanted: scope.wide
                onWantedChanged: if (wanted)
                    active = true
                sourceComponent: widgetEditor
            }
            Component {
                id: widgetEditor
                WidgetEditor {
                    shown: scope.wide
                    onOutChanged: if (out === 0 && !shown)
                        full.active = false
                    screen: scope.screen
                }
            }
            TopStrip {
                id: strip
                opacity: 1 - host.veiled
                width: parent.width
                band: scope.band
                hides: scope.hides
                held: island.mode !== "clock" || scope.interactive || overview.asked
            }
            Bar {
                id: bar
                opacity: 1 - host.veiled
                y: strip.lift
                width: parent.width
                screen: scope.screen
                island: island
                band: scope.band || scope.hides
                out: host.out
                opened: overview.item?.out ?? false
            }
            Island {
                id: island
                opacity: 1 - host.veiled
                anchors.horizontalCenter: parent.horizontalCenter
                y: Theme.barInset
                solid: scope.band || scope.hides
                lift: strip.lift
                room: Math.min(bar.rightStart, host.reach) - bar.width / 2 - Theme.barInset - bar.beside
                given: host.band
                show: (bar.set.center ?? []).includes("island")
                around: [].concat(bar.set.left ?? [], bar.set.center ?? [], bar.set.right ?? [])
                visible: show
                screen: scope.screen
            }
            PanelHost {
                id: host
                anchors.fill: parent
                panel: scope.wide ? "" : scope.panel
                bar: bar
                island: island
                // The ribbons cover the bar too.
                z: atEdge || shown === "controls" || whole ? 1 : 0
            }
            EdgeLevels {
                id: edge
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                open: ShellState.edgeOpen && scope.here && !scope.interactive
            }
        }
    }
}
