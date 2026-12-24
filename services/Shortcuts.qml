pragma Singleton
import QtQuick
import Quickshell
import qs.config
import "../components/icons.js" as Icons

// The shortcuts on the desktop (Config.shortcuts): apps, files, folders, links and commands. Each entry is what it opens, or
// { open, name, icon } with words of its own.
Singleton {
    id: root
    readonly property var list: (Config.shortcuts ?? []).map(read).filter(s => s)
    function appOf(open) {
        DesktopEntries.applications.values.length; // read again when the list of apps is there
        return /[:/>]/.test(open) ? null : DesktopEntries.byId(open.replace(/\.desktop$/, "")) ?? DesktopEntries.heuristicLookup(open);
    }
    // As the launcher has its hits: { name, icon | mark, run }.
    function read(entry) {
        const own = typeof entry === "string" ? {} : entry ?? {}, open = String(typeof entry === "string" ? entry : own.open ?? "").trim();
        if (!open)
            return null;
        const home = Quickshell.env("HOME");
        const hit = (name, icon, mark, run) => ({
                    open,
                    name: own.name || name,
                    // An icon of its own is one of the shell, one of the theme or a file.
                    icon: Icons.has(own.icon) ? "" : own.icon ? own.icon.replace(/^~/, home) : icon,
                    mark: Icons.has(own.icon) ? own.icon : mark,
                    run
                });
        if (open[0] === ">")
            return hit(open.slice(1).trim(), "", "terminal", () => Quickshell.execDetached(["sh", "-c", open.slice(1)]));
        if (open[0] === "/" || open[0] === "~") {
            const path = open.replace(/^~/, home), name = path.replace(/\/+$/, "").split("/").pop() || "/", end = name.match(/[^.]\.(\w+)$/)?.[1]?.toLowerCase() ?? "";
            const picture = ["png", "jpg", "jpeg", "webp", "svg", "gif"].includes(end);
            return hit(path === home ? Tr.t("shortcut.home") : name, picture ? path : end ? "text-x-generic" : "folder", end ? "file" : "folder", () => Quickshell.execDetached(["xdg-open", path]));
        }
        if (/^[a-z][a-z0-9+.-]*:/i.test(open))
            return hit(open.replace(/^[a-z][a-z0-9+.-]*:(\/\/)?(www\.)?/i, "").replace(/[/?#].*$/, "") || open, "", "globe", () => Quickshell.execDetached(["xdg-open", open]));
        const app = appOf(open);
        // An app that is not here now keeps its place in the file.
        return app ? hit(app.name, app.icon, "app-window", () => {
            Store.recordLaunch(app.id);
            if (app.runInTerminal)
                Quickshell.execDetached([Config.terminal, "-e", ...app.command]);
            else
                app.execute();
        }) : null;
    }
    // What a dropped or pinned thing is called in the list.
    function named(open) {
        const path = open.startsWith("file://") ? decodeURIComponent(open.slice(7)) : open;
        const app = path.match(/applications\/(?:.*\/)?([^/]+)\.desktop$/);
        return app ? app[1] : path.replace(Quickshell.env("HOME") + "/", "~/");
    }
    function keyOf(entry) {
        return typeof entry === "string" ? entry : entry?.open ?? "";
    }
    function has(open) {
        return (Config.shortcuts ?? []).some(e => keyOf(e) === named(open));
    }
    // Adds what is not there yet; the widget comes with the first one. `at`: where it was dropped.
    function add(all, screen, at) {
        const fresh = [...new Set(all.map(named))].filter(o => o && !has(o));
        if (fresh.length)
            Config.shortcuts = (Config.shortcuts ?? []).concat(fresh);
        if (screen && !Widgets.has("shortcuts", screen))
            Widgets.put("shortcuts", screen, at);
    }
    function remove(open) {
        Config.shortcuts = (Config.shortcuts ?? []).filter(e => keyOf(e) !== open);
    }
    // A name or an icon of its own; an empty one is the usual again.
    function change(open, set) {
        Config.shortcuts = (Config.shortcuts ?? []).map(e => {
            if (keyOf(e) !== open)
                return e;
            const next = Object.assign({}, typeof e === "string" ? {
                open
            } : e, set);
            for (const k of ["name", "icon"])
                if (!next[k])
                    delete next[k];
            return next.name || next.icon ? next : open;
        });
    }
    // The shown ones in another order. One whose app is not here now keeps its place in the file.
    function arrange(order) {
        const all = Config.shortcuts ?? [], next = [...order];
        const own = e => read(e)?.open ?? "";
        Config.shortcuts = all.map(e => {
            if (!order.includes(own(e)))
                return e;
            const to = next.shift();
            return all.find(o => own(o) === to);
        });
    }
    function toggle(open, screen) {
        has(open) ? remove(named(open)) : add([open], screen);
    }
}
