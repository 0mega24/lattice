/*
 * HyprQuickFrame, adapted for Lattice on Shale: the focused screen comes from
 * HQF_SCREEN, monitor positions from Quickshell, windows from Shale, colours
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

Scope {
    id: root

    property string activeScreenName: Quickshell.env("HQF_SCREEN") || (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
    property string mode: ["region", "window", "screen"].indexOf(Quickshell.env("HQF_MODE")) !== -1 ? Quickshell.env("HQF_MODE") : "region"
    // Lattice: record turns the capture into a screen recording, run by the shell.
    property bool recording: Quickshell.env("HQF_KIND") === "record"
    // Not Qt.resolvedUrl: Quickshell blanks URLs outside the config folder.
    readonly property string shellRoot: Quickshell.shellDir.toString().replace(/^file:\/\//, "") + "/.."
    readonly property string latticectl: shellRoot + "/bin/latticectl"
    property bool tempActive: Quickshell.env("HQF_ACTION") === "temp"
    property bool editActive: Quickshell.env("HQF_ACTION") === "edit"
    property bool shareActive: Quickshell.env("HQF_ACTION") === "share"
    property int connectivityStatus: 0
    property string lastSavedPath: ""
    property string lastTimestamp: ""
    property var theme: themeObj
    property bool capturing: false
    // The selection: { x, y, width, height } in global logical pixels, over one or more screens.
    // It stays until it is taken.
    property var selection: null
    property var windows: []   // global rectangles, the topmost last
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
    function finish(rect) {
        const area = [rect.x, rect.y, rect.width, rect.height].map(v => String(Math.round(v)));
        if (!root.recording)
            return saveScreenshot(`${area[0]},${area[1]} ${area[2]}x${area[3]}`, Quickshell.screens.filter(s => Select.clip(rect, s)).length > 1);
        Quickshell.execDetached(["sh", "-c", 'sleep 0.3; exec "$0" record-rect "$@"', root.latticectl].concat(area));
        Qt.quit();
    }

    function saveScreenshot(geom, seam) {
        const picturesBase = Quickshell.env("XDG_PICTURES_DIR") || (Quickshell.env("HOME") + "/Pictures");
        const picturesDir = picturesBase + "/Screenshots";
        const timestamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd_hh-mm-ss");
        const outputPath = `${picturesDir}/screenshot-${timestamp}.png`;
        root.lastTimestamp = timestamp;
        root.lastSavedPath = root.tempActive ? "" : outputPath;
        const ePicturesDir = shellEscape(picturesDir);
        const eOutputPath = shellEscape(outputPath);
        const eGeom = shellEscape(geom);

        // With no -s, grim uses the largest scale of the screens it touches: one screen keeps its
        // own pixels, and over a seam the sharpest screen does while the others are scaled up.
        // A scaled edge is half transparent: magick closes that line and leaves the parts with no
        // screen clear.
        const grimRegion = `timeout 5 grim -l 1 -g ${eGeom}` + (seam ? " - | magick - -channel A -threshold 50% -define png:compression-level=1" : "");

        const shareCmd = "kdeconnect-cli -l | grep 'reachable' | grep -oP '[a-f0-9-]{8,}'" + " | head -1 | xargs -I{} sh -c" + " 'kdeconnect-cli -d {} --share \"$1\" && sleep 0.2" + " && kdeconnect-cli -d {} --send-clipboard' --";
        const maybeShare = escapedPath => root.shareActive ? ` && ${shareCmd} ${escapedPath}` : "";
        const shareTag = root.shareActive ? " & phone" : "";
        const mkdirCmd = `mkdir -p ${ePicturesDir}`;

        const sattyCommand = `${mkdirCmd} && ${grimRegion} - ` + `| satty --filename - --output-filename ${eOutputPath} --early-exit --init-tool brush --copy-command "wl-copy --type image/png" ` + `; if [ -f ${eOutputPath} ]; then wl-copy --type image/png < ${eOutputPath}${maybeShare(eOutputPath)}; fi`;
        const gradiaCommand = `${mkdirCmd} && ${grimRegion} ${eOutputPath} ` + `&& setsid -f sh -c "gradia ${eOutputPath} || flatpak run be.alexandervanhee.gradia ${eOutputPath}"`;
        const defaultSaveCommand = `${mkdirCmd} && ${grimRegion} ${eOutputPath} ` + `&& wl-copy --type image/png < ${eOutputPath}` + `${maybeShare(eOutputPath)} ` + `&& ${shellEscape(root.shellRoot + "/scripts/screenshot")} saved ${eOutputPath}`;
        const eTempSnip = shellEscape(Quickshell.cachePath(`snip-${timestamp}.png`));
        const tempShareCommand = `${grimRegion} ${eTempSnip} ` + `&& wl-copy --type image/png < ${eTempSnip}` + `${maybeShare(eTempSnip)} ` + `&& notify-send -a "Lattice" "Screenshot Copied" "Copied to clipboard${shareTag}"; ` + `rm -f ${eTempSnip}`;
        const tempPlainCommand = `${grimRegion} - | wl-copy --type image/png ` + `&& notify-send -a "Lattice" "Screenshot Copied" "Copied to clipboard"`;
        const defaultTempCommand = root.shareActive ? tempShareCommand : tempPlainCommand;

        let cmd;
        if (root.editActive)
            cmd = theme.annotationTool === "gradia" ? gradiaCommand : sattyCommand;
        else if (root.tempActive)
            cmd = defaultTempCommand;
        else
            cmd = defaultSaveCommand;

        root._pendingCmd = cmd;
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
        interval: 4000
        repeat: false
        onTriggered: {
            for (const w of overlayVariants.instances) {
                if (w && w.isReady)
                    return;
            }
            console.error("HyprQuickFrame: screencopy never produced a frame; exiting.");
            Qt.quit();
        }
    }

    Theme {
        id: themeObj
    }

    // Theme: the bundled theme.toml, then the Lattice palette, then ~/.config/lattice/capture.toml.
    property var tomlDefault: ({})
    property var tomlUser: ({})
    property var paletteTheme: ({})
    function applyTheme() {
        themeObj.source = Object.assign({}, tomlDefault, paletteTheme, tomlUser);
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
                    barBorder: "#00000000",
                    barText: p.foreground,
                    toggleBackground: p.surface,
                    toggleEdit: p.green,
                    toggleTemp: p.accent,
                    shareConnected: p.accent,
                    shareErrorBackground: p.red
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

    // The cursor choice of the last capture.
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/lattice/capture.json"
        printErrors: false
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: saved
            property bool cursor: false
        }
    }

    // Windows come from Shale.
    Process {
        running: true
        command: [root.shellRoot + "/scripts/shalec", "query", "--windows", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.windows = JSON.parse(text).filter(w => w.visible).map(w => w.rectangle);
                } catch (e) {
                    root.windows = [];
                }
            }
        }
    }

    Process {
        id: connectivityProcess

        command: ["sh", "-c", "timeout 5 kdeconnect-cli -l | grep 'reachable'"]
        onExited: code => {
            root.connectivityStatus = (code === 0 ? 1 : 2);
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
                onActivated: root.selection ? root.selection = null : Qt.quit()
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
                sequence: "p"
                enabled: !root.recording
                onActivated: saved.cursor = !saved.cursor
            }

            Shortcut {
                sequence: "v"
                onActivated: root.recording = !root.recording
            }

            Shortcut {
                sequence: "e"
                onActivated: {
                    root.editActive = !root.editActive;
                    if (root.editActive)
                        root.tempActive = false;
                }
            }

            Shortcut {
                sequences: ["c", "t"]
                onActivated: {
                    root.tempActive = !root.tempActive;
                    if (root.tempActive)
                        root.editActive = false;
                }
            }

            Shortcut {
                sequence: "k"
                onActivated: {
                    root.shareActive = !root.shareActive;
                    if (root.shareActive && !connectivityProcess.running && root.connectivityStatus !== 0)
                        connectivityProcess.running = true;
                }
            }

            Selector {
                id: selector

                visible: root.mode !== "screen" && overlay.isReady && !root.capturing
                anchors.fill: parent
                mode: root.mode
                windows: root.windows.map(overlay.toLocal).filter(w => w.x + w.width / 2 >= 0 && w.x + w.width / 2 < width && w.y + w.height / 2 >= 0 && w.y + w.height / 2 < height)
                sel: root.selection ? overlay.toLocal(root.selection) : null
                area: overlay.toLocal(root.recording ? overlay.modelData : Select.around(Quickshell.screens))
                guiding: overlayVariants.instances.some(o => o?.dragging)
                dimOpacity: overlay.themeRef.dimOpacity
                borderRadius: overlay.themeRef.borderRadius
                outlineThickness: overlay.themeRef.outlineThickness
                animations: overlay.themeRef.animations
                accent: overlay.themeRef.accent
                onSelected: rect => root.select(rect ? overlay.toGlobal(rect) : null, grab !== "")
                onTaken: root.take()
            }

            // Screen mode: the whole screen is the selection; a click takes it.
            Rectangle {
                visible: root.mode === "screen" && overlay.isReady && !root.capturing
                anchors.fill: parent
                color: "transparent"
                border.width: overlay.isFocused ? 3 : 0
                border.color: overlay.themeRef ? overlay.themeRef.accent : "white"
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.finish(overlay.modelData)
                }
            }

            ControlBar {
                id: segmentedControl

                visible: overlay.isFocused && overlay.isReady && !root.capturing
                opacity: selector.dragging ? 0.25 : 1
                mode: root.mode
                cursorActive: saved.cursor
                recording: root.recording
                tempActive: root.tempActive
                editActive: root.editActive
                theme: overlay.themeRef
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: overlay.themeRef ? overlay.themeRef.bottomMargin : 60
                onModeSelected: m => root.setMode(m)
                onCursorToggled: saved.cursor = !saved.cursor
                onRecordToggled: root.recording = !root.recording
                onTempToggled: {
                    root.tempActive = !root.tempActive;
                    if (root.tempActive)
                        root.editActive = false;
                }
                onEditToggled: {
                    root.editActive = !root.editActive;
                    if (root.editActive)
                        root.tempActive = false;
                }
            }

            Text {
                visible: segmentedControl.visible
                opacity: segmentedControl.opacity
                anchors.top: segmentedControl.bottom
                anchors.topMargin: 12
                anchors.horizontalCenter: parent.horizontalCenter
                text: "↵ " + (root.recording ? "record (one screen)" : "take") + "    esc " + (root.selection ? "clear, then quit" : "quit")
                color: "white"
                style: Text.Outline
                styleColor: Qt.rgba(0, 0, 0, 0.6)
                font.pixelSize: 12
                font.family: "0xProto Nerd Font Mono"
            }

            QuickToggle {
                id: shareToggleButton

                visible: overlay.isFocused && !root.capturing && root.shareActive
                active: root.shareActive
                icon: ""
                imageSource: root.connectivityStatus === 2 ? Qt.resolvedUrl("assets/icons/share-error.svg") : Qt.resolvedUrl("assets/icons/share.svg")
                iconColor: {
                    if (root.connectivityStatus === 1)
                        return overlay.themeRef.shareConnected;

                    if (root.connectivityStatus === 2)
                        return overlay.themeRef.shareErrorIcon;

                    return overlay.themeRef.sharePending;
                }
                backgroundColor: root.connectivityStatus === 2 ? overlay.themeRef.shareErrorBackground : overlay.themeRef.toggleBackground
                shadowColor: overlay.themeRef.toggleShadow
                borderWidth: 0
                pulse: root.connectivityStatus === 0
                targetX: (overlay.width + segmentedControl.width) / 2 + 15
                targetY: segmentedControl.y + segmentedControl.height / 2
                sourceX: overlay.width / 2 + segmentedControl.width / 2 - 22
                onClicked: root.shareActive = false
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
