pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.config

// Notification daemon. `history` holds plain snapshots that survive
// expiration; `toasts` holds the live popups currently on screen.
Singleton {
    id: root
    property var history: []
    property var toasts: []
    readonly property alias tracked: server.trackedNotifications
    readonly property int count: history.length
    // [{name, count}], the app with the newest notification first.
    readonly property var apps: {
        const counts = new Map();
        for (const n of history)
            counts.set(n.appName, (counts.get(n.appName) ?? 0) + 1);
        return Array.from(counts, ([name, count]) => ({
                    name,
                    count
                }));
    }

    // What the shell itself has to say (services/Agenda.qml), in the shape of a notification: {key, appName, sign, summary, body, stays,
    // actions}. One that `stays` is in the island until it is dealt with.
    property var own: []
    property int serial: 0
    function tell(notice) {
        untell(notice.key);
        const id = --serial, one = Object.assign({
            id,
            appIcon: "",
            image: "",
            urgency: 1,
            time: Date.now()
        }, notice);
        own = own.concat([one]);
        history = [Object.assign({}, one, {
                actions: []
            })].concat(history).slice(0, 60);
        toasts = [one].concat(toasts).slice(0, 4);
    }
    function untell(key) {
        const one = own.find(n => n.key === key);
        if (one)
            remove(one.id);
    }

    function remove(id) {
        history = history.filter(n => n.id !== id);
        dropToast(id);
        own = own.filter(n => n.id !== id);
        server.trackedNotifications.values.find(n => n.id === id)?.dismiss();
    }
    function dropToast(id) {
        toasts = toasts.filter(n => n.id !== id);
    }
    function lookup(id) {
        return server.trackedNotifications.values.find(n => n.id === id) ?? own.find(n => n.id === id) ?? null;
    }
    function clear() {
        // The lists first: each dismissal makes every row that is still there look itself up again.
        history = [];
        toasts = [];
        own = [];
        for (const n of server.trackedNotifications.values.slice())
            n.dismiss();
    }
    function clearApp(name) {
        for (const n of history.filter(n => n.appName === name))
            remove(n.id);
    }
    function icon(n) {
        const image = n?.image || n?.appIcon || "";
        if (!image)
            return "";
        if (image.startsWith("/"))
            return "file://" + image;
        if (image.includes("://") || image.startsWith("image:"))
            return Spaces.themed(image);
        return Quickshell.iconPath(image, true);
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: notification => {
            notification.tracked = true;
            const id = notification.id;
            const snapshot = {
                id,
                appName: notification.appName,
                appIcon: notification.appIcon,
                image: notification.image,
                summary: notification.summary,
                body: notification.body,
                urgency: notification.urgency,
                time: Date.now(),
                actions: []
            };
            root.history = [snapshot].concat(root.history.filter(n => n.id !== id)).slice(0, 60);
            if (server.trackedNotifications.values.length > 60)
                server.trackedNotifications.values[0].dismiss();
            const critical = notification.urgency === NotificationUrgency.Critical;
            // The answer to a key the user pressed is no disturbance.
            const own = ["Lattice", "Screenshot", "Screen recorder"].includes(notification.appName);
            if (!Config.doNotDisturb || critical || own)
                root.toasts = [notification].concat(root.toasts.filter(n => n.id !== id)).slice(0, 4);
        }
    }
    Instantiator {
        model: server.trackedNotifications
        delegate: QtObject {
            id: watcher
            required property var modelData
            property Connections closed: Connections {
                target: watcher.modelData
                function onClosed() {
                    root.dropToast(watcher.modelData.id);
                }
            }
            property Timer expiry: Timer {
                interval: watcher.modelData.expireTimeout < 0 ? 8000 : Math.max(1, watcher.modelData.expireTimeout)
                running: watcher.modelData.expireTimeout !== 0 && watcher.modelData.urgency !== NotificationUrgency.Critical
                // Without a time of its own it stays open for the list: an expired one loses its buttons.
                onTriggered: watcher.modelData.expireTimeout < 0 ? root.dropToast(watcher.modelData.id) : watcher.modelData.expire()
            }
        }
    }
}
