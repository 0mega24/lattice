# Install

Get Lattice with Nix and home-manager, or run it from a clone. It is made for [Shale](https://github.com/0mega24/shale);
on another compositor the shell may start, but windows, workspaces, displays and key binds stay empty.

## What it needs

| Required | |
|---|---|
| [Shale](https://github.com/0mega24/shale) | v0.1.0-rc.1 or later (protocol 3 of the event stream). Last tested with v0.1.0-rc.2 |
| [Quickshell](https://quickshell.org) | 0.3.2 or later, with Qt 6 and its image formats (`qtimageformats`, for WebP) |
| Nix, or Rust | to build `latticectl`, the one compiled part. Nix needs the experimental features `nix-command` and `flakes`. Rust needs 1.85 or later |

The fonts come with it. Every other tool is optional: without one, only its own feature is missing
([optional tools](#optional-tools)).

Do not run another bar, notification daemon or polkit agent beside it: Lattice is all three.

## With Nix and home-manager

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

The package brings the optional tools that nixpkgs has, and the Python environment that finds the subject of a
wallpaper. It downloads the models on first use.

On NixOS, add this to the system configuration, for the password check of the lock screen:

```nix
security.pam.services.lattice = { };
```

On a system that is not NixOS, a Quickshell built by Nix needs nixGL for the graphics card. Lattice uses
`/usr/bin/qs` when there is one.

Then run the [setup](#setup).

## From a clone

```sh
git clone https://github.com/0mega24/lattice ~/.local/share/lattice
cd ~/.local/share/lattice
make build
```

`make build` uses Nix. Without Nix, build the helper with Rust and put it where the shell looks:

```sh
cargo build --release --manifest-path helper/Cargo.toml
mkdir -p .runtime/helper/bin
cp helper/target/release/latticectl .runtime/helper/bin/
```

`latticectl` is then `~/.local/share/lattice/bin/latticectl`. After a `git pull` that changes `helper/`, build
again.

## Setup

In a clone:

```sh
bin/latticectl setup
```

With the Nix package:

```sh
latticectl setup
```

It does three things, and changes nothing that is already there:

1. It makes `~/.config/lattice/config.toml` from
   [the example](../examples/config.toml), when you have none.
2. It offers to add Lattice and the clipboard history to `~/.config/shale/autostart.lua`. It asks before it writes;
   `--yes` writes without asking.
3. It lists the tools that are missing, and says which PAM service the lock uses.

`latticectl doctor` prints that list again, and checks your settings files.

The lock screen checks your password with the PAM service `lattice`. Without that, it uses the one in
[lock/pam](../lock/pam/quickshell) where `/etc/pam.d/system-auth` exists, and `login` elsewhere.

Next: [Quick start](quick-start.md).

## Optional tools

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

Some features need more than a command:

- **Wallpaper colors.** The accent comes from the wallpaper without help. The tone of the panels, and the colors of
  Ghostty and Neovim, come from the [gowall fork](https://github.com/0mega24/gowall). It must write
  `~/.local/state/gowall/quickshell.json` with a `background` color.
- **Video wallpapers** need the QML module of Qt Multimedia (`qt6-multimedia` and `qt6-multimedia-ffmpeg` on Arch).
  To be light they also need a VA-API driver (`intel-media-driver` on Intel); without one the processor decodes
  the video.
- **The clock behind the subject of a wallpaper**, in a clone, needs a Python environment with models. Run
  `scripts/wallmap install`. See [Wallpaper layers](wallpaper-layers.md).

Lattice also uses these services when they run: PipeWire, NetworkManager, BlueZ, UPower, power-profiles-daemon,
logind (or elogind) and polkit.
