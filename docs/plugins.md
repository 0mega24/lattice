# Plugins

Add your own part to the bar, the launcher or the dashboard. A plugin is a folder with one or more of these files. Your own go in `~/.config/lattice/plugins/<name>/`; [plugins/hello](../plugins/hello) in the repository is an
example of all three. A folder of yours replaces one of the same name that came with the shell. The shell looks for plugins when it starts.

| File | Adds | Turn it on |
|---|---|---|
| `Bar.qml` | a part of the bar | `"plugin:<name>"` in the `left`, `center` or `right` list of `bar` |
| `Launcher.qml` | a mode of the launcher | `"plugin:<name>"` in `launcherModes`, or its switch in Settings, General |
| `Dash.qml` | a piece of the dashboard | `"plugin:<name>"` in `dashboardTabs`, or its switch in Settings, General |

Import `qs.theme`, `qs.config`, `qs.services`, `qs.components` and `qs.surfaces` to look and act like the shell. Plugins run as
shell code: add only plugins you trust.

## Bar.qml

- The root item is shown in the bar. Give it an `implicitWidth`; the bar gives it the group height.
  `2 * Theme.barPad` more than what is in it is the room the other parts have.
- Set `property bool shown` to hide the module without leaving a gap.

## Launcher.qml

The root is an `Item` with:

- `sign`: the one character that starts the mode. A sign the shell has already goes to the shell.
- `label`: its word in the line.
- `property string words`: the launcher puts what is typed after the sign here.
- `hits`: a list of `{ name, more, icon, mark, glyph, run }`. `name` is the row and `more` is what the line says about the chosen one.
  The picture is `icon` (an icon of the theme or a file), `mark` (a name from `components/icons.js`) or `glyph` (a character).
  `run` is a function; the launcher closes first, unless the hit has `stays: true`.
- `columns` (optional): how many lanes the sheet has, 3 if not set.

## Dash.qml

The root is an `Item` with two properties of type `Component`:

- `folded`: what the narrow piece shows; `DashFold` has a name and a large line.
- `opened`: what the open piece shows. A `function handleKey(event)` in it gets the keys first; answer `true` for one it used.
