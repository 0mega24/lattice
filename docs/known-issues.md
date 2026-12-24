# Known issues

- `make lint` finds parse errors, unused imports and doubled ids. A wrong type or property shows only when Quickshell loads the file
  (`make run`): qmllint does not know the types of Quickshell well enough.
- A new inline `component X: ...` in a file that is already loaded fails on hot reload ("X is not a type"). Give a new part its
  own file. The old shell keeps running after a failed reload.
- Quickshell can crash in `QWindow::setScreen` on a hot reload after a screen was unplugged and plugged in again. Restart the shell
  after replugging, before you edit QML.
- At start, Colors.qml warns once "Unable to assign [undefined] to QColor". It is harmless.
- Moving an output does not move Shale's windows on workspaces that are not focused. A saved layout comes back only when the
  connected screens change, never at start.
- Shale sends no pointer enter to a surface that opens under a still pointer: in the screenshot tool the first click counts only after
  the pointer moved.
- On an output with no hardware cursor (a headless Shale) the pointer is part of every frame, so the screenshot tool can not hide it.
- The old event line of Shale puts nothing between the names of workspaces: a name with an o, f, u or m in it is cut there, and a new
  name shows only after a restart of the shell. Numbers are fine. Both end with the move to the new Shale (`docs/plans.md`).
