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

// Lattice: one screen's view of the selection, in this screen's
// coordinates; a selection over more screens runs past the edges here. A drag draws an area, a click
// picks the window under the pointer; then its edges resize it, a drag inside moves it, and Shift keeps the shape.
Item {
    id: root

    property var windows: []   // { x, y, width, height } on this screen, the topmost last
    property var sel: null     // the selection, also when it is on other screens
    property var area: null    // where a drag may take it
    property bool guiding: false // a drag runs, on this screen or another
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
    readonly property var hover: !sel && !grab ? windowAt(mouseX, mouseY) : null
    readonly property var shown: sel ?? hover

    signal selected(var rect)
    signal taken
    signal leave // a right click with nothing selected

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
        property real outlineThickness: root.sel ? 0 : root.outlineThickness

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
        visible: !root.sel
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

    // A bracket at each corner; at the edge of the screen it stays on the screen.
    Repeater {
        model: [[0, 0], [1, 0], [1, 1], [0, 1]]
        Shape {
            id: corner
            required property var modelData
            readonly property real arm: Math.max(4, Math.min(28, root.shownWidth / 3, root.shownHeight / 3))
            readonly property int over: 3
            function held(v, all) {
                return Math.max(2, Math.min(all - 2, v));
            }
            readonly property real atX: root.shownX + modelData[0] * root.shownWidth
            readonly property real atY: root.shownY + modelData[1] * root.shownHeight
            // Only where the selection has this corner: not on a screen it does not reach, nor at the seam of two.
            visible: root.sel !== null && root.shownWidth > 0 && root.shownX < root.width && root.shownX + root.shownWidth > 0 && root.shownY < root.height && root.shownY + root.shownHeight > 0 && atX >= 0 && atX <= root.width && atY >= 0 && atY <= root.height
            x: held(root.shownX - over + modelData[0] * (root.shownWidth + 2 * over), root.width)
            y: held(root.shownY - over + modelData[1] * (root.shownHeight + 2 * over), root.height)
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: root.accent
                strokeWidth: 4
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                startX: corner.modelData[0] ? -corner.arm : corner.arm
                startY: 0
                PathLine {
                    x: 0
                    y: 0
                }
                PathLine {
                    x: 0
                    y: corner.modelData[1] ? -corner.arm : corner.arm
                }
            }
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
            return Qt.CrossCursor;
        }
        onPressed: mouse => {
            root.moved = false;
            if (mouse.button === Qt.RightButton) {
                root.grab = "";
                if (!root.sel)
                    root.leave();
                root.selected(null);
                return;
            }
            root.from = Qt.point(mouse.x, mouse.y);
            root.start = root.sel;
            root.grab = Select.grabAt(root.sel, mouse.x, mouse.y, 10) || "new";
        }
        onPositionChanged: mouse => {
            root.mouseX = mouse.x;
            root.mouseY = mouse.y;
            if (!root.grab)
                return;
            let dx = mouse.x - root.from.x, dy = mouse.y - root.from.y;
            // A click that shakes a little is still a click.
            if (!root.moved && Math.hypot(dx, dy) <= 4)
                return;
            root.moved = true;
            if (mouse.modifiers & Qt.ShiftModifier) {
                const kept = Select.keep(root.start, root.grab, root.from, dx, dy, root.area);
                dx = kept.x;
                dy = kept.y;
            }
            root.selected(root.grab === "new" ? Select.between(root.from.x, root.from.y, root.from.x + dx, root.from.y + dy, root.area) : Select.drag(root.start, root.grab, dx, dy, root.area));
        }
        onReleased: mouse => {
            const click = mouse.button === Qt.LeftButton && root.grab === "new" && !root.moved;
            root.grab = "";
            const w = click ? root.windowAt(mouse.x, mouse.y) : null;
            if (w)
                root.selected(w);
        }
        onDoubleClicked: mouse => {
            if (mouse.button === Qt.LeftButton && Select.grabAt(root.sel, mouse.x, mouse.y, 0))
                root.taken();
        }
    }
}
