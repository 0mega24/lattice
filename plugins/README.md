# Plugins

A plugin is a folder here. `plugins/<name>/Bar.qml` adds a bar module: put `"plugin:<name>"` in
the `left` or `right` list of `bar` in `~/.config/lattice/config.json`.

- The root item is shown in the bar. Give it an `implicitWidth`; the bar gives it the group height.
- Set `property bool shown` to hide the module without leaving a gap.
- Import `qs.theme`, `qs.config`, `qs.services` and `qs.components` to look and act like the shell.

`hello/` is an example. Plugins run as shell code: add only plugins you trust.
