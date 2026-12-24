pragma Singleton
import QtQuick
import Quickshell

// The words of the lock and the login screen, from the same files as those of the shell.
Speech {
    language: LockTheme.settings.language ?? "auto"
    shipped: Quickshell.shellDir + "/.."
    own: LockTheme.configHome + "/lattice"
}
