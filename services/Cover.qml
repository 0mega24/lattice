pragma Singleton
import QtQuick
import Quickshell

// What lies over the desktop now: each part that opens says how much of its screen it takes (components/Covers.qml). The widgets below it
// step out, so none sticks out from behind glass, and what comes by itself finds a free place.
Singleton {
    id: root
    // {key: {screen, box: {x, y, w, h}}}
    property var all: ({})
    // The pop-up after a screenshot, apart: its place follows from the others.
    property var card: null
    function set(key, screen, area) {
        const next = Object.assign({}, all);
        if (area && area.width > 0 && area.height > 0)
            next[key] = {
                screen,
                box: {
                    x: area.x,
                    y: area.y,
                    w: area.width,
                    h: area.height
                }
            };
        else if (next[key])
            delete next[key];
        else
            return;
        all = next;
    }
    function on(screen) {
        return Object.values(all).filter(c => c.screen === screen).map(c => c.box);
    }
    // Whether more than `part` of the area is under one of them.
    function hides(screen, area, part) {
        const own = (a, b, c, d) => Math.max(0, Math.min(a + b, c + d) - Math.max(a, c));
        return on(screen).concat(card?.screen === screen ? [card.box] : []).some(b => own(area.x, area.width, b.x, b.w) * own(area.y, area.height, b.y, b.h) > (part ?? 0) * area.width * area.height);
    }
}
