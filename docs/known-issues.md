# Known issues

- qmllint cannot resolve `qs.*` imports (no qmldir), so `make lint` only parses files. Load errors show only
  in a live run (`make run`).
- At start, Colors.qml warns once "Unable to assign [undefined] to QColor" before Store loads. It is harmless.
- IBM Plex is not installed on the laptop; text falls back to the default sans and mono fonts.
- Quickshell 0.3.2 warns that it was built against Qt 6.12.0 (system has 6.12.1). Rebuild the package.
- Shale binds still call `~/.config/quickshell/scripts/shellctl`. Lattice reads them for the keys sheet
  but the binds open the old shell's panels until they point at `bin/latticectl`.
