# 0007: One command in Rust for all helpers

Date: 2026-12-22. Status: accepted.

## Context
The shell started 20 helpers: seven in Python, two in C that built themselves on first use, eleven in
sh. They needed python3 with dbus-python and PyGObject, a C compiler and wayland-scanner, and each
found the others by path. The lint was a parse check. The readings process runs all the time.

## Decision
- `helper/` is one Rust program, `latticectl`. Its verbs and the IPC functions that Shale binds call
  are the same as before. `latticectl run NAME` starts a helper, with the output of the script it
  replaces.
- Each helper reads the kernel, D-Bus or Wayland itself. Other programs (grim, wf-recorder, ffmpeg,
  satty, gsettings, gowall, shalec) are started without a shell.
- NVIDIA's library is loaded only where its driver is. That file is the only one with `unsafe`.
- `scripts/wallmap` stays in Python: it runs a segmentation model (rembg, onnxruntime).
- A checkout gets the program from `nix build .#helper`, linked at `.runtime/helper`; the package has
  it in `share/lattice/bin`. It finds the shell by its own place, or by the link it was called by.
- The lock gets its helper as `QS_LOCK_CAPTURE_HELPER`, now `latticectl`, called with
  `run lock-capture OUTPUT FILE`.
- Each session has one `sleep-lock`, by a lock on `$XDG_RUNTIME_DIR/lattice-sleep-lock-<number of the
  Wayland socket>`. It holds a connection to that socket and ends when the session is gone (2026-12-23;
  no unit, because Shale also runs without systemd). It stops one from before this rule, which never
  ended by itself; `scripts/lock-session` stays for a Python one until every machine had a new login.
- A program that runs as long as the shell, or for minutes (a pass over the wallpaper folder), is a
  `Child` (`services/Child.qml`), not a `Process`: `run child` has the kernel end it with the shell
  (`PR_SET_PDEATHSIG`), also when the shell crashes and without systemd (2026-12-23). `nmcli monitor`
  and `wallmap` stayed after a logout.

## Result
Readings with everything on, side by side for 20 s: 270 ms of processor time and 5 MB in place of
680 ms and 10 MB. Side pictures for two screens: 0.5 s in place of 1.1 s on three cores.

## Cost
A pull that changes `helper/` needs `make build`. The build has about 140 crates, most of them for
D-Bus and Wayland.
