# Quick start

Start the shell, bind its keys and pick a wallpaper. [Install](install.md) and run its setup first.

## Start it

```sh
latticectl start
```

In a clone, `latticectl` is `~/.local/share/lattice/bin/latticectl`. `latticectl setup` can add this line to Shale's
autostart, so you do it once. `latticectl stop` ends the shell and `latticectl restart` starts it anew. A shell that
ends by itself comes back.

## Bind the keys

Lattice does not bind keys by itself. Copy what you want from
[examples/shale/keybinds.lua](../examples/shale/keybinds.lua) into `M.setup()` of `~/.config/shale/keybinds.lua`. In
a clone, set `L` at the top of that file to the path of `bin/latticectl`.

For blur and motion of the shell's surfaces, copy [examples/shale/rules.lua](../examples/shale/rules.lua) into
`M.setup()` of `~/.config/shale/rules.lua`, before any catch-all rule.

With these binds, `super d` opens the launcher, `super a` the dashboard and `super /` a searchable list of all
shortcuts. The rest is in [Keys and commands](keys.md).

## Pick a wallpaper

Press `super alt w`, or:

```sh
latticectl wallpapers
```

The picker shows the pictures of `wallpaperDirectory` (`~/Pictures` unless you set another). Enter puts the chosen
one on the desktop, and the shell takes its accent color.

## Change settings

Press `super alt v` for the settings panel, or edit `~/.config/lattice/config.toml`. The running shell takes a
change as soon as you save it, and the panel keeps your comments.

```toml
[general]
weatherLocation = "Paris"

[appearance]
mode = "light"
radiusPanel = 8        # less round
chosenSlant = 0        # nothing leans
```

All of them: [Configuration](config.md).

## Try the lock

```sh
latticectl lock --preview
```

This shows the lock screen in a window. `latticectl lock` locks for real.

## When something is wrong

`latticectl doctor` lists missing tools and mistakes in the settings files. The log of the running shell:

```sh
qs -p ~/.local/share/lattice log
```

That path is for a clone. Then see [Known issues](known-issues.md).
