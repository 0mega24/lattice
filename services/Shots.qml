pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// What the capture tool made last (the card in the corner), and the pictures pinned to the screen.
Singleton {
    id: root
    // kind: saved (a file, and copied), copied (only the clipboard), recorded, text (its words are copied) or blank.
    property var card: null // { file, kind, screen, stamp }
    property var pins: [] // { id, file, screen, x, y, width }: the place only for a pin made in the capture tool
    // The card has the keyboard: for a short time after a capture (Config.captureKeys), or by
    // latticectl shot-keys.
    property bool keys: false
    readonly property bool video: card?.kind === "recorded"
    readonly property string folder: card ? card.file.slice(0, card.file.lastIndexOf("/")) : ""
    // [key, label, name]
    readonly property bool filed: video || card?.kind === "saved"
    readonly property var actions: {
        const file = [["f", Tr.t("shot.folder"), "folder"], ["d", Tr.t("shot.delete"), "delete"]], shut = [["x", Tr.t("shot.close"), "close"]];
        return video ? [["o", Tr.t("shot.open"), "open"]].concat(file, shut) : [["e", Tr.t("shot.edit"), "edit"], ["p", Tr.t("shot.pin"), "pin"]].concat(reads && card?.kind !== "text" ? [["t", Tr.t("shot.text"), "text"]] : [], filed ? file : [["s", Tr.t("shot.save"), "save"]], shut);
    }
    property bool reads: false // tesseract is there
    Process {
        running: true
        command: ["sh", "-c", "command -v tesseract"]
        onExited: code => root.reads = code === 0
    }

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
        else if (name === "text") {
            // Its answer is the next card.
            Quickshell.execDetached([Config.ctl, "run", "screenshot", "text", file]);
        } else if (name === "delete")
            Quickshell.execDetached(["sh", "-c", 'gio trash -- "$1" || rm -f -- "$1"', "sh", file]);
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
    function pin(file, x, y, width) {
        const screen = Quickshell.screens.find(s => x >= s.x && x < s.x + s.width && y >= s.y && y < s.y + s.height) ?? Quickshell.screens[0];
        pins = pins.concat([
            {
                id: Date.now(),
                file,
                screen,
                x: x - screen.x,
                y: y - screen.y,
                width
            }
        ]);
    }
    function unpin(id) {
        const pin = pins.find(p => p.id === id);
        pins = pins.filter(p => p.id !== id);
        // Made for the pin alone.
        if (pin?.width)
            Quickshell.execDetached(["rm", "-f", "--", pin.file]);
    }
}
