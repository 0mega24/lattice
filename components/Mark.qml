import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// The picture of a hit of the launcher: the icon of an app, a copied picture, a line icon or a sign.
Item {
    id: root
    property var hit: null
    property real size: 32
    // Of a line icon.
    property color tone: Colors.glassBright
    width: size
    height: size

    // A copied picture, taken out of the clipboard history once, into memory (the run directory). The
    // launcher clears the folder when it goes.
    readonly property string clip: hit?.clip ?? ""
    readonly property string file: clip ? `${Quickshell.env("XDG_RUNTIME_DIR")}/lattice-clips/${clip}` : ""
    property bool there: false
    function take() {
        there = false;
        unpack.running = clip !== "" && visible;
    }
    onClipChanged: take()
    onVisibleChanged: if (visible && !there)
        take()
    Component.onCompleted: take()
    Process {
        id: unpack
        command: ["sh", "-c", 'umask 077; mkdir -p "$(dirname "$2")"; [ -s "$2" ] || cliphist decode "$1" > "$2"', "sh", root.clip, root.file]
        onExited: root.there = true
    }
    Image {
        visible: root.clip !== "" && root.there
        anchors.fill: parent
        source: visible ? "file://" + root.file : ""
        sourceSize.height: 96
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
    }

    // An app without an icon in the theme gets a line icon, never a missing picture.
    readonly property string themed: hit?.icon ? (hit.icon.startsWith("/") ? "file://" + hit.icon : Quickshell.iconPath(hit.icon, true)) : ""
    Loader {
        anchors.centerIn: parent
        active: root.themed !== ""
        // Drawn at one size and scaled: a new size would load the icon again in each frame of a movement.
        scale: root.size / 32
        sourceComponent: AppIcon {
            source: root.themed
            size: 32
        }
    }
    Loader {
        anchors.centerIn: parent
        active: root.hit !== null && !root.themed && !root.hit.glyph && !(root.clip && root.there)
        sourceComponent: Icon {
            name: root.hit?.mark || "app-window"
            size: root.size * 0.82
            color: root.tone
        }
    }
    Label {
        anchors.centerIn: parent
        visible: text !== ""
        text: root.hit?.glyph ?? ""
        color: Colors.glassInk
        font.pixelSize: Math.round(root.size * 0.9)
        elide: Text.ElideNone
    }
}
