# Lattice

**A desktop shell for the [Shale](https://github.com/0mega24/shale) Wayland compositor**, made with
[Quickshell](https://quickshell.org). For people who want one design from the bar to the lock screen.

![Opening the dashboard, the controls, the launcher and the wallpaper picker](docs/images/demo.webp)

**Docs: [docs.omega24.dev/lattice](https://docs.omega24.dev/lattice/)**

## What it does

The idea is that **the bar is folded**: every piece of it is a slice of a band from edge to edge. Press one and it opens in its
place, with its neighbors still folded beside it.

- **Bar and launcher.** Applications, clipboard, emoji, reminders and a sheet of your keys.
- **Dashboard and panels.** Notes, weather, power profiles and controls.
- **Overview.** Live workspaces and windows, with search.
- **Wallpapers.** A picker, transitions and effects, colors for the whole shell from the picture, and a clock that can stand
  behind its subject.
- **Desktop.** Widgets, a dock, shortcuts, a system readout and lyrics.
- **Screenshots, lock and login screen** in the same look.
- **One settings file**, a settings window for it, and [plugins](https://docs.omega24.dev/lattice/plugins/) in QML.

## Install

It needs Shale v0.1.0-rc.1 or later (last tested with v0.1.0-rc.2), Quickshell 0.3.2 or later with Qt 6 and
`qtimageformats`, and Nix with flakes or Rust to build `latticectl`. Do not run another bar, notification daemon or
polkit agent beside it.

With Nix and home-manager:

```nix
{
  inputs.lattice.url = "github:0mega24/lattice";

  # in your home-manager configuration
  imports = [ inputs.lattice.homeManagerModules.default ];
  programs.lattice.enable = true;
}
```

On NixOS also add `security.pam.services.lattice = { };` to the system configuration, then run `latticectl setup`.

From a clone:

```sh
git clone https://github.com/0mega24/lattice ~/.local/share/lattice
cd ~/.local/share/lattice
make build
bin/latticectl setup
```

[Install](https://docs.omega24.dev/lattice/install/) has the way without Nix, and the optional tools.

## First use

Start it with `latticectl start` (in a clone, `bin/latticectl start`). `latticectl setup` offers to add that to
Shale's autostart. Lattice binds no keys by itself: copy the ones you want from
[examples/shale/keybinds.lua](examples/shale/keybinds.lua). With those, `super d` opens the launcher, `super a` the
dashboard, `super alt w` the wallpapers, `super alt v` the settings and `super /` lists all shortcuts.
More: [Quick start](https://docs.omega24.dev/lattice/quick-start/).

## Status

Lattice 0.1.0-rc.1 is the first release, a release candidate to try before 0.1.0. Settings and commands may still
change. The maintainer uses it every day on a laptop with Intel Iris Xe graphics and on a desktop with three displays
and NVIDIA graphics, so expect to change a few things for your machine. It has never been tried on AMD graphics, and
not with a real phone through KDE Connect. See [known issues](https://docs.omega24.dev/lattice/known-issues/).

## Docs

- [Quick start](https://docs.omega24.dev/lattice/quick-start/): start it, bind the keys, pick a wallpaper
- [Features](https://docs.omega24.dev/lattice/features/): what each part does, with pictures
- [Keys and commands](https://docs.omega24.dev/lattice/keys/): the binds and `latticectl`
- [Configuration](https://docs.omega24.dev/lattice/config/): every setting and its default
- [Plugins](https://docs.omega24.dev/lattice/plugins/): your own parts of the bar, launcher and dashboard
- [Languages](https://docs.omega24.dev/lattice/languages/): translate the shell

## Build and contribute

`make build` compiles the shaders and `latticectl`; QML loads at run time, so change a file and look. `make check`
lints and tests, `make look` takes a picture of every surface, `make help` lists the rest. How the programs fit
together: [docs/architecture.md](docs/architecture.md). Before changing how something looks, read
[docs/design.md](docs/design.md). To take part: [CONTRIBUTING.md](CONTRIBUTING.md). Security problems:
[SECURITY.md](SECURITY.md).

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

## License

MIT, see [LICENSE](LICENSE).
