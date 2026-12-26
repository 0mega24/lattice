# Lattice

A desktop shell for the [Shale](https://github.com/0mega24/shale) Wayland compositor, made with
[Quickshell](https://quickshell.org). Bar, launcher, dashboard, controls, notifications, overview, wallpapers,
screenshots, desktop widgets, lock and login screen: one design, one settings file, one set of colors, taken from your wallpaper.

![The desktop: a large clock behind an astronaut, with weather and system widgets](docs/images/desktop.webp)

The idea is that **the bar is folded**. Every piece of it is a slice of a band that runs from edge to edge: press one and it
opens in its place, with its neighbors still folded beside it.

![Opening the dashboard, the controls, the launcher and the wallpaper picker](docs/images/demo.webp)

| | |
|---|---|
| ![Dashboard](docs/images/dashboard.webp) **Dashboard**: system, music, calendar, weather, storage, work | ![Controls](docs/images/controls.webp) **Controls**: power, messages, levels, Bluetooth, Wi-Fi, switches |
| ![Launcher](docs/images/launcher.webp) **Launcher**: apps, windows, commands, calculator, symbols, clipboard | ![Wallpapers](docs/images/wallpapers.webp) **Wallpapers**: browse, frame, pick the accent |
| ![Overview](docs/images/overview.webp) **Overview**: every workspace with its windows | ![Screenshots](docs/images/capture.webp) **Screenshots**: save, copy, edit, pin, copy text, record |
| ![Dock](docs/images/dock.webp) **Dock** and shortcuts on the desktop, with menus | ![After a screenshot](docs/images/shot.webp) **After a screenshot**: edit, pin, copy its text |
| ![Settings](docs/images/settings.webp) **Settings**: everything, searchable | ![Lock screen](docs/images/lock.webp) **Lock screen**, also the login screen |

Every part works with the keyboard and the mouse, and nearly every look is a [setting](docs/config.md).

- [Features](#features)
- [Status](#status)
- [What it needs](#what-it-needs): dependencies, required and optional
- [Install](#install)
- [Keys](#keys)
- [Configure](#configure)
- [Works with](#works-with): integrations
- [The code](#the-code)

## Features

**Bar and island**
- Workspaces, the title of the window, status icons, tray with its menus, a sign while the microphone or camera is in use.
- Each display can have its own set of parts. The bar is solid over a single full window and can hide.
- The island in the middle shows the clock, the song, volume and brightness, messages, reminders and lyrics, each in its turn.
- Click a status icon for its section alone; double click for all of them.

**Panels**
- Dashboard: system load with a graph for each processor and graphics card, music, calendar, weather, drives, work.
- Controls: power menu, notifications, battery with its graph, sound for each program, outputs and inputs, Bluetooth, Wi-Fi, VPN,
  one-time codes, quick settings.
- Launcher: apps and their actions, windows, commands, calculator, 2,900 symbols and emoji, clipboard history with kept entries and
  picture previews, reminders in plain words, shell actions.
- Overview of all workspaces. Search in the keyboard shortcuts of the compositor.
- Settings with search, and a map of your displays to drag, test and undo.

**Desktop**
- Widgets: clock, date, calendar, weather, music, system, storage, and shortcuts to apps, files, links and commands. Drag them,
  or arrange them with the keys, on any display.
- A clock that stands behind the subject of the wallpaper. Widgets and load graphs can stand between its layers too.
- Rain, snow, mist, smoke, motes or an aurora between those layers, which the pointer moves. Off until you turn it on.
- Dock with pinned, often used and running apps.
- On-screen keyboard, night light, keep awake, do not disturb.

**Wallpapers and colors**
- A picker with search, color families, framing and an accent for each picture. More than one display can share a wallpaper.
- Transitions made as shaders, one of them along the outline of the subject.
- The whole shell takes its colors from the wallpaper, light or dark, and hands them to other programs ([Works with](#works-with)).

**Screenshots**
- Area, window or screen; save, copy, edit, pin on the screen, copy the text, send to a phone; record video or GIF with sound.
- A color picker with a loupe.

**Lock and login**
- Lock screen with music, battery and a power menu; it locks before sleep. The same design as login screen and for password questions.

**Make it yours**
- More than 200 settings, in one TOML file, in Nix or in the settings panel. A change shows at once.
- [Plugins](plugins/README.md) for the bar, the launcher and the dashboard.
- All words are in one file, so a [translation](lang/README.md) is one more file.

Each part in detail, with its settings: [docs/features.md](docs/features.md). What is wrong or missing: [docs/known-issues.md](docs/known-issues.md).

## Status

Lattice 0.1.0-rc.1 is the first release, a release candidate to try before 0.1.0. Settings and commands may still change.

The maintainer uses it every day on two machines: a laptop with Intel Iris Xe graphics, and a desktop with three
displays and NVIDIA graphics. Lattice is made for those machines first, so expect to change a few things for yours.
It has never been tried on AMD graphics, and it has not been tested with a real phone through KDE Connect. It was last
tested with Shale v0.1.0-rc.2.

Known issues are listed in [docs/known-issues.md](docs/known-issues.md).

## What it needs

| Required | |
|---|---|
| **[Shale](https://github.com/0mega24/shale)** | the compositor. It needs v0.1.0-rc.1 or later (protocol 3 of the event stream) and was last tested with v0.1.0-rc.2. Windows, workspaces, displays and key binds come from there. On another compositor the shell may start, but those parts stay empty. |
| **[Quickshell](https://quickshell.org) 0.3.2** or later | with Qt 6 and its image formats (`qtimageformats`, for WebP) |
| **Nix**, or **Rust** | to build `latticectl`, the one compiled part. Nix needs flakes turned on (the experimental features `nix-command` and `flakes`). |

The fonts come with it. Everything else is optional: without a tool only its own feature is missing. The Nix package brings all that
nixpkgs has; `latticectl doctor` lists what is missing on your machine.

<details>
<summary>Optional tools, and what each one turns on</summary>

<!-- tools: made by `make docs` from data/tools.json -->

| Command | Package in nixpkgs | For |
|---|---|---|
| `grim` | grim | screenshots, window previews, the lock background |
| `tesseract` | tesseract | copy the text of a capture |
| `satty` | satty | edit a capture |
| `magick` | imagemagick | the color picker, a capture over more than one screen |
| `wl-copy` | wl-clipboard | copy from capture, the launcher and the color picker |
| `cliphist` | cliphist | clipboard history in the launcher (# mode); needs `wl-paste --watch cliphist store` running |
| `fc-list` | fontconfig | leaves out the symbols that no font can draw (: mode of the launcher) |
| `wf-recorder` | wf-recorder | screen recording |
| `ffmpeg` | ffmpeg | recording and screenshot conversion, video wallpapers |
| `wlsunset` | wlsunset | night light |
| `wlopm` | wlopm | turn screens off (Shale does it itself) |
| `wtype` | wtype | on-screen keyboard, launcher typing |
| `notify-send` | libnotify | notifications from capture and authix |
| `rfkill` | util-linux | Bluetooth radio switch |
| `brightnessctl` | brightnessctl | brightness keys |
| `playerctl` | playerctl | media keys of the example Shale binds |
| `nmcli` | none | notices a change of the network (comes with NetworkManager) |
| `pactl` | pulseaudio | volume keys, sound in recordings |
| `qalc` | libqalculate | calculator in the launcher (= mode) |
| `curl` | curl | weather, lyrics and calendars |
| `xdg-open` | xdg-utils | open saved screenshots and recordings |
| `gowall` | none | wallpaper colors for the theme (the 0mega24/gowall fork; nixpkgs gowall is another program) |
| `authix` | none | authenticator panel |
| `kdeconnect-cli` | none | send a capture to a phone |
| `bd` | none | work piece of the dashboard (ready tasks) |
| `hc` | none | work piece of the dashboard (agent terminals) |
| `rembg` | none | outline wallpaper transition maps (install: scripts/wallmap install) |

<!-- /tools -->

</details>

Video wallpapers also need the QML module of Qt Multimedia (`qt6-multimedia` and `qt6-multimedia-ffmpeg` on Arch), and to be light a
VA-API driver for your graphics (`intel-media-driver` on Intel): without one the processor decodes the video.

Services that it uses when they run: PipeWire, NetworkManager, BlueZ, UPower, power-profiles-daemon, logind (or elogind), polkit.

## Install

### With Nix and home-manager

```nix
{
  inputs.lattice.url = "github:0mega24/lattice";

  # in your home-manager configuration
  imports = [ inputs.lattice.homeManagerModules.default ];
  programs.lattice = {
    enable = true;
    settings = {
      weatherLocation = "Paris";
      wallpaperDirectory = "~/Pictures/Wallpapers";
    };
  };
}
```

On NixOS add `security.pam.services.lattice = { };` to the system configuration, for the password check of the lock screen.
Then run `latticectl setup`.

### From a clone

```sh
git clone https://github.com/0mega24/lattice ~/.local/share/lattice
cd ~/.local/share/lattice
make build
bin/latticectl setup
```

`make build` uses Nix. Without it, build the helper with Rust and link it to where the shell looks:

```sh
cargo build --release --manifest-path helper/Cargo.toml
mkdir -p .runtime/helper/bin
cp helper/target/release/latticectl .runtime/helper/bin/
```

### Setup

`latticectl setup` makes `~/.config/lattice/config.toml` from [examples/config.toml](examples/config.toml) when you have none,
offers to add Lattice and the clipboard history to Shale's autostart, and lists the missing tools. It changes nothing that is
already there. Do not run another bar, notification daemon or polkit agent beside it: Lattice is all three.

The lock screen checks your password with the PAM service `lattice`, or `login` when there is none.

Two more files to copy from, for Shale's own configuration:

- [examples/shale/keybinds.lua](examples/shale/keybinds.lua): the keys below;
- [examples/shale/rules.lua](examples/shale/rules.lua): blur and motion of the shell's surfaces.

Start it with `latticectl start`. The clock behind the subject of a wallpaper needs one more step, a Python environment with two
models (about 500 MB): `scripts/wallmap install`. How it works: [docs/wallpaper-layers.md](docs/wallpaper-layers.md). The Nix package brings the environment and fetches the models on first use.

## Keys

| Keys | |
|---|---|
| `super d` | launcher; type to search, or start with `@` windows, `>` run, `=` calculate, `:` symbols, `#` clipboard, `+` reminder, `?` shortcuts |
| `super a` | dashboard |
| `super .` | controls |
| `super n` | notifications |
| `super tab` | all windows (the overview of Shale); a press on the current workspace in the bar shows the workspaces |
| `super e` | a key on every window, to go there |
| `super alt w` | wallpapers |
| `super alt v` | settings |
| `super alt e` | arrange the desktop widgets |
| `super shift s` | screenshot; `super shift r` records |
| `super alt x` | lock |
| `super ,` | log out, restart, power off |
| `super /` | all shortcuts, with search |

Inside a part, the lit letter of a row is its key, `esc` goes back, and holding `alt` shows the other keys. In the launcher
`ctrl o` (or a right click) shows what else can be done with a hit, and `ctrl d` puts an app on the desktop or keeps a copied entry. The keys are Shale binds that call `latticectl`; any
function of the shell can be bound the same way (`latticectl help`).

## Configure

Settings live in `~/.config/lattice/config.toml`. The running shell takes a change as soon as you save it, and the settings
panel writes to the same file without touching your comments.

```toml
wallpaper = "~/Pictures/Wallpapers/dawn.jpg"

[general]
weatherLocation = "Paris"

[appearance]
mode = "light"
fontClock = "Geist"
radiusPanel = 8        # less round
chosenSlant = 0        # nothing leans

[bar]
left = ["mark", "workspaces", "window"]
islandSide = ["battery"]

[[widgets]]
item = "weather"
screen = "primary"
x = -24
y = 60
```

- All settings with their values and defaults: [docs/config.md](docs/config.md).
- Another language, or other words: [lang/README.md](lang/README.md).
- Your own parts of the bar, the launcher and the dashboard: [plugins/README.md](plugins/README.md).

## Works with

| With | What |
|---|---|
| Shale | windows, workspaces, displays, key binds, blur behind the glass |
| PipeWire | volume of each program, outputs and inputs, who uses the microphone or camera |
| NetworkManager, BlueZ | Wi-Fi, VPN, Bluetooth devices |
| UPower, power-profiles-daemon | battery, power mode |
| Media players (MPRIS) | song, cover and controls in the island, dashboard, desktop and lock screen; lyrics from [LRCLIB](https://lrclib.net), off by default |
| Notifications, tray icons, polkit | it is the notification server, the tray and the password agent of the session |
| PAM, greetd, logind | lock screen, login screen, lock before sleep |
| Calendars | any calendar with an iCal address, such as the secret address of a Google calendar |
| [Open-Meteo](https://open-meteo.com) | weather, no account needed |
| KDE Connect | sends a screenshot to a phone (not tested yet) |
| Satty, Gradia | editors for screenshots |
| GTK, libadwaita, Qt and browsers | light or dark, through the desktop portal |
| Spotify, Vesktop | the colors of the wallpaper, for the Spicetify theme `spotifyTheme` and the Vesktop theme `vesktopTheme`, which is made from [Midnight](https://github.com/refact0r/midnight-discord) |
| Ghostty, Neovim | the colors of the wallpaper, through [gowall](https://github.com/0mega24/gowall) (a fork) |
| authix | one-time codes. Optional, and not public yet: nothing else needs it |
| beads (`bd`), herdr (`hc`) | tasks that are ready and running agents, in the work piece of the dashboard |
| Nix, home-manager | a package, and a module with every setting as an option |

Weather, lyrics and calendars come from the internet, each only when you turn it on.

## The code

| Path | |
|---|---|
| `shell.qml` | the shell; `lock.qml`, `greeter.qml` and `capture.qml` start the lock, login and screenshot programs |
| `surfaces/`, `widgets/` | what you see: bar, panels, desktop widgets |
| `components/`, `theme/` | shared parts, colors, sizes, motion |
| `services/` | the state behind it: sound, network, windows, weather |
| `config/`, `data/`, `lang/` | reading the settings, the list of all settings, every word on the screen |
| `lock/`, `capture/` | the parts of the lock and of the screenshot tool |
| `helper/` | `latticectl`, in Rust |
| `examples/` | configuration to start from |
| `docs/` | how it fits together, the design, each part, the settings, known issues |

QML loads at run time: change a file and look. `make check` lints and tests, `make look` takes a picture of every surface; `make help` lists the rest.
How the programs fit together: [docs/architecture.md](docs/architecture.md). Before changing how something looks, read
[docs/design.md](docs/design.md). To take part: [CONTRIBUTING.md](CONTRIBUTING.md). Security problems: [SECURITY.md](SECURITY.md).

## Credits

- The screenshot tool started as [HyprQuickFrame](https://github.com/Ronin-CK/HyprQuickFrame) (MIT, [capture/LICENSE](capture/LICENSE)).
- Icons: [Lucide](https://lucide.dev) (ISC, some from Feather, MIT; [licenses/lucide.txt](licenses/lucide.txt)). Fonts: [Geist](https://vercel.com/font) and [0xProto](https://github.com/0xType/0xProto)
  (both SIL Open Font License, in `fonts/`).
- The noise in some shaders uses "Hash without Sine" by Dave Hoskins (MIT,
  [licenses/hash-without-sine.txt](licenses/hash-without-sine.txt)).
- Weather: [Open-Meteo](https://open-meteo.com). Lyrics: [LRCLIB](https://lrclib.net).
- The colors for Vesktop follow the options of [Midnight](https://github.com/refact0r/midnight-discord) by refact0r
  (MIT, [licenses/midnight.txt](licenses/midnight.txt)).
- The wallpapers in the pictures are not part of Lattice. They are from NASA: Bruce McCandless II above the Earth (1984); the Cosmic
  Cliffs (NASA, ESA, CSA, STScI, 2022); a self-portrait of the rover Curiosity (NASA/JPL-Caltech/MSSS); Earthrise (Apollo 8, 1968);
  the Great Red Spot of Jupiter (NASA/JPL-Caltech/SwRI/MSSS/Björn Jónsson, 2017); the Blue Marble (Suomi NPP, 2012); Buzz Aldrin on
  the Moon (Apollo 11, 1969); Saturn, also the cover of the song (NASA/JPL/Space Science Institute, 2008). The song is only a name.

MIT, see [LICENSE](LICENSE).
