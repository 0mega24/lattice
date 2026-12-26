pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "lock"

ShellRoot {
    id: root
    property bool suspendPending: Quickshell.env("QS_SUSPEND_AFTER_LOCK") === "1"
    // Shale's primary monitor carries the prompt; other screens stay dark.
    readonly property string primaryScreen: Quickshell.env("QS_LOCK_PRIMARY") || ""
    // Underscan of the primary: left, top, right, bottom.
    readonly property var insets: (Quickshell.env("QS_LOCK_INSETS") || "").split(",").map(Number)
    property bool leaving: false
    // The machine is about to sleep and waits for this lock: no snapshot of the desktop.
    readonly property bool hurried: Quickshell.env("QS_LOCK_INSTANT") === "1"
    // No way in.
    property bool instant: suspendPending || hurried
    property var surfaces: []
    Component.onCompleted: Quickshell.watchFiles = false
    // For programs that dim with the lock, such as the lights of a keyboard: written as the fade starts, in and out.
    function announce(locked, at) {
        fading.setText(JSON.stringify({
            locked: locked,
            at: Math.round(at),
            duration: locked && instant ? 0 : LockTheme.slow
        }) + "\n");
    }
    FileView {
        id: fading
        path: LockTheme.stateHome + "/lattice/lock.json"
        printErrors: false
    }
    LockBackdrop {
        id: backdrop
        screens: LockTheme.picture || root.hurried ? [] : Quickshell.screens.filter(s => !root.primaryScreen || s.name === root.primaryScreen)
    }
    LockContext {
        id: lockContext
        onUnlocked: {
            const act = action;
            action = "";
            if (act === "") {
                root.leaving = true;
                leave.start();
                return;
            }
            // The session stays locked, also when the machine refuses.
            Quickshell.execDetached(["sh", "-c", ({
                        suspend: LockTheme.suspendCommand,
                        restart: "loginctl reboot",
                        logout: "loginctl terminate-session \"$XDG_SESSION_ID\"",
                        poweroff: "loginctl poweroff"
                    })[act]]);
            Qt.callLater(begin);
        }
    }
    WlSessionLock {
        id: lock
        locked: backdrop.ready
        onSecureChanged: {
            if (secure)
                lockContext.begin();
            if (secure && root.suspendPending) {
                root.suspendPending = false;
                suspendDelay.start();
            }
        }
        WlSessionLockSurface {
            id: surface
            color: LockTheme.background
            // The other screens are plain from the start.
            readonly property bool covered: !primary || scene.covered
            Component.onCompleted: {
                if (root.instant && root.surfaces.length === 0)
                    root.announce(true, Date.now());
                root.surfaces.push(surface);
            }
            Component.onDestruction: root.surfaces = root.surfaces.filter(s => s !== surface)
            readonly property bool primary: !root.primaryScreen || (surface.screen !== null && surface.screen.name === root.primaryScreen)
            LockSurface {
                id: scene
                anchors.fill: parent
                anchors.leftMargin: root.insets[0] || 0
                anchors.topMargin: root.insets[1] || 0
                anchors.rightMargin: root.insets[2] || 0
                anchors.bottomMargin: root.insets[3] || 0
                visible: surface.primary
                context: lockContext
                instant: root.instant
                leaving: root.leaving
                onFading: at => {
                    if (surface.primary)
                        root.announce(!leaving, at);
                }
                snapshot: surface.screen ? (backdrop.snapshots[surface.screen.name] || "") : ""
            }
        }
    }
    // A timer, so that the way out never depends on an animation.
    Timer {
        id: leave
        interval: LockTheme.slow
        onTriggered: {
            lock.locked = false;
            Qt.quit();
        }
    }
    // Long enough for the desktop to be out of focus in the frame that is still there after sleep.
    Timer {
        id: suspendDelay
        interval: 400
        onTriggered: {
            if (lock.secure)
                Quickshell.execDetached(["sh", "-c", LockTheme.suspendCommand]);
        }
    }
    IpcHandler {
        target: "lock"
        function suspend(): void {
            if (lock.secure)
                suspendDelay.start();
            else
                root.suspendPending = true;
        }
        function status(): string {
            if (root.leaving)
                return "leaving";
            return lock.secure && root.surfaces.every(s => s.covered) ? "locked" : "locking";
        }
        // For sleep-lock, which asks until the answer is "locked".
        function sleep(): string {
            root.instant = true;
            backdrop.ready = true;
            return status();
        }
    }
}
