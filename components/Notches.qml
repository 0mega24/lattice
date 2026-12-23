import QtQuick

// The wheel in whole notches: a mouse gives one at a time, a touchpad small steps that add up to one.
WheelHandler {
    id: root
    // 1 for down, -1 for up.
    signal stepped(int by)
    property real turned: 0
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onActiveChanged: if (!active)
        turned = 0
    onWheel: e => {
        turned -= e.angleDelta.y;
        if (Math.abs(turned) < 120)
            return;
        const by = Math.sign(turned);
        turned = 0;
        stepped(by);
    }
}
