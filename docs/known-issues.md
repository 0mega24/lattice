# Known issues

What can go wrong today, and what is not there yet.

## Problems

- On an output without a hardware cursor (a headless Shale) the pointer is part of every frame: the screenshot tool can not hide it.
- Shale sends no pointer event to a surface that opens under a still pointer: in the screenshot tool the first click counts only after
  the pointer moved.
- Shale does not move the windows of workspaces that are not shown when their output moves. A saved layout comes back when the connected
  screens change, not at start.
- Quickshell can crash on a reload after a screen was unplugged and plugged in again. Restart the shell (`latticectl restart`).

## Not there yet

- Launcher: search that forgives typos; the working folder of an app.
- Bar: a list of windows from the title; the wheel on tray icons.
- Displays: typed positions.
