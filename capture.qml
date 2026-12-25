/*
 * The screenshot tool, from HyprQuickFrame. Started by `latticectl screenshot`, which says in LATTICE_SCREEN, LATTICE_MODE and
 * LATTICE_KIND where the focus is and what to do, in LATTICE_WINDOWS where the windows are and in LATTICE_DARK which screens are
 * off. Colors come from the palette of the shell.
 *
 * Copyright (c) 2026 Ronin-CK
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "capture/components"
import "config" as Shell
import "capture/components/select.js" as Select
import "config/layers.js" as Layers
import "config/toml.js" as Toml
import "config/fonts.js" as Fonts

Scope {
    id: root

    property string activeScreenName: Quickshell.env("LATTICE_SCREEN") || (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
    // Lattice: record turns the capture into a screen recording, run by the shell.
    property bool recording: Quickshell.env("LATTICE_KIND") === "record"
    // Not Qt.resolvedUrl: Quickshell blanks URLs outside the config folder.
    readonly property string shellRoot: Quickshell.shellDir.toString().replace(/^file:\/\//, "")
    readonly property string latticectl: shellRoot + "/bin/latticectl"
    property int connectivityStatus: 0 // 1 a phone is there, 2 none is, 3 no kdeconnect-cli
    property bool reads: false // tesseract is there
    // What to do with the selection: [key, words, off]. The first one is what enter does.
    readonly property var acts: {
        if (recording)
            return [["s", tr.t("capture.start")], ["v", tr.t("capture.photo")]];
        const save = ["s", tr.t("shot.save")], copy = ["c", tr.t("capture.copy")];
        const all = (settings.captureEnter === "copy" ? [copy, save] : [save, copy]).concat([["e", tr.t("shot.edit")], ["p", tr.t("shot.pin")]]);
        if (reads)
            all.push(["t", tr.t("shot.text")]);
        all.push(["v", tr.t("capture.video")]);
        if (connectivityStatus !== 3)
            all.push(["h", connectivityStatus === 2 ? tr.t("capture.noPhone") : tr.t("capture.phone"), connectivityStatus === 2]);
        return all;
    }
    // The options, which are remembered: [key, words, not as usual].
    readonly property var facts: {
        const wait = ["w", saved.wait ? tr.t("capture.delay", {
                n: saved.wait
            }) : tr.t("capture.noDelay"), saved.wait > 0];
        return recording ? [["a", tr.t("capture.sound." + saved.sound), saved.sound !== "none"], ["f", saved.gif ? "GIF" : "MP4", saved.gif], wait] : [["m", saved.cursor ? tr.t("capture.pointer") : tr.t("capture.noPointer"), saved.cursor], wait];
    }
    function press(key) {
        const next = (list, now) => list[(list.indexOf(now) + 1) % list.length];
        if (capturing)
            return;
        if (key === "v")
            recording = !recording;
        else if (key === "q")
            Qt.quit();
        else if (key === "w")
            saved.wait = next([0, 3, 10], saved.wait);
        else if (key === "m" && !recording)
            saved.cursor = !saved.cursor;
        else if (key === "a" && recording)
            saved.sound = next(["none", "system", "mic", "both"], saved.sound);
        else if (key === "f" && recording)
            saved.gif = !saved.gif;
        else if (acts.some(a => a[0] === key && !a[2]))
            take(key);
    }
    property var theme: themeObj
    property bool capturing: false
    // The selection: { x, y, width, height } in global logical pixels, over one or more screens.
    // It stays until it is taken.
    property var selection: null
    // Every screen that is on has its picture. Only then the overlays take the keyboard.
    property bool frozen: false
    readonly property var dark: (Quickshell.env("LATTICE_DARK") || "").split(",")
    // Global rectangles, the topmost last, as they were when the capture began.
    readonly property var windows: JSON.parse(Quickshell.env("LATTICE_WINDOWS") || "[]")
    property bool overlaysVisible: true
    readonly property bool drawing: overlayVariants.instances.some(o => o?.dragging)

    function shellEscape(s) {
        return "'" + s.replace(/'/g, "'\\''") + "'";
    }

    // The recorder takes one output, so a recording keeps to the screen with most of the rectangle.
    function fit(rect) {
        return rect && root.recording ? Select.oneScreen(rect, Quickshell.screens) : rect;
    }
    onRecordingChanged: root.selection = fit(root.selection)
    readonly property var overlay: overlayVariants.instances.find(o => o.modelData.name === activeScreenName) ?? overlayVariants.instances[0]
    function select(rect, adjusted) {
        // A drag is held in its screen already, and starts with a rectangle of no size.
        if (!capturing)
            selection = adjusted ? rect : fit(rect);
    }
    function selectScreen() {
        const s = overlay.modelData;
        select({
            x: s.x,
            y: s.y,
            width: s.width,
            height: s.height
        }, false);
    }
    // The next window, the one on top first.
    function nextWindow(step) {
        const n = windows.length, now = windows.findIndex(w => selection && ["x", "y", "width", "height"].every(k => w[k] === selection[k]));
        if (n)
            select(windows[now < 0 ? n - 1 : (now - step + n) % n], false);
    }
    // The arrows move the selection, with shift its lower right corner; ctrl makes the step one pixel.
    function nudge(dx, dy, sized) {
        if (selection)
            select(Select.drag(selection, sized ? "br" : "move", dx, dy, recording ? Select.home(selection, Quickshell.screens) : Select.around(Quickshell.screens)), true);
    }
    // Do it with the selection; with none, with the window under the pointer, or the screen.
    function take(key) {
        if (capturing)
            return;
        const r = selection ?? fit(overlay.hovered) ?? overlay.modelData;
        const least = recording ? 8 : 2;
        if (r.width >= least && r.height >= least)
            finish(r, key ?? acts[0][0]);
    }

    // Lattice: the end of every selection (global logical pixels). A recording hands the
    // area to the shell's recorder once this overlay is gone.
    property var waiting: null
    property string act: "s"
    function finish(rect, key) {
        root.act = key;
        if (saved.wait > 0) {
            // The frozen screen goes, and the live one is taken after the wait.
            root.capturing = true;
            root.waiting = rect;
            root.overlaysVisible = false;
            countdown.left = saved.wait;
            return;
        }
        perform(rect);
    }
    function perform(rect) {
        const area = [rect.x, rect.y, rect.width, rect.height].map(v => String(Math.round(v)));
        if (!root.recording)
            return saveScreenshot(area, `${area[0]},${area[1]} ${area[2]}x${area[3]}`, Quickshell.screens.filter(s => Select.clip(rect, s)).length > 1);
        Quickshell.execDetached(["sh", "-c", 'sleep 0.3; exec "$0" record-rect "$@"', root.latticectl].concat(area, [saved.sound, saved.gif ? "gif" : "mp4"]));
        Qt.quit();
    }
    Countdown {
        id: countdown
        screen: Quickshell.screens.find(s => s.name === root.activeScreenName) ?? Quickshell.screens[0]
        theme: root.theme
        hint: tr.t("capture.cancel")
        onCancelled: Qt.quit()
    }
    Timer {
        interval: 1000
        repeat: true
        running: countdown.left > 0
        onTriggered: {
            countdown.left--;
            if (countdown.left === 0)
                gone.start();
        }
    }
    Timer {
        id: gone
        interval: 120
        onTriggered: root.perform(root.waiting)
    }

    function saveScreenshot(area, geom, seam) {
        const dir = root.settings.screenshotFolder || (Quickshell.env("XDG_PICTURES_DIR") || Quickshell.env("HOME") + "/Pictures") + "/Screenshots";
        const timestamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd_hh-mm-ss");
        const runtime = Quickshell.env("XDG_RUNTIME_DIR") || "/tmp", kept = ["s", "e", "h"].includes(root.act);
        // A copy without a file stays readable for the card until the next one, a pin as long as it is there.
        const file = kept ? `${dir}/screenshot-${timestamp}.png` : root.act === "p" ? `${runtime}/shell-pin-${Date.now()}.png` : `${runtime}/shell-screenshot-last.png`;
        const helper = shellEscape(root.latticectl) + " run screenshot", out = shellEscape(file);

        // With no -s, grim uses the largest scale of the screens it touches: one screen keeps its
        // own pixels, and over a seam the sharpest screen does while the others are scaled up.
        // A scaled edge is half transparent: magick closes that line and leaves the parts with no
        // screen clear. The frozen screen has the pointer in it already.
        const grim = `timeout 5 grim ${root.waiting && saved.cursor ? "-c " : ""}-l 1 -g ${shellEscape(geom)}` + (seam ? " - | magick - -channel A -threshold 50% -define png:compression-level=1" : "") + ` ${out}`;
        const copy = `wl-copy --type image/png < ${out}`;
        const share = `id=$(kdeconnect-cli -a --id-only | head -n 1); [ -z "$id" ] || { kdeconnect-cli -d "$id" --share ${out} && kdeconnect-cli -d "$id" --send-clipboard; } || true`;
        const tool = shellEscape(root.settings.captureEditor || "satty");
        const last = ({
                s: `${copy} && ${helper} saved ${out}`,
                c: `${copy} && ${helper} copied ${out}`,
                e: `${helper} edit ${out} ${tool} && ${helper} saved ${out}`,
                h: `${copy} && { ${share}; } && ${helper} saved ${out}`,
                t: `${helper} text ${out}`,
                p: `${shellEscape(root.latticectl)} pin ${out} ${area.slice(0, 3).join(" ")}`
            })[root.act];

        root._pendingCmd = `mkdir -p ${shellEscape(file.slice(0, file.lastIndexOf("/")))} && ${grim} && ${last}`;
        root.capturing = true;
        captureDelayTimer.start();
        if (root.act === "e" || root.act === "t")
            hideOverlaysTimer.start();
    }

    property string _pendingCmd: ""

    Timer {
        id: captureDelayTimer
        interval: 100
        repeat: false
        onTriggered: {
            screenshotProcess.command = ["sh", "-c", root._pendingCmd];
            screenshotProcess.running = true;
        }
    }

    Timer {
        id: hideOverlaysTimer
        interval: 300
        repeat: false
        onTriggered: root.overlaysVisible = false
    }

    Component.onCompleted: {
        readyWatchdog.start();
        if (Quickshell.env("LATTICE_MODE") === "screen")
            selectScreen();
        else if (Quickshell.env("LATTICE_MODE") === "window")
            nextWindow(1);
    }

    Timer {
        id: readyWatchdog
        // Only for a capture that is broken: a slow screen gets its time.
        interval: 15000
        repeat: false
        onTriggered: {
            for (const w of overlayVariants.instances) {
                if (w && w.isReady) {
                    root.frozen = true; // Escape must work all the same
                    return;
                }
            }
            console.error("capture: no picture of the screen came; it ends.");
            Qt.quit();
        }
    }

    Theme {
        id: themeObj
        faces: Fonts.faces(root.settings)
    }
    Instantiator {
        model: Fonts.files
        FontLoader {
            required property string modelData
            source: "file://" + Quickshell.shellDir + "/fonts/" + modelData
        }
    }

    // Lattice: the shell's settings, in the layers of config/Config.qml.
    component Data: FileView {
        property var values: ({})
        printErrors: false
        blockLoading: true
        onLoaded: {
            try {
                values = path.toString().endsWith(".toml") ? Toml.read(text()).data : JSON.parse(text());
            } catch (e) {
                console.warn("capture:", path, "unreadable:", e);
            }
        }
    }
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/lattice/"
    readonly property var settings: Array.isArray(schemaFile.values) ? Layers.layer(schemaFile.values, Quickshell.env("HOME"), ...[defaultsFile, userFile, fixedFile].map(f => Toml.settings(schemaFile.values, f.values))) : ({})
    onSettingsChanged: applyTheme()
    Shell.Speech {
        id: tr
        language: root.settings.language ?? "auto"
        shipped: root.shellRoot
        own: root.configDir.replace(/\/$/, "")
    }
    Data {
        id: schemaFile
        path: root.shellRoot + "/data/settings.json"
    }
    Data {
        id: defaultsFile
        path: root.configDir + "defaults.toml"
    }
    Data {
        id: userFile
        path: root.configDir + "config.toml"
    }
    Data {
        id: fixedFile
        path: root.configDir + "fixed.toml"
    }

    // Theme: the settings, then the palette of the shell.
    property var paletteTheme: ({})
    function applyTheme() {
        themeObj.source = Object.assign({
            dimOpacity: settings.captureDim,
            wordSize: settings.captureWords
        }, paletteTheme);
    }
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/lattice/state.json"
        printErrors: false
        onLoaded: {
            try {
                const p = JSON.parse(text()).palette ?? {};
                // The words are always on a dark screen, in light mode too.
                const lead = p.accent ? Qt.color(p.accent) : null;
                root.paletteTheme = lead ? {
                    accent: Qt.hsla(Math.max(0, lead.hslHue), Math.min(0.85, lead.hslSaturation * 1.5), 0.76, 1)
                } : ({});
                root.applyTheme();
            } catch (e) {
                console.warn("capture: state.json unreadable:", e);
            }
        }
    }

    Process {
        id: screenshotProcess

        running: false
        onExited: code => {
            if (code !== 0) {
                console.error("Screenshot pipeline failed with exit code:", code);
                Quickshell.execDetached(["notify-send", "-a", "Screenshot", "--", tr.t("shot.failed")]);
            }
            Qt.quit();
        }

        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text.trim())
                    console.log(this.text);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text.trim())
                    console.warn(this.text);
            }
        }
    }

    // The options of the last capture.
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/lattice/capture.json"
        printErrors: false
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: saved
            property bool cursor: false
            property bool gif: false
            property int wait: 0
            property string sound: "none"
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v tesseract"]
        onExited: code => root.reads = code === 0
    }
    Process {
        running: true
        command: ["sh", "-c", "command -v kdeconnect-cli >/dev/null || exit 3; timeout 5 kdeconnect-cli -a --id-only | grep -q ."]
        onExited: code => {
            root.connectivityStatus = code === 0 ? 1 : code === 3 ? 3 : 2;
        }
    }

    Variants {
        id: overlayVariants
        model: Quickshell.screens

        FreezeScreen {
            id: overlay

            required property var modelData
            property var themeRef: root.theme
            targetScreen: modelData
            takesKeys: root.frozen
            onIsReadyChanged: if (overlayVariants.instances.every(o => o?.isReady || root.dark.includes(o?.modelData.name)))
                root.frozen = true
            readonly property var hovered: selector.hover ? toGlobal(selector.hover) : null
            readonly property bool dragging: selector.dragging
            function shift(r, dx, dy) {
                return {
                    x: r.x + dx,
                    y: r.y + dy,
                    width: r.width,
                    height: r.height
                };
            }
            function toLocal(r) {
                return shift(r, -modelData.x, -modelData.y);
            }
            function toGlobal(r) {
                return shift(r, modelData.x, modelData.y);
            }
            visible: root.overlaysVisible
            cursor: saved.cursor
            Item {
                focus: true
                Keys.onPressed: event => {
                    const shift = event.modifiers & Qt.ShiftModifier, step = event.modifiers & Qt.ControlModifier ? 1 : 10;
                    const way = ({
                            [Qt.Key_Left]: [-step, 0],
                            [Qt.Key_Right]: [step, 0],
                            [Qt.Key_Up]: [0, -step],
                            [Qt.Key_Down]: [0, step]
                        })[event.key];
                    event.accepted = true;
                    if (way)
                        root.nudge(way[0], way[1], shift);
                    else if (event.key === Qt.Key_Escape && root.selection)
                        root.selection = null;
                    else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q)
                        Qt.quit();
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        root.take();
                    else if (event.key === Qt.Key_Space)
                        root.selectScreen();
                    else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
                        root.nextWindow(event.key === Qt.Key_Tab ? 1 : -1);
                    else if (!event.isAutoRepeat)
                        root.press(event.text.toLowerCase());
                }
            }

            Selector {
                id: selector

                visible: overlay.isReady && !root.capturing
                anchors.fill: parent
                windows: root.windows.map(overlay.toLocal).filter(w => Select.clip(w, {
                        x: 0,
                        y: 0,
                        width,
                        height
                    }))
                sel: root.selection ? overlay.toLocal(root.selection) : null
                area: overlay.toLocal(root.recording ? overlay.modelData : Select.around(Quickshell.screens))
                guiding: root.drawing
                dimOpacity: overlay.themeRef.dimOpacity
                animations: !root.settings.reduceMotion
                accent: root.recording ? overlay.themeRef.record : "white"
                onSelected: rect => root.select(rect ? overlay.toGlobal(rect) : null, grab !== "")
                onTaken: root.take()
                onLeave: Qt.quit()
            }

            // On the screen that has most of the selection.
            // Words on the selection itself: it is as dark as the rest then, and only its corners show it.
            Rectangle {
                anchors.fill: parent
                visible: choices.visible && choices.inside
                color: "black"
                opacity: overlay.themeRef.dimOpacity
            }
            Choices {
                id: choices
                anchors.fill: parent
                visible: part !== null && overlay.isReady && !root.capturing
                part: root.selection && Select.home(root.selection, Quickshell.screens).name === overlay.modelData.name ? Select.clip(overlay.toLocal(root.selection), {
                    x: 0,
                    y: 0,
                    width,
                    height
                }) : null
                whole: root.selection
                pixels: Math.max(1, ...Quickshell.screens.filter(s => root.selection && Select.clip(root.selection, s)).map(s => s.devicePixelRatio))
                acts: root.acts
                facts: root.facts
                drawing: root.drawing
                recording: root.recording
                theme: overlay.themeRef
                onPicked: key => root.press(key)
            }

            // Without a hardware cursor the live pointer is part of the screen: hide it from the capture.
            MouseArea {
                visible: root.capturing
                anchors.fill: parent
                cursorShape: Qt.BlankCursor
            }

            // In the window itself: an item over the words would keep the pointer from them.
            HoverHandler {
                enabled: !root.capturing
                onPointChanged: {
                    root.activeScreenName = overlay.modelData.name;
                    if (!selector.grab) {
                        selector.mouseX = point.position.x;
                        selector.mouseY = point.position.y;
                    }
                }
            }
        }
    }
}
