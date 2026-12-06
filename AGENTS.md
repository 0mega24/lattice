# Lattice

Quickshell desktop shell for the Shale compositor. Carbon layout and motion, Material
container-transform morphing, keyboard-native panels. Colours come from the wallpaper.

## Layout
- `shell.qml`: root. Starts services, IPC target `lattice`, idle lock, palette sync.
- `theme/`: Theme (8 px grid, sizes), Motion (Carbon durations and curves), Colors (wallpaper roles).
- `config/`: Config (`~/.config/lattice/config.json`, live reload), Store (`~/.local/state/lattice/state.json`),
  ShellState (open panel, origin rect, levels).
- `services/`: one singleton for each system (Audio, Network, Bt, Media, Notifs, Shale, Keybinds, ...).
- `components/`: shared parts. Every surface is a `Panel` of `Entry` rows with key chips.
- `surfaces/`: Bar, Island, PanelHost (container transform) and the panels it hosts.
- `lock/`: separate Quickshell process for the session lock. Started by `scripts/lock-session`.
- `bin/latticectl`: entry point for Shale binds and scripts. `scripts/`: helpers.

## Commands
- `make check`: format check, parse lint, unit tests. No compile step.
- `make switch` / `make revert`: change between the old `~/.config/quickshell` shell and Lattice.
- `bin/latticectl <ipc function> [args]`: call the running shell, for example `latticectl open controls`.

## Rules for this repo
- Singletons use `pragma Singleton` and `import qs.<dir>`. No qmldir files.
- Do not name a type after a QtQuick type (`Row`, `State`, ...): the QtQuick type shadows it.
  This is why the rows are `Entry` and the state singleton is `Store`.
- Do not declare a property that QtQuick declares FINAL (`top`, ...): the config fails to load.
- Layer-shell namespaces keep the `quickshell-` prefix. Shale rules (`~/.config/shale/rules.lua`) match it.
- Colours: only red, green and yellow are fixed. All other roles come from Colors.qml.
- Every new row has a key and works with the mouse too. Panels list their keys in the footer.
- Motion uses the Motion tokens only. No literal durations.
- Never stop a shell with `pkill -f <path>`. Use `bin/latticectl stop` (it stops by PID).
- A live test takes the keyboard. Do not run one while the user types; ask first.

## Session
Default.
