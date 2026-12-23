/*
 * HyprQuickFrame, adapted for Lattice on Shale: the focused screen comes from
 * HQF_SCREEN, monitor positions from Quickshell, windows from HQF_WINDOWS, colours
 * from the Lattice palette. Started by `latticectl screenshot`.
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
import "components"
import "components/select.js" as Select
import "layers.js" as Layers
import "toml.js" as Toml
import "fonts.js" as Fonts

Scope {
    id: root

    property string activeScreenName: Quickshell.env("HQF_SCREEN") || (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
    property string mode: ["region", "window", "screen"].indexOf(Quickshell.env("HQF_MODE")) !== -1 ? Quickshell.env("HQF_MODE") : "region"
    // Lattice: record turns the capture into a screen recording, run by the shell.
    property bool recording: Quickshell.env("HQF_KIND") === "record"
    // Not Qt.resolvedUrl: Quickshell blanks URLs outside the config folder.
    readonly property string shellRoot: Quickshell.shellDir.toString().replace(/^file:\/\//, "") + "/.."
    readonly property string latticectl: shellRoot + "/bin/latticectl"
    readonly property bool tempActive: Quickshell.env("HQF_ACTION") === "temp" || !saved.file
    property bool editActive: Quickshell.env("HQF_ACTION") === "edit"
    property bool shareActive: Quickshell.env("HQF_ACTION") === "share"
    property int connectivityStatus: 0 // 1 a phone is there, 2 none is, 3 no kdeconnect-cli
    property bool optionsOpen: false
    readonly property var waits: [0, 3, 10]
    // Lattice: the options of this kind of capture: [key, name, value, changed].
    readonly property var options: recording ? [["a", "Sound", ({
                    none: "None",
                    system: "System",
                    mic: "Microphone",
                    both: "System and microphone"
                })[saved.sound] ?? "None", saved.sound !== "none"], ["d", "Wait first", saved.wait ? saved.wait + " s" : "No", saved.wait > 0], ["f", "Save as", saved.gif ? "GIF" : "MP4", saved.gif]] : [["p", "Pointer", saved.cursor ? "Shown" : "Hidden", saved.cursor], ["d", "Wait first", saved.wait ? saved.wait + " s" : "No", saved.wait > 0], ["k", "Keep a file", saved.file ? "Yes" : "Copy only", !saved.file], ["e", "Edit first", editActive ? "Yes" : "No", editActive]].concat(connectivityStatus === 3 ? [] : [["h", "Send to phone", !shareActive ? "No" : connectivityStatus === 2 ? "No phone found" : "Yes", shareActive]])
    function option(key) {
        const next = (list, now) => list[(list.indexOf(now) + 1) % list.length];
        if (!options.some(o => o[0] === key))
            return;
        if (key === "a")
            saved.sound = next(["none", "system", "mic", "both"], saved.sound);
        else if (key === "d")
            saved.wait = next(waits, saved.wait);
        else if (key === "f")
            saved.gif = !saved.gif;
        else if (key === "p")
            saved.cursor = !saved.cursor;
        else if (key === "k")
            saved.file = !saved.file;
        else if (key === "e")
            editActive = !editActive;
        else if (key === "h") {
            shareActive = !shareActive;
            if (shareActive && !connectivityProcess.running && connectivityStatus !== 0)
                connectivityProcess.running = true;
        }
    }
    property string lastSavedPath: ""
    property string lastTimestamp: ""
    property var theme: themeObj
    property bool capturing: false
    // The selection: { x, y, width, height } in global logical pixels, over one or more screens.
    // It stays until it is taken.
    property var selection: null
    // Every screen that is on has its picture. Only then the overlays take the keyboard.
    property bool frozen: false
    readonly property var dark: (Quickshell.env("HQF_DARK") || "").split(",")
    // Global rectangles, the topmost last, as they were when the capture began.
    readonly property var windows: JSON.parse(Quickshell.env("HQF_WINDOWS") || "[]")
    property bool overlaysVisible: true

    function parseTOML(text) {
        let result = {};
        let section = "";
        const lines = text.split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            let line = lines[i].trim();
            if (!line || line.startsWith("#"))
                continue;

            const secMatch = line.match(/^\[(\w+)\]$/);
            if (secMatch) {
                section = secMatch[1];
                continue;
            }
            const quotedMatch = line.match(/^(\w+)\s*=\s*"([^"]*)"/);
            if (quotedMatch) {
                const rawKey = quotedMatch[1];
                const key = section ? section + rawKey.charAt(0).toUpperCase() + rawKey.slice(1) : rawKey;
                result[key] = quotedMatch[2];
                continue;
            }
            const unquotedMatch = line.match(/^(\w+)\s*=\s*([^\s#]+)/);
            if (unquotedMatch) {
                const rawKey = unquotedMatch[1];
                const key = section ? section + rawKey.charAt(0).toUpperCase() + rawKey.slice(1) : rawKey;
                let val = unquotedMatch[2];
                if (val === "true") {
                    val = true;
                } else if (val === "false") {
                    val = false;
                } else {
                    const num = parseFloat(val);
                    if (!isNaN(num))
                        val = num;
                }
                result[key] = val;
                continue;
            }
        }
        return result;
    }

    function shellEscape(s) {
        return "'" + s.replace(/'/g, "'\\''") + "'";
    }

    function runPostSaveHook() {
        const hook = theme.postSaveHook;
        if (!hook || !root.lastSavedPath)
            return;

        const filePath = root.lastSavedPath;
        const fileName = filePath.substring(filePath.lastIndexOf('/') + 1);
        const dirPath = filePath.substring(0, filePath.lastIndexOf('/'));
        let cmd = hook;
        cmd = cmd.replace(/%f/g, shellEscape(filePath));
        cmd = cmd.replace(/%n/g, shellEscape(fileName));
        cmd = cmd.replace(/%d/g, shellEscape(dirPath));
        cmd = cmd.replace(/%t/g, shellEscape(root.lastTimestamp));
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    function setMode(m) {
        if (m !== "region")
            root.selection = null;
        root.mode = m;
    }
    // The recorder takes one output, so a recording keeps to the screen with most of the rectangle.
    function fit(rect) {
        return rect && root.recording ? Select.oneScreen(rect, Quickshell.screens) : rect;
    }
    onRecordingChanged: root.selection = fit(root.selection)
    function select(rect, adjusted) {
        if (root.capturing)
            return;
        // A moved or resized window is a region.
        if (adjusted)
            root.mode = "region";
        // A drag is held in its screen already, and starts with a rectangle of no size.
        root.selection = adjusted ? rect : fit(rect);
    }
    // Take the selection; with none, the window under the pointer or the screen, by mode.
    function take() {
        if (root.capturing)
            return;
        const overlay = overlayVariants.instances.find(o => o.modelData.name === root.activeScreenName) ?? overlayVariants.instances[0];
        const r = root.selection ?? (root.mode === "screen" ? overlay.modelData : fit(overlay.hovered));
        const least = root.recording ? 8 : 2;
        if (r && r.width >= least && r.height >= least)
            finish(r);
    }

    // Lattice: the end of every selection (global logical pixels). A recording hands the
    // area to the shell's recorder once this overlay is gone.
    property var waiting: null
    function finish(rect) {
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
            return saveScreenshot(`${area[0]},${area[1]} ${area[2]}x${area[3]}`, Quickshell.screens.filter(s => Select.clip(rect, s)).length > 1);
        Quickshell.execDetached(["sh", "-c", 'sleep 0.3; exec "$0" record-rect "$@"', root.latticectl].concat(area, [saved.sound, saved.gif ? "gif" : "mp4"]));
        Qt.quit();
    }
    Countdown {
        id: countdown
        screen: Quickshell.screens.find(s => s.name === root.activeScreenName) ?? Quickshell.screens[0]
        theme: root.theme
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

    function saveScreenshot(geom, seam) {
        const dir = root.settings.screenshotFolder || (Quickshell.env("XDG_PICTURES_DIR") || Quickshell.env("HOME") + "/Pictures") + "/Screenshots";
        const timestamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd_hh-mm-ss");
        // A copy without a file stays readable for the card until the next one.
        const file = root.tempActive ? (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shell-screenshot-last.png" : `${dir}/screenshot-${timestamp}.png`;
        root.lastTimestamp = timestamp;
        root.lastSavedPath = root.tempActive ? "" : file;
        const helper = shellEscape(root.latticectl) + " run screenshot", out = shellEscape(file);

        // With no -s, grim uses the largest scale of the screens it touches: one screen keeps its
        // own pixels, and over a seam the sharpest screen does while the others are scaled up.
        // A scaled edge is half transparent: magick closes that line and leaves the parts with no
        // screen clear. The frozen screen has the pointer in it already.
        const grim = `timeout 5 grim ${root.waiting && saved.cursor ? "-c " : ""}-l 1 -g ${shellEscape(geom)}` + (seam ? " - | magick - -channel A -threshold 50% -define png:compression-level=1" : "") + ` ${out}`;
        const copy = `wl-copy --type image/png < ${out}`;
        const share = root.shareActive ? ` && { id=$(kdeconnect-cli -a --id-only | head -n 1); [ -z "$id" ] || { kdeconnect-cli -d "$id" --share ${out} && kdeconnect-cli -d "$id" --send-clipboard; } || true; }` : "";
        const tool = shellEscape(theme.annotationTool || root.settings.captureEditor || "satty");
        const last = root.editActive ? `${helper} edit ${out} ${tool}` : `${helper} ${root.tempActive ? "copied" : "saved"} ${out}`;

        root._pendingCmd = `mkdir -p ${shellEscape(file.slice(0, file.lastIndexOf("/")))} && ${grim} && ${copy}${share} && ${last}`;
        root.capturing = true;
        captureDelayTimer.start();
        if (root.editActive)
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
        connectivityProcess.running = true;
        readyWatchdog.start();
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
            console.error("HyprQuickFrame: screencopy never produced a frame; exiting.");
            Qt.quit();
        }
    }

    Theme {
        id: themeObj
        given: Fonts.faces(root.settings)
    }
    FontLoader {
        source: "file://" + Quickshell.shellDir + "/../fonts/Recursive.ttf"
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

    // Theme: the bundled theme.toml, then the Lattice palette, then ~/.config/lattice/capture.toml.
    property var tomlDefault: ({})
    property var tomlUser: ({})
    property var paletteTheme: ({})
    function applyTheme() {
        themeObj.source = Object.assign({}, tomlDefault, {
            dimOpacity: settings.captureDim
        }, paletteTheme, tomlUser);
    }
    FileView {
        path: Quickshell.shellDir.toString().replace(/^file:\/\//, "") + "/theme.toml"
        printErrors: false
        onLoaded: {
            root.tomlDefault = root.parseTOML(text());
            root.applyTheme();
        }
    }
    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/lattice/capture.toml"
        printErrors: false
        onLoaded: {
            root.tomlUser = root.parseTOML(text());
            root.applyTheme();
        }
    }
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/lattice/state.json"
        printErrors: false
        onLoaded: {
            try {
                const p = JSON.parse(text()).palette ?? {};
                root.paletteTheme = {
                    accent: p.accent,
                    accentText: p.onAccent,
                    barBackground: p.surface ? p.surface + "f2" : undefined,
                    barText: p.foreground,
                    record: p.red
                };
                for (const k of Object.keys(root.paletteTheme))
                    if (root.paletteTheme[k] === undefined)
                        delete root.paletteTheme[k];
                root.applyTheme();
            } catch (e) {}
        }
    }

    Process {
        id: screenshotProcess

        running: false
        onExited: code => {
            if (code !== 0)
                console.error("Screenshot pipeline failed with exit code:", code);
            else
                root.runPostSaveHook();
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
            property bool file: true
            property bool gif: false
            property int wait: 0
            property string sound: "none"
        }
    }

    Process {
        id: connectivityProcess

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
            property bool isFocused: modelData.name === root.activeScreenName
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
            Shortcut {
                sequence: "Escape"
                onActivated: root.optionsOpen ? root.optionsOpen = false : root.selection ? root.selection = null : Qt.quit()
            }
            Shortcut {
                sequence: "q"
                onActivated: Qt.quit()
            }

            Shortcut {
                sequence: "r"
                onActivated: root.setMode("region")
            }

            Shortcut {
                sequence: "w"
                onActivated: root.setMode("window")
            }

            Shortcut {
                sequence: "s"
                onActivated: root.setMode("screen")
            }

            Shortcut {
                sequences: ["Return", "Enter"]
                onActivated: root.take()
            }

            Shortcut {
                sequence: "c"
                onActivated: root.recording = false
            }

            Shortcut {
                sequence: "v"
                onActivated: root.recording = true
            }

            Shortcut {
                sequence: "o"
                onActivated: root.optionsOpen = !root.optionsOpen
            }

            Repeater {
                model: ["a", "d", "e", "f", "h", "k", "p"]
                Item {
                    id: optionKey
                    required property string modelData
                    Shortcut {
                        sequence: optionKey.modelData
                        onActivated: root.option(optionKey.modelData)
                    }
                }
            }

            Selector {
                id: selector

                visible: root.mode !== "screen" && overlay.isReady && !root.capturing
                anchors.fill: parent
                mode: root.mode
                windows: root.windows.map(overlay.toLocal).filter(w => Select.clip(w, {
                        x: 0,
                        y: 0,
                        width: width,
                        height: height
                    }))
                sel: root.selection ? overlay.toLocal(root.selection) : null
                area: overlay.toLocal(root.recording ? overlay.modelData : Select.around(Quickshell.screens))
                guiding: overlayVariants.instances.some(o => o?.dragging)
                face: overlay.themeRef.faces.code ?? null
                dimOpacity: overlay.themeRef.dimOpacity
                borderRadius: overlay.themeRef.borderRadius
                outlineThickness: overlay.themeRef.outlineThickness
                animations: overlay.themeRef.animations
                accent: root.recording ? overlay.themeRef.record : overlay.themeRef.accent
                onSelected: rect => root.select(rect ? overlay.toGlobal(rect) : null, grab !== "")
                onTaken: root.take()
            }

            // Screen mode: the whole screen is the selection; a click takes it.
            Rectangle {
                visible: root.mode === "screen" && overlay.isReady && !root.capturing
                anchors.fill: parent
                color: "transparent"
                border.width: overlay.isFocused ? 3 : 0
                border.color: root.recording ? overlay.themeRef.record : overlay.themeRef.accent
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.finish(overlay.modelData)
                }
            }

            ControlBar {
                visible: overlay.isFocused && overlay.isReady && !root.capturing
                opacity: selector.dragging ? 0.25 : 1
                mode: root.mode
                recording: root.recording
                options: root.options
                open: root.optionsOpen
                theme: overlay.themeRef
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: overlay.themeRef ? overlay.themeRef.bottomMargin : 60
                onModeSelected: m => root.setMode(m)
                onRecordingSelected: on => root.recording = on
                onOptionPicked: key => root.option(key)
                onOptionsToggled: root.optionsOpen = !root.optionsOpen
                onTaken: root.take()
            }

            // Without a hardware cursor the live pointer is part of the screen: hide it from the capture.
            MouseArea {
                visible: root.capturing
                anchors.fill: parent
                cursorShape: Qt.BlankCursor
            }

            Item {
                visible: !root.capturing
                anchors.fill: parent
                z: 999

                HoverHandler {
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
}
