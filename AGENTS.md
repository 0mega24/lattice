# Lattice

Quickshell desktop shell for the Shale compositor. Carbon layout and motion, Material
container-transform morphing, keyboard-native panels. Colors come from the wallpaper.

How it fits together: `docs/architecture.md`. What each part does: `docs/features.md`. What is wrong or missing: `docs/known-issues.md`.

## Build and test

QML loads at run time: there is no compile step. `helper/` (Rust: `latticectl` and every helper) is the one
part that is built: `make build` does it through Nix and links it as
`.runtime/helper`; `bin/latticectl` is a link to that. Run it after a pull that changes `helper/`, before the shell reloads if you can. The verbs enter the dev shell (`nix develop`: Qt 6
`qmlformat` and `qsb`, `node`, `python3`) when you are not in it. The running
shell uses the system Quickshell (`/usr/bin/qs`) when there is one: see `scripts/qs`.

| Job | Command |
|---|---|
| Build latticectl and changed shaders (`.frag` to `.qsb`) | `make build` |
| Work on `helper/` | `nix develop .#helper`, then `cargo clippy --all-targets` and `cargo test` in `helper/`; `make lint` runs both through Nix |
| Regenerate `docs/config.md` from `data/settings.json`, and the table of tools in `docs/install.md` from `data/tools.json` | `make docs` |
| Call the running shell | `bin/latticectl <ipc function> [args]`, for example `latticectl open controls` |
| Check the tools and config files; first setup (config folder, Shale autostart lines) | `bin/latticectl doctor`; `bin/latticectl setup [--yes]` |
| Package (share/lattice, `latticectl` with the tools on PATH); all Nix checks | `nix build .#lattice`; `nix flake check` |
| Load the shell and take a picture of every surface, in a hidden Shale (20 s) | `make look`, or `scripts/look [--mode light] [--size 3840x2160] [SURFACE...]`; `SHALE=<build folder>` for another Shale |

`make check` parses QML and runs `scripts/qml-lint` (unused imports, doubled ids), but does not load it. A type or property error shows only when Quickshell loads
the file: after a change, read the live log (`qs -p <clone> log`) for "Failed to load" and
"Failed to open file". A shell in a clone reloads once per commit, checkout or pull, not per edit; a shell
in a worktree reloads on each edit. A changed shader (`.frag`) needs a file name that was never used before: Qt keeps the old one
in the running process by its path. In the same way a new inline `component` in a file that is already loaded
fails on reload ("X is not a type"), and only there: give a new part its own file.

## Folder map

| Path | Content |
|---|---|
| `config/` | Config (layers in `layers.js`: schema defaults, `defaults.toml`, `config.toml`, `fixed.toml`; read and changed in place by `toml.js`; live reload), Store (`~/.local/state/lattice/state.json`), ShellState (open panel, origin rect, levels). |
| `services/` | What the shell knows and does, one singleton per subject. `Shale.qml` has the whole state of Shale from its event stream (`Stream.qml`: the connection, `messages.js`: the messages as state) and sends it commands: `Shale.run(["node", "7", "-f"])`. `Spaces.qml` says it in the words of the bar and the overview. `helper/src/shale.rs` is the same for `latticectl`. Nothing starts `shalec`. |
| `components/` | Shared parts. A surface is glass (`Piece`, `Colors.glass`) that grows out of the bar or an edge (`Unfold`); its rows are `surfaces/RibbonRow.qml`. `icons.js` is the one Lucide icon set. |
| `widgets/` | The desktop widgets: one window each (`WidgetWindow`), one file per kind. Places, selection and edit mode are in `services/Widgets.qml`. A new kind: add it to `Widgets.kinds` and to the map in `WidgetWindow`. |
| `surfaces/` | Bar, Island, PanelHost (container transform) and the panels it hosts. |
| `*.qml` | Each is a Quickshell process of its own: `shell.qml`, `lock.qml` (started by `latticectl lock`), `greeter.qml` (the login screen), `capture.qml` (screenshots), `preview.qml` (the lock in a window). |
| `lock/`, `capture/` | The parts of the lock and login screen, and of the screenshot tool. They import shared files by relative path, never `qs.theme` or `qs.services`. PAM service: `pam_service` in `helper/src/lock.rs`. |
| `helper/` | `latticectl`: what Shale binds and scripts call, and the helpers, which the shell starts as `[Config.ctl, "run", NAME, ...]`: stats, network, displays, windows, thumbs, spans, colours, gowall, record, screenshot, lock-capture, sleep-lock, watch (starts the shell again when it ends by itself; its log is `~/.local/state/lattice/watch.log`), child. A program that runs as long as the shell, or for minutes, is a `Child`, not a `Process`. |
| `examples/` | `config.toml`, which `latticectl setup` installs (each line in it must be a right setting: `tests/setup.mjs`), and Shale binds and rules. |
| `docs/` | `design.md`: the design rules, read it before a change to the look; `wallpaper-layers.md`: models and methods of the wallpaper layers; `architecture.md`; `features.md`; `known-issues.md`; `config.md`, which is generated. |
| `scripts/` | `wallmap` (Python: it runs a model), generators for `data/` and `docs/`, `qml-lint`, `qs`. |
| `plugins/` | Plugins (`plugin:<name>` in `bar`, `launcherModes`, `dashboardTabs`), found by `services/Plugins.qml`, also in `~/.config/lattice/plugins`; see `plugins/README.md`. |
| `lang/` | Every word a person reads: `en.json`, one key each; another language is one more file (`lang/README.md`). Code says `Tr.t("key", args)` (`config/Tr.qml`, also in `lock/`; `tr` in `capture/`). |
| `data/` | `settings.json`: every setting (type, default, label, row key, help); the settings panel rows and `docs/config.md` come from it. `tools.json`: each external command, its nixpkgs package and the feature it enables (the package and `latticectl doctor` read it). `symbols.json`. |

## Rules for this repo

- Singletons use `pragma Singleton` and `import qs.<dir>`. No qmldir files (the lock root excepted).
- Do not name a type after a QtQuick type (`Row`, `State`, ...): the QtQuick type shadows it.
  This is why the state singleton is `Store`.
- Do not declare a property that QtQuick declares FINAL (`top`, ...): the config fails to load.
- Layer-shell namespaces keep the `quickshell-` prefix. Shale rules (`~/.config/shale/rules.lua`) match it.
- Colors: only red, green and yellow are fixed. All other roles come from Colors.qml.
- Shapes: rows r6, chips r4, groups r12, panels r14 by default (`radiusPanel` sets all four), nested corners concentric (`Theme.inner`); the slanted pieces r14 with an 8 px gap (`pieceRadius`, `pieceGap`). No pills;
  no outlines: what is chosen has a ground, on the desktop corner brackets (`components/Brackets.qml`). Icons are Lucide names from `components/icons.js`. `tests/style.mjs` checks this.
- No words in the code: a new text is a key in `lang/en.json`, sorted (`tests/lang.mjs` checks). A setting keeps its English in
  `data/settings.json`. Names are the usual desktop ones: Wi-Fi, Do not disturb, Quick settings, CPU. American spelling, sentence case.
- A new setting goes in `data/settings.json` and as a typed property with no default in `Config.qml`
  (`tests/config.mjs` checks both), then `make docs`. The home-manager option comes from the schema too (`nix/hm-module.nix`). A setting with a section gets its settings row from the
  schema; hand-made rows are only for actions (keep awake, screens off) and editors (bar, displays).
- A list of parts (controls chips, launcher modes, dashboard pieces) is a `list` setting with
  `choices`; the surface keeps a name-to-part map, as `Bar.modules` does. A new part: add it to both.
- Once on the screen: no fact, button, number or icon of the shell shows twice at a time; the big clock and widgets are exempt (`docs/design.md`).
- Nothing half covers something else: a surface that opens over the desktop says what it takes with a `Covers` (`services/Cover.qml`), widgets
  under it step out, and what comes by itself (the screenshot pop-up) or was put on a larger screen (widgets) goes to the nearest free place
  (`components/apart.js`). An icon that a program names goes through `Spaces.themed`.
- Every new row has a key and works with the mouse too. Alt shows the keys of the rows.
- Motion uses the Motion tokens only. No literal durations.
- Never stop a shell with `pkill -f <path>`. Use `bin/latticectl stop` (it stops by PID): a shell that ends in another way comes back.
- A live test takes the keyboard. Do not run one while the user types; ask first.
- The merge check is `make check`, then `make look` with no fault, and a look at the pictures of what changed (`.runtime/look`). A new surface: add it to `SURFACES` in `scripts/look`.

A change to the format of `config.toml`, to the IPC functions that key binds call, or to the lock also changes `docs/architecture.md`.
