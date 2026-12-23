pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Lock, suspend and leaving the session. The lock runs as its own process
// (lock/, started by `latticectl lock`), so a shell crash never unlocks.
Singleton {
    readonly property string ctl: Config.ctl

    function lock() {
        ShellState.close();
        Quickshell.execDetached([ctl, "lock"]);
    }
    function suspend() {
        ShellState.close();
        Quickshell.execDetached([ctl, "suspend"]);
    }
    function logout() {
        Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"$XDG_SESSION_ID\""]);
    }
    function reboot() {
        Quickshell.execDetached(["loginctl", "reboot"]);
    }
    function poweroff() {
        Quickshell.execDetached(["loginctl", "poweroff"]);
    }
}
