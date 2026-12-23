# Known issues

- `make lint` only parses files, so load errors show only in a live run (`make run`). qmllint can resolve
  `qs.*` through a generated `qs` mirror; not set up yet.
- At start, Colors.qml warns once "Unable to assign [undefined] to QColor" before Store loads. It is harmless.
- Quickshell 0.3.2 warns that it was built against Qt 6.12.0 (system has 6.12.1). Rebuild the package.
- Shale binds still call `~/.config/quickshell/scripts/shellctl`. Lattice reads them for the keys sheet
  but the binds open the old shell's panels until they point at `bin/latticectl`.
- Moving an output (a display layout restore) does not move Shale's windows on desktops that are not
  focused. Lattice restores a saved layout only when the connected screens change, never at start.

- 2026-12-06: a new inline `component X: ...` added to an existing file can fail on hot reload with "X is not a type" and take the whole shell down. Put new reusable parts in their own file under components/. The old shell keeps running after the failed reload, and a corrected file loads. To test: start a headless shell on the old commit, check out the new one under it, read its log.
- Shale sends no pointer enter to a layer surface that opens under a still pointer: in the capture tool the
  first click counts only after the pointer moved.
- On an output with no hardware cursor (a headless Shale) the pointer is part of every frame, so the capture
  tool's cursor option can not hide it.
- 2026-12-22: Quickshell can crash in `QWindow::setScreen` on a hot reload after a screen was unplugged and plugged in
  again. It happens with and without the small widget surfaces; restart the shell after replugging before editing QML.
- 2026-12-22: a shell that runs from a clone and is older than this line reloads in the middle of a `git pull` and can
  stay half loaded: "Failed to open file" in the log, no launcher results, a plain desktop. Pull again or restart it.
- The desktop readout needs the Shale rule `quickshell-widgets` with `blur = false` before the `*quickshell*` rule: with blur
  its soft shadow turns into a hard dark shape.
- The launcher adds the raw launch count to the match score, so a much-used app can beat an exact prefix match.
- gowall can not read WebP, so a WebP wallpaper (also one named `.jpg`) keeps the colours of the one before.
