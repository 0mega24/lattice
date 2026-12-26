# Contributing

Thank you for your interest in Lattice. This page explains how to propose a change and what a pull request needs.
Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## Before you start

- Many wishes need no change to Lattice. Some fit in a plugin ([docs/plugins.md](docs/plugins.md)), a translation
  is one file ([docs/languages.md](docs/languages.md)), and nearly every look is a setting ([docs/config.md](docs/config.md)).
- A small fix can come as a pull request directly. For a new feature or a change of the look, open an issue first.
  Issues use forms, and blank issues are off.
- [AGENTS.md](AGENTS.md) has the commands, a map of the folders and the rules of the code.
  [docs/architecture.md](docs/architecture.md) says how the parts fit together. Read [docs/design.md](docs/design.md)
  before you change how something looks.

## Build and check

QML loads at run time, so it has no compile step. `make build` builds `latticectl`.

- `make check` must pass. It needs Nix with flakes. It lints and runs the tests, but it does not load the QML.
- For a change to QML, run `make look`. It starts the shell in a hidden Shale session and takes a picture of every
  surface. Then look at the pictures in `.runtime/look`. It needs `shale`, `shalec` and `grim`.

## Traps

- `make lint` finds parse errors, unused imports and doubled ids. A wrong type or property shows only when Quickshell loads the file.
- A new inline `component X: ...` in a file that is already loaded fails on reload ("X is not a type"). Give a new part its own
  file. The old shell keeps running after a failed reload.
- At start, Colors.qml warns once "Unable to assign [undefined] to QColor". It is harmless.

## Pull requests

- Keep each pull request to one piece of work.
- A bug fix has a test when the part can be tested.
- A visual change has a before and an after picture in the pull request, without private content.
- A new setting goes in `data/settings.json`, then run `make docs`. A new word goes in `lang/en.json`.

## Commits

Use [Conventional Commits](https://www.conventionalcommits.org/): `<type>(<scope>): <subject>`. The scope is the part
that changes, such as `bar`, `lock`, `capture`, `launcher`, `wallpaper`, `latticectl`, `nix` or `docs`. Commits need no
sign-off line.

## AI

Work with AI tools is welcome. Say so in the pull request, and read and test every line before you submit it: you are
responsible for it.

Lattice is developed with AI coding agents, and the maintainer reviews every change.

## License

By contributing, you agree that your work is under the MIT license.
