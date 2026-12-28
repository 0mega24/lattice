# Keys and commands

Open any part of Lattice from the keyboard or a script. The keys are the ones of
[examples/shale/keybinds.lua](../examples/shale/keybinds.lua): they are Shale binds that call `latticectl`, and you
can change them there.

## Keys

| Keys | |
|---|---|
| `super d` | launcher |
| `super shift d` | launcher, on the windows |
| `super a` | dashboard |
| `super .` | controls |
| `super n` | notifications |
| `super tab` | all windows (the overview of Shale) |
| `super e` | a key on every window, to go there |
| `super shift tab` | a key on every window, to close it |
| `super alt w` | wallpapers |
| `super alt v` | settings (opens on Appearance) |
| `super alt p` | displays |
| `super alt e` | arrange the desktop widgets |
| `super shift s` | screenshot of an area |
| `super ctrl s` | screenshot of the screen |
| `super alt c` | color picker |
| `super shift r` | record |
| `super alt x` | lock |
| `super ,` | log out, restart, power off |
| `super /` | all shortcuts, with search |

## In the launcher

Type to search apps, or start with one of these:

| Sign | Searches or does |
|---|---|
| `@` | windows |
| `>` | run a command |
| `=` | calculate |
| `:` | symbols and emoji |
| `?` | shortcuts |
| `#` | clipboard history |
| `!` | actions of the shell |
| `+` | a reminder |

`ctrl o`, or a right click, shows what else can be done with a hit. `ctrl d` puts an app on the desktop, or keeps a
copied entry. `^` or the up key lifts all apps.

## In a panel

The lit letter of a row is its key, `esc` goes back, and holding `alt` shows the other keys.

## Commands

```text
latticectl start | restart | stop | lock | suspend | sleep-lock
latticectl doctor | setup [--yes]
latticectl open PANEL | launcher [QUERY] | close | wallpaper FILE [SHADER]
latticectl screenshot [region | window | screen | record | full | pick] | record | shot-keys
latticectl labels [ACTION]      a key on every window; ACTION is a command of Shale, {} is the window
latticectl authix [toggle | open | close | lock | status | accounts | copy NAME | add SOURCE | search QUERY]
latticectl FUNCTION [ARGS]     any other function of the running shell
latticectl run HELPER [ARGS]   a helper of the shell
```

`latticectl help` prints this. Some of the other functions:

| Command | What it does |
|---|---|
| `latticectl mode`, `latticectl setMode light` | switch or set light and dark |
| `latticectl remind "in 20 min tea"` | add a reminder |
| `latticectl dnd` | do not disturb on or off |
| `latticectl caffeine` | keep awake on or off |
| `latticectl overview` | the band of the workspaces |
| `latticectl island` | open or close the song in the island |
| `latticectl wallpapers` | the wallpaper picker |
| `latticectl layers` | cut the layers of the wallpaper again |

A command that calls the shell starts it first when none runs.
