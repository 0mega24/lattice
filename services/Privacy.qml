pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Whether an app captures the microphone or the camera right now, from the
// PipeWire stream classes (the approach of DMS's PrivacyService). The shell's
// own level meter is a capture stream too, so streams of this process are ignored.
Singleton {
    id: root
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream)
    readonly property bool mic: streams.some(n => n.properties?.["media.class"] === "Stream/Input/Audio" && !own(n) && !(n.audio?.muted ?? false))
    readonly property bool camera: streams.some(n => n.properties?.["media.class"] === "Stream/Input/Video" && n.properties?.["media.role"] !== "Screen")
    readonly property bool active: mic || camera

    // Quickshell's own peak-detect stream (the level meter) names its node "quickshell". "facet", the program of the
    // Stream Deck, only hears what a player plays.
    function own(node) {
        return ["quickshell", "facet"].includes(node.properties?.["node.name"]);
    }
    // Properties are only filled in for tracked nodes.
    PwObjectTracker {
        objects: root.streams
    }
}
