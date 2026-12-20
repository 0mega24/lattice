# Lattice

Quickshell desktop shell for the Shale compositor. Carbon layout and motion, Material
container-transform morphing, keyboard-native panels. Colours come from the wallpaper.

Status: in daily use (started by `~/.config/shale/autostart.lua`). Feature state: docs/features.md.

## Build and test

QML loads at run time: there is no compile step. The verbs enter the dev shell (`nix develop`: Qt 6
`qmlformat` and `qsb`, `node`, `python3`) when you are not in it. Do not install tools globally. The running
shell uses the system Quickshell (`/usr/bin/qs`) when there is one: see `scripts/qs`.

| Job | Command |
|---|---|
| All targets | `make help` |
| Merge check: format check, parse lint, unit tests | `make check` |
| Format check and parse lint only | `make quick` |
| Compile changed shaders (`.frag` to `.qsb`) | `make build` |
| Test (pure logic, and the shape and icon rules in `tests/style.mjs`) | `make test` |
| Lint, format | `make lint`; `make fmt` / `make fmt-check` |
| Run in the foreground; remove Python caches | `make run`; `make clean` |
| Regenerate `docs/config.md` from `data/settings.json` | `make docs` |
| Call the running shell | `bin/latticectl <ipc function> [args]`, for example `latticectl open controls` |
| Check the tools and config files; first setup (config folder, Shale autostart lines) | `bin/latticectl doctor`; `bin/latticectl setup [--yes]` |
| Package (share/lattice, `latticectl` with the tools on PATH); all Nix checks | `nix build .#lattice`; `nix flake check` |

`make check` parses QML but does not load it. A type or property error shows only when Quickshell loads
the file: after a change, read the live log (`qs -p ~/projects/lattice log`) for "Failed to load".

## Folder map

| Path | Content |
|---|---|
| `shell.qml` | Root. Starts services, IPC target `lattice`, idle lock, palette sync. |
| `theme/` | Theme (8 px grid, sizes), Motion (Carbon durations and curves), Colors (wallpaper roles). |
| `config/` | Config (layers in `layers.js`: schema defaults, `defaults.json`, `config.json`; live reload), Store (`~/.local/state/lattice/state.json`), ShellState (open panel, origin rect, levels). |
| `services/` | One singleton for each system (Audio, Network, Bt, Media, Notifs, Shale, Keybinds, ...). |
| `components/` | Shared parts. Every surface is a `Panel` of `Entry` rows with key chips. `icons.js` is the one Lucide icon set. |
| `surfaces/` | Bar, Island, PanelHost (container transform) and the panels it hosts. |
| `lock/` | Separate Quickshell process for the session lock, started by `scripts/lock-session`. Its own config root: `lock/icons.js` links to `components/icons.js`. PAM service: `pam_service` in `scripts/lock-session` (decision 0002). |
| `bin/latticectl` | Entry point for Shale binds and scripts. |
| `scripts/` | Helpers (stats, capture, lock session, colour sync). |
| `plugins/` | Scoped plugins (`plugin:<name>` in Config.bar); see `plugins/README.md`. |
| `tests/` | Node unit tests, run by `make test`. |
| `data/` | `settings.json`: every setting (type, default, label, row key, help); the settings panel rows and `docs/config.md` come from it. `tools.json`: each external command, its nixpkgs package and the feature it enables (the package and `latticectl doctor` read it). `symbols.json`. |
| `flake.nix`, `nix/` | Dev shell, package (`nix/package.nix`), checks, home-manager module (`nix/hm-module.nix`). |
| `spec/decisions/` | Numbered decision records (NNNN-slug.md). |
| `docs/` | `features.md`, `progress.md`, `known-issues.md`, `model-routing.md`, `briefs/`. |

## Rules for this repo

- Singletons use `pragma Singleton` and `import qs.<dir>`. No qmldir files (the lock root excepted).
- Do not name a type after a QtQuick type (`Row`, `State`, ...): the QtQuick type shadows it.
  This is why the rows are `Entry` and the state singleton is `Store`.
- Do not declare a property that QtQuick declares FINAL (`top`, ...): the config fails to load.
- Layer-shell namespaces keep the `quickshell-` prefix. Shale rules (`~/.config/shale/rules.lua`) match it.
- Colours: only red, green and yellow are fixed. All other roles come from Colors.qml.
- Shapes: rows r6, chips r4, groups r12, panels r14 by default (`radiusPanel` sets all four), nested corners concentric (`Theme.inner`). No pills;
  focus is a 2 px accent ring. Icons are Lucide names from `components/icons.js`. `tests/style.mjs` checks this.
- A new setting goes in `data/settings.json` and as a typed property with no default in `Config.qml`
  (`tests/config.mjs` checks both), then `make docs`. A setting with a section gets its settings row from the
  schema; hand-made rows are only for actions (keep awake, screens off) and editors (bar, displays).
- A list of parts (controls chips, launcher modes, dashboard tabs, desktop items) is a `list` setting with
  `choices`; the surface keeps a name-to-part map, as `Bar.modules` does. A new part: add it to both.
- Every new row has a key and works with the mouse too. Panels list their keys in the footer.
- Motion uses the Motion tokens only. No literal durations.
- Never stop a shell with `pkill -f <path>`. Use `bin/latticectl stop` (it stops by PID).
- A live test takes the keyboard. Do not run one while the user types; ask first.

A decision record is necessary before you change the config file format (`config.json` keys and types),
the IPC functions that Shale binds call, or the lock process.

## Orchestration (project part)

- Worktrees: one `tdm` space per topic (`tdm new <id> lattice`), branch `<id>`. No compile: work and the
  merge check run on the laptop.
- Merge check: `make check`, then a load of the shell with no "Failed to load" in its log.
- The running shell is `~/projects/lattice` on `main`. To test a branch live, bring it to `main` or restart
  the shell from the worktree (`bin/latticectl stop`, then `qs -n -d -p <worktree>`), and return to `main` after.

## Session start and end

Default.
