pragma Singleton
import QtQuick
import Quickshell
import qs.config

// What the capture tool made last (the card in the corner), and the pictures pinned to the screen.
Singleton {
    id: root
    // kind: saved (a file, and copied), copied (only the clipboard) or recorded.
    property var card: null // { file, kind, screen, stamp }
    property var pins: [] // { id, file, screen }
    // The card has the keyboard: for a short time after a capture (Config.captureKeys), or by
    // latticectl shot-keys.
    property bool keys: false
    readonly property bool video: card?.kind === "recorded"
    readonly property string folder: card ? card.file.slice(0, card.file.lastIndexOf("/")) : ""
    readonly property string said: !card ? "" : card.kind === "copied" ? "Copied" : (video ? "Saved in " : "Copied, and saved in ") + folder.split("/").pop()
    // [key, label, name]
    readonly property var actions: video ? [["o", "Open", "open"], ["f", "Folder", "folder"], ["x", "Close", "close"]] : [["e", "Edit", "edit"], ["p", "Pin", "pin"], card?.kind === "copied" ? ["s", "Save", "save"] : ["f", "Folder", "folder"], ["x", "Close", "close"]]

    // Answers whether the card shows: the script sends a notification when not.
    function show(file, kind) {
        if (Config.captureCard <= 0)
            return false;
        keys = Config.captureKeys > 0;
        card = {
            file,
            kind,
            screen: ShellState.screenOr(null),
            stamp: Date.now()
        };
        return true;
    }
    function run(name) {
        if (!card)
            return;
        const file = card.file;
        if (name === "edit")
            Quickshell.execDetached([Config.ctl, "run", "screenshot", "edit", file, Config.captureEditor]);
        else if (name === "open")
            Quickshell.execDetached(["xdg-open", file]);
        else if (name === "folder")
            Quickshell.execDetached(["xdg-open", folder]);
        else if (name === "save")
            Quickshell.execDetached(["env", "SCREENSHOT_DIR=" + Config.screenshotFolder, Config.ctl, "run", "screenshot", "keep", file]);
        else if (name === "pin")
            pins = pins.concat([
                {
                    id: Date.now(),
                    file,
                    screen: card.screen
                }
            ]);
        keys = false;
        card = null;
    }
    function unpin(id) {
        pins = pins.filter(p => p.id !== id);
    }
}
