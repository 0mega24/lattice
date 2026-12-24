pragma Singleton
import QtQuick
import Quickshell
import "../config" as Shell

// The words of the lock and the login screen, from the same files as those of the shell.
Shell.Speech {
    language: LockTheme.settings.language ?? "auto"
    shipped: Quickshell.shellDir
    own: LockTheme.configHome + "/lattice"
}
