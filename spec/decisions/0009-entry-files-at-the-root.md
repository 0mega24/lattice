# 0009: The lock, login and screenshot programs start from the root of the repo

Date: 2026-12-24. Status: accepted.

## Context
Quickshell reads nothing outside the folder of the file it starts. `lock/` and `capture/` were config roots of their own, so
each thing they share with the shell was a link: icons, words, the reading of settings, shaders. That made 16 links, one more for
each shared file, and a checkout without links (a zip file, Windows) could not lock the screen.

## Decision
The four programs start from files beside each other: `shell.qml`, `lock.qml`, `greeter.qml`, `capture.qml`, and
`preview.qml` for `latticectl lock --preview`. The folders `lock/` and `capture/` hold their parts, which import shared
files by their relative path. The one link left is `bin/latticectl`, to the built program.

## Consequences
- A greeter host starts `greeter.qml` (it was `lock/greeter.qml`, decision 0003).
- The programs are told apart by the path of the file: `qs ipc -p <root>/lock.qml`.
- The lock still imports no `qs.theme` or `qs.services`: it must come up without the shell and without its state.
- The start of the lock takes up to 0.08 s longer (measured: 0.33 to 0.39 s, was 0.26 to 0.33 s), as Quickshell looks through more files.
