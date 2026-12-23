import Quickshell
import Quickshell.Io
import qs.config

// A program that runs as long as the shell does, or for minutes (`run`: its command). The kernel ends
// it with the shell, however that ends: it would stay, and keep the old session open.
Process {
    property var run: []
    command: [Config.ctl, "run", "child", String(Quickshell.processId), ...run]
}
