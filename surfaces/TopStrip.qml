import QtQuick
import qs.config
import qs.theme
import qs.components

// The ground of the top edge. Tiled there is none: what stands there floats on the wallpaper. In monocle it is one solid
// bar from side to side that the window joins. Where the bar hides (Config.barHide) it takes no room: it comes over the
// window while the pointer is at the top edge, and goes again.
Item {
    id: root
    property bool band: false
    property bool hides: false
    // Something else that keeps it there.
    property bool held: false
    readonly property bool there: !hides || out
    property bool out: false
    property real shown: there ? 1 : 0
    Behavior on shown {
        id: way
        Reveal {
            open: way.targetValue > 0
        }
    }
    readonly property real tall: Theme.barHeight + (band ? Theme.windowGap : 0)
    // How far what stands on it has gone up.
    readonly property real lift: -tall * (1 - shown)
    height: there ? tall : 2
    readonly property bool wanted: hides && (touch.hovered || held)
    onWantedChanged: wanted ? (rest.stop(), dwell.restart()) : (dwell.stop(), rest.restart())
    // Not for a pointer that only passes.
    Timer {
        id: dwell
        interval: Motion.moderate1
        onTriggered: root.out = true
    }
    Timer {
        id: rest
        interval: Config.hideDelay * 1000
        onTriggered: root.out = false
    }
    HoverHandler {
        id: touch
    }
    Rectangle {
        y: root.lift
        width: parent.width
        height: root.tall
        // The tone of the windows, so bar and window are one piece.
        color: Colors.alpha(Colors.raised, Config.barSolid)
        opacity: root.band || root.hides ? 1 : 0
        visible: opacity > 0 && root.shown > 0
        Behavior on opacity {
            Anim {
                duration: Motion.moderate1
            }
        }
    }
}
