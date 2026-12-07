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

Scope {
    id: root

    property string activeScreenName: Quickshell.env("HQF_SCREEN") || (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
    property string mode: ["region", "window", "screen"].indexOf(Quickshell.env("HQF_MODE")) !== -1 ? Quickshell.env("HQF_MODE") : "region"
    // Lattice: record turns the capture into a screen recording, run by the shell.
    property bool recording: Quickshell.env("HQF_KIND") === "record"
    // Not Qt.resolvedUrl: Quickshell blanks URLs outside the config folder.
    readonly property string latticectl: Quickshell.shellDir.toString().replace(/^file:\/\//, "") + "/../bin/latticectl"
    property bool tempActive: Quickshell.env("HQF_ACTION") === "temp"
    property bool editActive: Quickshell.env("HQF_ACTION") === "edit"
    property bool shareActive: Quickshell.env("HQF_ACTION") === "share"
    property int connectivityStatus: 0
    property string lastSavedPath: ""
    property string lastTimestamp: ""
    property var theme: themeObj
    property bool capturing: false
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

    function grimGeometry(x, y, width, height, screenName) {
        const target = Quickshell.screens.find(s => s.name === screenName) ?? Quickshell.screens[0];
        const mx = target.x;
        const my = target.y;
        return `${Math.round(x + mx)},${Math.round(y + my)} ${Math.round(width)}x${Math.round(height)}`;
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

    // Lattice: the end of every selection. A recording hands the area (global
    // logical pixels) to the shell's recorder once this overlay is gone.
    function finish(x, y, width, height, screenName) {
        if (!root.recording)
            return saveScreenshot(x, y, width, height, screenName);
        const target = Quickshell.screens.find(s => s.name === screenName) ?? Quickshell.screens[0];
        const area = [x + target.x, y + target.y, width, height].map(v => String(Math.round(v)));
        Quickshell.execDetached(["sh", "-c", 'sleep 0.3; exec "$0" record-rect "$@"', root.latticectl].concat(area));
        Qt.quit();
    }
    function screenOf(overlay) {
        const name = root.activeScreenName || overlay.modelData.name;
        return Quickshell.screens.find(s => s.name === name) ?? overlay.modelData;
    }

    function saveScreenshot(x, y, width, height, screenName) {
        const geom = grimGeometry(x, y, width, height, screenName);
        const picturesBase = Quickshell.env("XDG_PICTURES_DIR") || (Quickshell.env("HOME") + "/Pictures");
        const picturesDir = picturesBase + "/Screenshots";
        const timestamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd_hh-mm-ss");
        const outputPath = `${picturesDir}/screenshot-${timestamp}.png`;
        root.lastTimestamp = timestamp;
        root.lastSavedPath = root.tempActive ? "" : outputPath;
        const ePicturesDir = shellEscape(picturesDir);
        const eOutputPath = shellEscape(outputPath);
        const eGeom = shellEscape(geom);

        const grimRegion = `timeout 5 grim -l 1 -g ${eGeom}`;

        const shareCmd = "kdeconnect-cli -l | grep 'reachable' | grep -oP '[a-f0-9-]{8,}'" + " | head -1 | xargs -I{} sh -c" + " 'kdeconnect-cli -d {} --share \"$1\" && sleep 0.2" + " && kdeconnect-cli -d {} --send-clipboard' --";
        const maybeShare = escapedPath => root.shareActive ? ` && ${shareCmd} ${escapedPath}` : "";
        const shareTag = root.shareActive ? " & phone" : "";
        const mkdirCmd = `mkdir -p ${ePicturesDir}`;

        const sattyCommand = `${mkdirCmd} && ${grimRegion} - ` + `| satty --filename - --output-filename ${eOutputPath} --early-exit --init-tool brush --copy-command "wl-copy --type image/png" ` + `; if [ -f ${eOutputPath} ]; then wl-copy --type image/png < ${eOutputPath}${maybeShare(eOutputPath)}; fi`;
        const gradiaCommand = `${mkdirCmd} && ${grimRegion} ${eOutputPath} ` + `&& setsid -f sh -c "gradia ${eOutputPath} || flatpak run be.alexandervanhee.gradia ${eOutputPath}"`;
        const defaultSaveCommand = `${mkdirCmd} && ${grimRegion} ${eOutputPath} ` + `&& wl-copy --type image/png < ${eOutputPath}` + `${maybeShare(eOutputPath)} ` + `&& notify-send -a "Lattice" -i ${eOutputPath} ` + `-h string:image-path:${eOutputPath} "Screenshot Saved" ` + `"Saved to ${picturesDir}"`;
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
            visible: root.overlaysVisible
            Shortcut {
                sequences: ["Escape", "q"]
                onActivated: Qt.quit()
            }

            Shortcut {
                sequence: "r"
                onActivated: root.mode = "region"
            }

            Shortcut {
                sequence: "w"
                onActivated: root.mode = "window"
            }

            Shortcut {
                sequence: "s"
                onActivated: root.mode = "screen"
            }

            // Screen mode: Enter (or a click, below) takes the screen under the pointer.
            Shortcut {
                sequences: ["Return", "Enter"]
                enabled: root.mode === "screen"
                onActivated: {
                    const mon = root.screenOf(overlay);
                    root.finish(0, 0, mon.width, mon.height, mon.name);
                }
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

            RegionSelector {
                id: regionSelector

                visible: root.mode === "region" && overlay.isReady && !root.capturing
                anchors.fill: parent
                dimOpacity: overlay.themeRef.dimOpacity
                borderRadius: overlay.themeRef.borderRadius
                outlineThickness: overlay.themeRef.outlineThickness
                globalAnimations: overlay.themeRef.animations
                onRegionSelected: (x, y, width, height) => {
                    root.finish(x, y, width, height, overlay.modelData.name);
                }
            }

            WindowSelector {
                id: windowSelector

                visible: root.mode === "window" && !root.capturing
                anchors.fill: parent
                screen: overlay.modelData
                dimOpacity: overlay.themeRef.dimOpacity
                borderRadius: overlay.themeRef.borderRadius
                outlineThickness: overlay.themeRef.outlineThickness
                animateSelection: overlay.themeRef.animations
                onRegionSelected: (x, y, width, height) => {
                    root.finish(x, y, width, height, overlay.modelData.name);
                }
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
                    onClicked: root.finish(0, 0, overlay.width, overlay.height, overlay.modelData.name)
                }
            }

            ControlBar {
                id: segmentedControl

                visible: overlay.isFocused && overlay.isReady && !root.capturing
                mode: root.mode
                recording: root.recording
                tempActive: root.tempActive
                editActive: root.editActive
                theme: overlay.themeRef
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: overlay.themeRef ? overlay.themeRef.bottomMargin : 60
                onModeSelected: m => root.mode = m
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

            Item {
                visible: !root.capturing
                anchors.fill: parent
                z: 999

                HoverHandler {
                    onPointChanged: {
                        root.activeScreenName = overlay.modelData.name;
                        if (root.mode === "region" && !regionSelector.pressed) {
                            regionSelector.mouseX = point.position.x;
                            regionSelector.mouseY = point.position.y;
                        }
                        if (root.mode === "window" && !windowSelector.pressed) {
                            windowSelector.mouseX = point.position.x;
                            windowSelector.mouseY = point.position.y;
                        }
                    }
                }
            }
        }
    }
}
