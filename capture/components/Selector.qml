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
import QtQuick.Shapes
import "select.js" as Select

// Lattice: one screen's view of the selection, for region and window mode, in this screen's
// coordinates; a selection over more screens runs past the edges here. A drag draws a region, a
// click picks the window under the pointer; then the dots resize it and a drag inside moves it.
Item {
    id: root

    property string mode: "region"
    property var windows: []   // { x, y, width, height } of what this screen shows, the topmost last
    property var sel: null     // the selection, also when it is on other screens
    property var area: null    // where a drag may take it
    property bool guiding: false // a drag runs, on this screen or another
    property var face: null // the font of the size
    property real dimOpacity: 0.6
    property real borderRadius: 10
    property real outlineThickness: 2
    property bool animations: true
    property color accent: "white"
    // Off the screen until the pointer moves: Shale reports it to a new layer only then.
    property real mouseX: -1
    property real mouseY: -1
    // What the pressed pointer does: "new", "move", or the edges it drags.
    property string grab: ""
    property bool moved: false
    property point from
    property var start: null
    readonly property bool dragging: moved && grab !== ""
    readonly property var hover: mode === "window" && !sel ? windowAt(mouseX, mouseY) : null
    readonly property var shown: sel ?? hover
    // The part of the selection on this screen.
    readonly property var part: sel ? Select.clip(sel, {
        x: 0,
        y: 0,
        width: width,
        height: height
    }) : null

    signal selected(var rect)
    signal taken

    function windowAt(x, y) {
        for (let i = windows.length - 1; i >= 0; i--) {
            const w = windows[i];
            if (x >= w.x && x < w.x + w.width && y >= w.y && y < w.y + w.height)
                return w;
        }
        return null;
    }

    // The drawn rectangle glides between hovered windows; a selection follows the pointer exactly.
    property bool glide: false
    property real shownX: 0
    property real shownY: 0
    property real shownWidth: 0
    property real shownHeight: 0
    onShownChanged: {
        glide = animations && hover !== null && shownWidth > 0;
        shownX = shown?.x ?? 0;
        shownY = shown?.y ?? 0;
        shownWidth = shown?.width ?? 0;
        shownHeight = shown?.height ?? 0;
    }
    // Cleared during a drag (escape, right click): the rest of that drag does nothing.
    onSelChanged: if (!sel)
        grab = ""
    component Glide: SpringAnimation {
        spring: 5
        damping: 0.7
        epsilon: 0.1
    }
    Behavior on shownX {
        enabled: root.glide
        Glide {}
    }
    Behavior on shownY {
        enabled: root.glide
        Glide {}
    }
    Behavior on shownWidth {
        enabled: root.glide
        Glide {}
    }
    Behavior on shownHeight {
        enabled: root.glide
        Glide {}
    }

    ShaderEffect {
        property vector4d selectionRect: Qt.vector4d(root.shownX, root.shownY, root.shownWidth, root.shownHeight)
        property real dimOpacity: root.dimOpacity
        property vector2d screenSize: Qt.vector2d(root.width, root.height)
        // The saved picture has square corners.
        property real borderRadius: root.sel ? 0 : root.borderRadius
        property real outlineThickness: root.outlineThickness

        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/dimming.frag.qsb")
    }

    // Dashed lines across the screen through one point.
    component GuideLine: ShapePath {
        strokeWidth: 1
        strokeColor: Qt.rgba(1, 1, 1, 0.5)
        strokeStyle: ShapePath.DashLine
        dashPattern: [4, 4]
        fillColor: "transparent"
    }
    component Guides: Shape {
        id: guides
        property real atX
        property real atY
        anchors.fill: parent
        GuideLine {
            startX: guides.atX
            startY: 0
            PathLine {
                x: guides.atX
                y: guides.height
            }
        }
        GuideLine {
            startX: 0
            startY: guides.atY
            PathLine {
                x: guides.width
                y: guides.atY
            }
        }
    }
    Guides {
        visible: root.mode === "region" && !root.sel
        atX: root.mouseX
        atY: root.mouseY
    }
    Guides {
        visible: root.guiding && root.sel !== null
        atX: root.shownX
        atY: root.shownY
    }
    Guides {
        visible: root.guiding && root.sel !== null
        atX: root.shownX + root.shownWidth
        atY: root.shownY + root.shownHeight
    }

    Repeater {
        model: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]]
        Rectangle {
            required property var modelData
            visible: root.sel !== null
            width: 12
            height: 12
            radius: 6
            color: root.accent
            border.width: 2
            border.color: Qt.rgba(0, 0, 0, 0.7)
            x: root.shownX + root.shownWidth * modelData[0] - 6
            y: root.shownY + root.shownHeight * modelData[1] - 6
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: {
            switch (root.grab || Select.grabAt(root.sel, root.mouseX, root.mouseY, 10)) {
            case "move":
                return Qt.SizeAllCursor;
            case "tl":
            case "br":
                return Qt.SizeFDiagCursor;
            case "tr":
            case "bl":
                return Qt.SizeBDiagCursor;
            case "l":
            case "r":
                return Qt.SizeHorCursor;
            case "t":
            case "b":
                return Qt.SizeVerCursor;
            }
            return root.mode === "window" ? Qt.PointingHandCursor : Qt.CrossCursor;
        }
        onPressed: mouse => {
            root.moved = false;
            if (mouse.button === Qt.RightButton) {
                root.grab = "";
                root.selected(null);
                return;
            }
            root.from = Qt.point(mouse.x, mouse.y);
            root.start = root.sel;
            root.grab = Select.grabAt(root.sel, mouse.x, mouse.y, 10) || (root.mode === "region" ? "new" : "");
        }
        onPositionChanged: mouse => {
            root.mouseX = mouse.x;
            root.mouseY = mouse.y;
            if (!root.grab)
                return;
            const dx = mouse.x - root.from.x, dy = mouse.y - root.from.y;
            // A click that shakes a little is still a click.
            if (!root.moved && Math.hypot(dx, dy) <= 4)
                return;
            root.moved = true;
            root.selected(root.grab === "new" ? Select.between(root.from.x, root.from.y, mouse.x, mouse.y, root.area) : Select.drag(root.start, root.grab, dx, dy, root.area));
        }
        onReleased: mouse => {
            if (mouse.button === Qt.LeftButton && root.mode === "window" && !root.grab) {
                const w = root.windowAt(mouse.x, mouse.y);
                if (w)
                    root.selected(w);
            }
            root.grab = "";
        }
        onDoubleClicked: mouse => {
            if (mouse.button === Qt.LeftButton && Select.grabAt(root.sel, mouse.x, mouse.y, 0))
                root.taken();
        }
    }

    Rectangle {
        visible: root.part !== null && root.shownWidth > 20
        x: Math.max(10, Math.min(root.width - width - 10, (root.part?.x ?? 0) + (root.part?.width ?? 0) / 2 - width / 2))
        y: {
            if (root.shownY - height - 10 > 10)
                return root.shownY - height - 10;
            if (root.shownY + root.shownHeight + height + 10 < root.height - 10)
                return root.shownY + root.shownHeight + 10;
            return (root.part?.y ?? 0) + 10; // no space above or below: inside, at the top
        }
        width: labelText.implicitWidth + 16
        height: labelText.implicitHeight + 8
        radius: 4
        color: Qt.rgba(0, 0, 0, 0.7)

        Text {
            id: labelText
            anchors.centerIn: parent
            text: `${Math.round(root.shownWidth)} × ${Math.round(root.shownHeight)}`
            color: "white"
            font.pixelSize: 12
            font.family: root.face?.family ?? "monospace"
            font.weight: root.face?.weight ?? Font.Normal
            font.variableAxes: root.face?.axes ?? ({})
        }
    }
}
