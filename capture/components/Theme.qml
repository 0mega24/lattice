/*
 * Copyright (c) 2026 Ronin-CK
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

import QtQuick

QtObject {
    id: root

    property var source: ({})
    readonly property color accent: source.accent ?? "#cba6f7"
    readonly property color record: "#ffa0b6"
    readonly property color ink: "#f2f0f4"
    readonly property real wordSize: source.wordSize ?? 19
    readonly property real dimOpacity: source.dimOpacity ?? 0.8
    // The font of each use, see config/fonts.js.
    property var faces: ({})
}
