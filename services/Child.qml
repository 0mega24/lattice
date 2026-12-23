import Quickshell
import Quickshell.Io
import qs.config

// A program that runs as long as the shell does (`run`: its command). The kernel ends it with the
// shell, however that ends: one that waits for news would stay, and keep the old session open.
Process {
    property var run: []
    command: [Config.ctl, "run", "child", String(Quickshell.processId), ...run]
}
