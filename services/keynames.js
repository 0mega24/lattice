.pragma library
// What a key binding does, in words: `plain(command, t)`; and its keys: `keys(combo, t)`. A command that is not
// known here is shown as it is.
// The words are in lang/en.json, under "keys."; `t(key, args)` finds them (Tr.t).
const rules = [
    [/^workspace -a (\S+)$/, m => ["workspace", { name: m[1] }]],
    [/^labels node \{\} -w (\S+)$/, m => ["pickSend", { name: m[1] }]],
    [/^labels node \{\} -t (\S+)$/, m => [m[1] === "floating" ? "pickFloat" : "pickFull"]],
    [/^labels node \{\} -c$/, () => ["pickClose"]],
    [/^labels node \{\} -g marked/, () => ["pickMark"]],
    [/^labels$/, () => ["pick"]],
    [/^node -w (\S+)$/, m => ["send", { name: m[1] }]],
    [/^node -o 0?\.(\d)$/, m => ["split", { n: m[1] + "0" }]],
    [/^node -p (west|east|north|south)$/, m => ["next." + m[1]]],
    [/^node -s (west|east|north|south)\.tiled$/, m => ["swap." + m[1]]],
    [/^node -f (west|east|north|south)$/, m => ["focus." + m[1]]],
    [/^node -f next/, () => ["nextWindow"]],
    [/^node (?:focused )?-c$/, () => ["close"]],
    [/^node --pick-place$/, () => ["place"]],
    [/^node --pick-place (west|east|north|south)$/, m => ["place." + m[1]]],
    [/^node -v (-?\d+) (-?\d+)$/, m => ["nudge." + (+m[1] < 0 ? "west" : +m[1] > 0 ? "east" : +m[2] < 0 ? "north" : "south")]],
    [/^node -z (left|right|top|bottom) (-?\d+) (-?\d+)$/, m => {
        const by = +m[2] || +m[3], out = /left|top/.test(m[1]) ? by < 0 : by > 0;
        return [(out ? "grow." : "shrink.") + m[1]];
    }],
    [/^node -t (tiled|pseudo_tiled|floating|fullscreen)$/, m => ["state." + m[1]]],
    [/^node -g (sticky|private|marked|protected)$/, m => ["flag." + m[1]]],
    [/^node (?:focused )?--tab (west|east|north|south)\b\S*$/, m => ["tabWith." + m[1]]],
    [/^node (?:focused )?--untab$/, () => ["tabOut"]],
    [/^node (?:focused )?--tab-show (next|prev)$/, m => ["tab." + m[1]]],
    [/^node (?:focused )?--tab-order (next|prev)$/, m => ["tabMove." + m[1]]],
    [/^subspace -l next$/, () => ["nextLayout"]],
    [/^subspace \^\d.* -s /, () => ["swapDisplays"]],
    [/^overview toggle$/, () => ["overview"]],
    [/^scratchpad toggle (term|spotify|notes|firefox)$/, m => ["drop." + m[1]]],
    [/^scratchpad toggle last$/, () => ["drop.last"]],
    [/^scratchpad (toggle|move|hide|cycle)$/, m => ["drop." + m[1]]],
    [/^wm -q$/, () => ["quit"]],
    [/^pkill -USR1 -x shale$/, () => ["reload"]],
    [/^pactl set-sink-volume \S+ ([+-])(\d+%)$/, m => [m[1] === "+" ? "louder" : "quieter", { by: m[2] }]],
    [/^pactl set-sink-mute/, () => ["mute"]],
    [/^pactl set-source-mute/, () => ["muteMic"]],
    [/^brightnessctl set \+(\S+)$/, m => ["brighter", { by: m[1] }]],
    [/^brightnessctl set (\S+)-$/, m => ["darker", { by: m[1] }]],
    [/^playerctl (play-pause|play|pause|next|previous|stop)$/, m => ["player." + m[1]]],
    [/^rofi -show calc$/, () => ["calculator"]],
    [/terminal\.sh"?$/, () => ["terminal"]]
];
const names = { Return: "enter", BackSpace: "back", comma: ",", period: ".", slash: "/", grave: "`", space: "space", Escape: "esc", Tab: "tab", Print: "print", Left: "←", Right: "→", Up: "↑", Down: "↓" };

function plain(command, t) {
    const c = command.replace(/^\/bin\/sh -c\s*/, "").trim();
    const own = c.match(/^.*(?:shellctl|latticectl)"?\)?"?\s+(.*)$/);
    const text = own ? own[1] : c.replace(/^\S*shalec"?\s+/, "");
    if (own) {
        const key = "keys.shell." + text, said = t(key);
        if (said !== key)
            return said;
    }
    for (const [is, say] of rules) {
        const m = text.match(is);
        if (m) {
            const [key, args] = say(m);
            return t("keys." + key, args);
        }
    }
    return text;
}
function keys(combo, t) {
    const name = k => names[k] ?? (/^XF86/.test(k) && t("keys.name." + k) !== "keys.name." + k ? t("keys.name." + k) : k);
    return combo.trim().replace(/^@/, "").split(/[;:]/).map(part => part.split("+").map(name).join(" ")).join(", ");
}
