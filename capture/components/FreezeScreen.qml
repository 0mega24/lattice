/*
 * This file contains code based on "HyprQuickshot"
 * Original Author: JamDon2 (Copyright 2025)
 * Licensed under the MIT License.
 *
 * Modifications and other code: Copyright (c) 2026 Ronin-CK
 *
 * Copyright (c) 2025 JamDon2
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy
 * of this software and associated documentation files (the "Software"), to deal
 * in the Software without restriction, including without limitation the rights
 * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 * copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in all
 * copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
 * SOFTWARE.
 */

import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    property var targetScreen: Quickshell.screens[0]
    // Lattice: the screen is frozen twice, without and with the pointer, so it can be switched later.
    property bool cursor: false
    // Both frames: this window must not draw over the screen before the second one is taken.
    property bool isReady: plain.hasContent && pointer.hasContent
    property alias contentItem: root.contentItem

    screen: targetScreen
    exclusionMode: ExclusionMode.Ignore
    // Lattice: a namespace with no blur rule in Shale, so the frozen frame stays sharp.
    WlrLayershell.namespace: "quickshell-screenshot"
    WlrLayershell.layer: WlrLayer.Overlay
    // Lattice: Shale gives OnDemand layers no keyboard until clicked, so the keys did nothing. Not before all
    // screens are frozen: a scratchpad window hides when it loses the keyboard, and the picture needs it.
    property bool takesKeys: false
    WlrLayershell.keyboardFocus: takesKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    ScreencopyView {
        id: plain
        captureSource: root.targetScreen
        anchors.fill: parent
        opacity: root.isReady ? 1 : 0
        z: -1
    }
    ScreencopyView {
        id: pointer
        captureSource: root.targetScreen
        paintCursor: true
        anchors.fill: parent
        opacity: root.isReady && root.cursor ? 1 : 0
        z: -1
    }
}
