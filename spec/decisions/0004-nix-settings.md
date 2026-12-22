# 0004: Typed Nix options, and settings the panel can not change

Date: 2026-12-22. Status: accepted.

## Context
The home-manager module took any JSON as `settings` and wrote it to `defaults.json`. A typo passed the
build and did nothing. A value once changed in the settings panel (`config.json`) won over Nix for good, so
a later change in Nix had no effect and gave no message. The lock read `config.json` only, so a wallpaper or a
mode set in Nix never reached it.

## Decision
- `nix/hm-module.nix` makes one option per entry of `data/settings.json`: type, range and choices. An unknown
  or wrong setting fails the build. There is no second list to keep up to date.
- `programs.lattice.mutableSettings` (default true, named after `users.mutableUsers`). True: as before,
  `settings` are defaults and the panel wins. False: they go to `fixed.json`, a fourth layer over
  `config.json`, and the panel shows them as set in nix.
- Only the settings set in Nix are fixed. The rest, for example the wallpaper, stay free.
- `config.json` keeps the user's own value of a fixed setting, so it is back when the setting is freed.
- The lock reads the same files in the same order.

## Consequences
- `config.json` keeps its format.
- `latticectl` calls and binds that change a fixed setting (mode, do not disturb) do nothing but log a warning.
