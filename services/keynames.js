.pragma library
// What a key binding does, in words: `plain(command)`; and its keys: `keys(combo)`. A command that is not
// known here is shown as it is.
const side = { west: "left", east: "right", north: "up", south: "down", left: "left", right: "right", top: "top", bottom: "bottom" };
const shell = {
    "launcher": "launcher", "launcher @": "find a window", "launcher '>'": "run a command", "lock": "lock the screen", "authix": "sign-in codes",
    "wallpapers": "wallpapers", "record": "record the screen", "screenshot region": "screenshot, a region",
    "screenshot window": "screenshot, a window", "screenshot full": "screenshot, the screen", "screenshot pick": "pick a colour",
    "open wifi": "Wi-Fi", "open audio": "sound", "open bluetooth": "Bluetooth", "open session": "power menu", "open notifications": "notifications",
    "open keys": "all keys", "open dashboard": "dashboard", "open controls": "controls", "open widgets": "desktop widgets",
    "settings 0": "settings", "settings 1": "settings, appearance", "settings 2": "settings, displays", "settings 3": "settings, bar",
    "settings 4": "settings, keys", "settings 5": "settings, lock"
};
const rules = [
    [/^workspace -a (\S+)$/, m => `workspace ${m[1]}`],
    [/^(?:easymotion|labels) node \{\} -w (\S+)$/, m => `pick a window for workspace ${m[1]}`],
    [/^(?:easymotion|labels) node \{\} -t (\S+)$/, m => `pick a window to make ${m[1] === "floating" ? "float" : "full screen"}`],
    [/^(?:easymotion|labels) node \{\} -c$/, () => "pick a window to close"],
    [/^(?:easymotion|labels) node \{\} -g marked/, () => "pick a window to mark"],
    [/^(?:easymotion|labels)$/, () => "pick a window"],
    [/^node -w (\S+)$/, m => `window to workspace ${m[1]}`],
    [/^node -o 0?\.(\d)$/, m => `next split at ${m[1]}0 %`],
    [/^node -p (\w+)$/, m => `next window ${m[1] === "east" ? "to the right" : m[1] === "west" ? "to the left" : m[1] === "south" ? "below" : "above"}`],
    [/^node -s (\w+)\.tiled$/, m => `swap with the window ${side[m[1]]}`],
    [/^node -f (west|east|north|south)$/, m => `focus ${side[m[1]]}`],
    [/^node -f next/, () => "next window"],
    [/^node (?:focused )?-c$/, () => "close the window"],
    [/^node --chord$/, () => "move the window: a window, then a side"],
    [/^node --chord (\w+)$/, m => `move the window ${side[m[1]]}, then a side`],
    [/^node -v (-?\d+) (-?\d+)$/, m => `nudge a floating window ${+m[1] < 0 ? "left" : +m[1] > 0 ? "right" : +m[2] < 0 ? "up" : "down"}`],
    [/^node -z (\w+) (-?\d+) (-?\d+)$/, m => {
        const by = +m[2] || +m[3], out = /left|top/.test(m[1]) ? by < 0 : by > 0;
        return `${out ? "grow" : "shrink"} at the ${side[m[1]]}`;
    }],
    [/^node -t (\w+)$/, m => ({ tiled: "tile the window", pseudo_tiled: "tile at its own size", floating: "float the window", fullscreen: "full screen" })[m[1]]],
    [/^node -g (\w+)$/, m => ({ sticky: "keep on every workspace", private: "make the window private", marked: "mark the window", locked: "lock the window" })[m[1]]],
    [/^subspace -l next$/, () => "next layout"],
    [/^subspace \^\d.* -s /, () => "swap the workspaces of two screens"],
    [/^overview toggle$/, () => "window overview"],
    [/^scratchpad toggle (term|spotify|notes|firefox)$/, m => ({ term: "drop-down terminal", spotify: "drop-down Spotify", notes: "drop-down notes", firefox: "drop-down Firefox" })[m[1]]],
    [/^scratchpad toggle last$/, () => "last drop-down window"],
    [/^scratchpad (toggle|move|hide|cycle)$/, m => ({ toggle: "drop-down window", move: "make it a drop-down window", hide: "hide the drop-down window", cycle: "next drop-down window" })[m[1]]],
    [/^wm -q$/, () => "leave Shale"],
    [/^pkill -USR1 -x shale$/, () => "reload Shale"],
    [/^pactl set-sink-volume \S+ ([+-])(\d+%)$/, m => `${m[1] === "+" ? "louder" : "quieter"}, ${m[2]}`],
    [/^pactl set-sink-mute/, () => "mute"],
    [/^pactl set-source-mute/, () => "mute the microphone"],
    [/^brightnessctl set \+(\S+)$/, m => `brighter, ${m[1]}`],
    [/^brightnessctl set (\S+)-$/, m => `darker, ${m[1]}`],
    [/^playerctl (\w+)$/, m => m[1] === "play" ? "play" : m[1]],
    [/^rofi -show calc$/, () => "rofi calculator"],
    [/terminal\.sh"?$/, () => "terminal"]
];
const names = { Return: "enter", BackSpace: "back", comma: ",", period: ".", slash: "/", grave: "`", space: "space", XF86AudioRaiseVolume: "volume up", XF86AudioLowerVolume: "volume down", XF86AudioMute: "mute", XF86AudioMicMute: "mic mute", XF86MonBrightnessUp: "brightness up", XF86MonBrightnessDown: "brightness down", XF86AudioPlay: "play", XF86AudioPause: "pause", Escape: "esc", Tab: "tab", Print: "print", Left: "←", Right: "→", Up: "↑", Down: "↓" };

function plain(command) {
    const c = command.replace(/^\/bin\/sh -c\s*/, "").trim();
    const own = c.match(/^.*(?:shellctl|latticectl)"?\)?"?\s+(.*)$/);
    const text = own ? own[1] : c.replace(/^\S*shalec"?\s+/, "");
    if (own && shell[text])
        return shell[text];
    for (const [is, say] of rules) {
        const m = text.match(is);
        if (m)
            return say(m) ?? text;
    }
    return text;
}
function keys(combo) {
    return combo.trim().replace(/^@/, "").split(/[;:]/).map(part => part.split("+").map(k => names[k] ?? k).join(" ")).join(", ");
}
