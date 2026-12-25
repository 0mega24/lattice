import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// How busy the machine was in the last 80 s, as a landscape on the wallpaper: its
// area is behind the wallpaper's subject, its line in front. A band and not a whole screen, for the
// memory; it redraws once per reading, every 2 s.
PanelWindow {
    id: win
    readonly property bool open: DeepClock.screen !== null && Config.loadLayer !== "off" && (Widgets.editing || Config.desktopWidgets === "always" || (Config.desktopWidgets === "desktop" && !Shale.coveredOn(DeepClock.screen.name)))
    readonly property bool cut: behind.ready

    screen: DeepClock.screen ?? Quickshell.screens[0]
    visible: DeepClock.screen !== null && face.opacity > 0
    implicitHeight: Math.max(1, Math.round((screen?.height ?? 1) * Math.min(1, Config.loadBase + Config.loadHeight)))
    anchors {
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    mask: Region {}
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Uses {
        on: win.open
        count: by => SystemStats.users += by
    }

    Item {
        id: face
        anchors.fill: parent
        opacity: win.open && line !== "" && !Wallpapers.changing ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.slow1
            }
        }

        // The busiest part at each point, or the processor.
        readonly property var values: {
            const all = Config.loadSource === "processor" ? [SystemStats.history.cpu ?? []] : SystemStats.loads.map(l => SystemStats.history[l.key] ?? []);
            const n = SystemStats.points;
            // From zero until there are 80 s of readings.
            return all.some(h => h.length > 1) ? Array.from({
                length: n
            }, (_, i) => Math.max(0, ...all.map(h => h[h.length - n + i] ?? 0))) : [];
        }
        readonly property real step: width / (SystemStats.points - 1)
        // Where 0 % is.
        readonly property real zero: height - Math.min(height, (win.screen?.height ?? 1) * Config.loadBase)
        // Rounded: the curve goes through the middle of each two readings.
        readonly property string line: {
            const v = values, n = v.length, edge = Config.loadStroke + 1;
            if (n < 2)
                return "";
            const x = i => i * step, y = i => zero - edge - (zero - 2 * edge) * Math.min(1, v[i] / 100);
            let p = `${x(0)} ${y(0)}`;
            for (let i = 1; i < n - 1; i++)
                p += ` Q ${x(i)} ${y(i)} ${(x(i) + x(i + 1)) / 2} ${(y(i) + y(i + 1)) / 2}`;
            return p + ` L ${x(n - 1)} ${y(n - 1)}`;
        }

        Shape {
            id: area
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    y1: 0
                    y2: face.height
                    GradientStop {
                        position: 0
                        color: Colors.alpha(Colors.accent, Config.loadOpacity)
                    }
                    GradientStop {
                        position: 1
                        color: Colors.alpha(Colors.accent, 0)
                    }
                }
                PathSvg {
                    path: face.line ? `M 0 ${face.height} L ${face.line} L ${face.width} ${face.height} Z` : ""
                }
            }
        }
        ShaderEffectSource {
            id: flat
            sourceItem: area
            hideSource: win.cut
            visible: false
        }
        Behind {
            id: behind
            anchors.fill: parent
            on: Config.loadLayer !== "front" && Config.loadLayer !== "off"
            by: DeepClock.mapOf(Config.loadLayer)
            source: flat
            screen: win.screen
            readonly property real share: win.height / Math.max(1, win.screen?.height ?? 1)
            place: Qt.vector4d(0, 1 - share, 1, share)
        }
        Shape {
            anchors.fill: parent
            visible: Config.loadStroke > 0
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Colors.accent
                strokeWidth: Config.loadStroke
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathSvg {
                    path: face.line ? "M " + face.line : ""
                }
            }
        }
    }
}
