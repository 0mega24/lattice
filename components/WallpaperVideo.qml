import QtQuick
import QtMultimedia
import qs.theme

// A video over the wallpaper, without its sound. The wallpaper is its first frame, so it begins where the picture is, and what is
// placed for the picture fits. A file of its own: it is loaded only for a video, and Qt Multimedia need not be installed.
Item {
    id: root
    property string file: ""
    // The part of the picture that the screen shows (components/frame.js).
    property var part: [0, 0, 1, 1]
    property bool moves: true
    property bool calm: true
    clip: true
    // Its first frame came. Not the position itself: that is 0 again at each new start.
    property bool began: false
    opacity: calm && began ? 1 : 0
    Behavior on opacity {
        Anim {
            duration: Motion.slow2
        }
    }
    onMovesChanged: moves ? player.play() : player.pause()
    MediaPlayer {
        id: player
        source: "file://" + root.file.split("/").map(encodeURIComponent).join("/")
        loops: MediaPlayer.Infinite
        videoOutput: screen
        onPositionChanged: if (player.position > 0)
            root.began = true
        onErrorOccurred: (code, text) => console.warn("wallpaper video:", root.file, text)
        Component.onCompleted: if (root.moves)
            play()
    }
    VideoOutput {
        id: screen
        width: parent.width / root.part[2]
        height: parent.height / root.part[3]
        x: -root.part[0] * width
        y: -root.part[1] * height
        fillMode: VideoOutput.Stretch
    }
}
