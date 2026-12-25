import QtQuick

// A finger drawn over a part, as the two fingers on a touchpad: `moved` with each step in px, `ended` when it goes up. A tap
// still goes to what is below it. Not for a pen: a handler that takes the pen keeps its taps from what is below; a pen is a mouse.
DragHandler {
    id: root
    signal moved(real dx, real dy)
    signal ended
    target: null
    acceptedDevices: PointerDevice.TouchScreen
    onTranslationChanged: delta => root.moved(delta.x, delta.y)
    onActiveChanged: if (!active)
        root.ended()
}
