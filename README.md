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
| ![Settings](docs/images/settings.webp) **Settings**: everything, searchable | ![Lock screen](docs/images/lock.webp) **Lock screen**, also the login screen |

Every part works with the keyboard and the mouse, and nearly every look is a [setting](docs/config.md).
What is done and what is not: [docs/features.md](docs/features.md).

## What it needs

- **Shale.** Windows, workspaces, displays and key binds come from Shale's event stream (protocol 2). On another compositor the
  shell may start, but those parts stay empty.
- **Quickshell 0.3.2** or later, with Qt 6.
- **Nix**, to build `latticectl`, the one compiled part (or Rust, see below).
- Everything else is optional: `latticectl doctor` lists each tool that is missing and what it would turn on.

It is made for my own machines first. Expect to change a few things.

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
offers to add Lattice to Shale's autostart, and lists the missing tools. It changes nothing that is already there.

Two more files to copy from, for Shale's own configuration:

- [examples/shale/keybinds.lua](examples/shale/keybinds.lua): the keys below;
- [examples/shale/rules.lua](examples/shale/rules.lua): blur and motion of the shell's surfaces.

Start it with `latticectl start`. The clock behind the subject of a wallpaper needs one more step, a Python environment with two
models (a large download): `scripts/wallmap install`. The Nix package brings the environment and fetches the models on first use.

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

Inside a part, the lit letter of a row is its key, `esc` goes back. Most of these are Shale binds that call `latticectl`; any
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
| `docs/`, `spec/` | the design, the settings, and why things are as they are |

QML loads at run time: change a file and look. `make check` formats, lints and tests; `make help` lists the rest.
Before changing how something looks, read [docs/design.md](docs/design.md).

## Credits

- The screenshot tool started as [HyprQuickFrame](https://github.com/Ronin-CK/HyprQuickFrame) (MIT, [capture/LICENSE](capture/LICENSE)).
- Icons: [Lucide](https://lucide.dev) (ISC). Fonts: [Geist](https://vercel.com/font) and [0xProto](https://github.com/0xType/0xProto)
  (both SIL Open Font License, in `fonts/`).
- Weather: [Open-Meteo](https://open-meteo.com). Lyrics: [LRCLIB](https://lrclib.net).
- The wallpapers in the pictures are NASA photographs: Bruce McCandless II above the Earth (1984), and the Cosmic Cliffs by
  NASA, ESA, CSA and STScI (2022). The song is only a name.

MIT, see [LICENSE](LICENSE).
