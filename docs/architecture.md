# Architecture

How the parts fit together, and the rules that are easy to break. The look is in [design.md](design.md).

## Programs

Each QML file at the root is a Quickshell process of its own. Quickshell reads nothing outside the folder of the file it starts, so
all of them start from the root and share files by relative path.

| File | Program |
|---|---|
| `shell.qml` | the shell |
| `lock.qml` | the lock, started by `latticectl lock`. It imports no `qs.theme` or `qs.services`: it must come up without the shell |
| `greeter.qml` | the login screen: the lock's surface as a greetd greeter |
| `capture.qml` | the screenshot tool |
| `preview.qml` | the lock in a window (`latticectl lock --preview`) |

`latticectl` (`helper/`, Rust) is what key binds and scripts call, and `latticectl run NAME` starts a helper of the shell: readings,
network, displays, thumbnails, colors, recording. The helpers talk to the kernel, D-Bus and Wayland themselves. Only the file for
NVIDIA's library has `unsafe`. `scripts/wallmap`, which finds the subject and the layers of a wallpaper, is Python because it runs models:
see [wallpaper-layers.md](wallpaper-layers.md).

A helper that runs as long as the shell, or for minutes, is a `Child` (`services/Child.qml`): the kernel ends it with the shell, also
after a crash.

## Settings

`data/settings.json` is the one list of settings. The settings panel, `docs/config.md`, the home-manager options and the checks of
`latticectl doctor` come from it. Values come in four layers, each over the one before:

1. the defaults in `data/settings.json`;
2. `defaults.toml`: the `settings` of the home-manager module;
3. `config.toml`: the user's file, also written by the panel, which changes only the value and keeps comments and order;
4. `fixed.toml`: the Nix settings with `mutableSettings = false`. The panel shows them and does not change them.

`config/layers.js` and `config/toml.js` read them for every program, without a process, so the lock knows its look at its first
frame. Unknown names stay in the file and do nothing. TOML dates are refused. State that only programs read is JSON
(`~/.local/state/lattice/state.json`). `transition.json` next to it tells how the wallpaper changes, at the moment the change
starts, for programs that move with it: picture, time, shader and its values. `lock.json` does the same for the fade of the lock.

## Lock

- **Password.** `latticectl lock` picks the PAM service: `/etc/pam.d/lattice`; else `lock/pam/quickshell` where
  `/etc/pam.d/system-auth` exists; else `login`. `latticectl doctor` prints the choice.
- **What it knows of the desktop** is the `desktop` part of `state.json`, which the shell writes: picture, clock place, weather and the
  number of notifications in all and for each app, never their text. The lock works without it. Other programs read it too.
- **Sleep.** `latticectl sleep-lock` holds logind's delay and calls the lock until it answers `locked`, which means that every screen
  has shown a frame without the desktop. It uses nine tenths of the delay (`InhibitDelayMaxSec`). One runs per session, and it ends
  with the session.
- **Unlocking.** A timer ends the lock, not the animation. The power menu runs nothing by itself: the next right password does the
  chosen act instead of unlocking.

## Login screen

`greeter.qml` reads `config.toml`, `state.json` and `~/.face` as the lock does: the host puts copies where the greeter user can read them.
The variables it takes are in the head of the file. The compositor, the user and the session command are the host's. **Keep a text login as
the fallback:** when the QML does not load there is no prompt.

## Desktop

- A widget is `{ item, screen, x, y }`. A negative place counts from the right or bottom edge, so a layout holds at another
  resolution. `screen` is `primary` or an output; a widget of a missing screen waits for it.
- Each widget has a small window of its own. A window as large as the screen would cost three full buffers.
- `services/Stage.qml` is what the living wallpaper shares over all screens: one clock and one unit of length, so rain goes on from one screen to
  the next; the level it follows; and the pointer, which the wallpaper's own surface reports (widgets let it through). It steps only while
  something counts itself in. Smoke does so only for the seconds in which some is left.
- What goes behind what: `DeepClock` reads the masks of the picture once, as small grids; `Widgets.depths` and the load graph ask them by
  place. A side screen with another picture has no layers, so there all is in front.
- The layer names start with `quickshell-`; Shale's rules match them (`examples/shale/rules.lua`).

## Shale

All state of windows, workspaces, displays and key binds comes from Shale's event stream (`docs/stream.md` in its repo, protocol 3): one
socket, the full state first, then each change. Nothing polls, and nothing starts `shalec`.

- `services/Stream.qml` is the connection. It comes back by itself, with a pause that grows to 8 s. Commands go over it too.
- `services/messages.js` turns the messages into state and replaces only the parts that changed: a new title does not rebuild the bar.
- `services/Shale.qml` holds the state. A surface draws the properties it is given and does not know where they come from.
- `helper/src/shale.rs` is the same for `latticectl`; the login screen has a connection of its own.
- Tabs: Shale draws the fields, moves them with the window and takes the input. `surfaces/TabTitles.qml` writes on them, one small surface
  in the layer `bottom` for each row. It asks Shale for the colors after each load of its config, so the words stand out from any of them.
- What only a newer Shale says is optional, and nothing breaks without it: the `label` of a bind (else `keynames.js` puts its command into
  words), `keyboard` (layout and caps lock, told in the island; the switch "Keyboard layout" with two or more), `stay_awake` (the switch
  "Keep awake" and it follow each other) and `held_awake`. Screens off is `monitor all --awake false`, or `wlopm` where Shale refuses it.
- Keys on windows: `latticectl labels [ACTION]` calls the IPC function `labels(action)`, one string that is split at spaces, so an
  argument can have no space in it. The shell only draws; for a move with the keys Shale keeps the keyboard.

## Power and speed

The shell runs all day, so what counts is what it does while nothing happens. Measured on a laptop (i7-1355U, 1920x1200) on
2026-12-24:

| Situation | Frames a second | Processor, of one core |
|---|---|---|
| nothing happens | about 1 | 0.7 %, with all helpers |
| music plays, a window over the desktop | 20 (8 on battery) | about 6 % |
| music plays, empty desktop with the song widget | 60 in all windows | about 12 % |
| an effect on the wallpaper, empty desktop | 30 (`effectRate`) | about 3 %, and 20 % of the graphics at its low clock |
| smoke | 0 at rest, 30 while the pointer moves it | 0; about 7 % and 27 % of the graphics |
| graphs by depth, empty desktop | in the first moment after a reading, every 2 s (0 more without `loadGlide`) | about 3 %, and 5 % of the graphics |
| layers that move with the pointer (`parallax`) | 0 at rest | 0; about 10 % while it moves |
| all of that at once with mist, empty desktop | 30 | about 5 % and 21 % of the graphics; 17 % and 35 % while the pointer moves |
| graphs and mist over two displays | 30 | about 7 % and 25 % of the graphics |
| a video wallpaper, 1080p at 30, empty desktop | 30 | about 7 % with a VA-API driver that decodes it, 33 % without; 100 MB more memory |
| effects, graphs or a video with a tiled window over them; effects and video on battery | 0 more | 0 more |

Memory (PSS of the shell) was between 95 and 165 MB in daily use, and up to 300 MB in a test that opened every panel. Start to loaded
takes 0.4 to 0.6 s. Opening and closing the five large panels ten times leaves
the memory where it was after the second time.

Rules that keep it so:

- **A frame costs more than the code behind it.** The compositor blurs the glass again for each one. Nothing animates without an end while the
  user does nothing; what follows the music takes steps (`barsRate`, `barsRateBattery`).
- **No polling for what sends events.** Windows, network, sound, battery and mounts send events. Readings of the load have no
  event: one helper reads them every 2 s while something shows them, every 10 s to watch for a busy part, else never.
- **What nobody sees rests.** A part counts itself in with `Uses` while it shows. Desktop widgets rest under tiled windows, and the
  readings stop while the session is away.
- **Heavy work runs once and is kept:** previews, side pictures and subject maps are in `~/.cache`.

To count frames, start the shell with `QSG_RENDER_TIMING=1` and
`QT_LOGGING_RULES="qt.scenegraph.time.renderloop.debug=true"`, and count `frame rendered` in its log.
