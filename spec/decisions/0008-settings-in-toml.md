# 0008: The settings files are TOML

Date: 2026-12-23. Status: accepted.

## Context
`config.json` was hard to write by hand: braces, quotes around every name, no comments, no order, and one
missing comma made the whole file unreadable with a message that named no line. The settings panel wrote the
whole file again on each change.

## Decision
- `config.toml`, `defaults.toml` and `fixed.toml` replace the JSON files. There is one format, not two: the
  home-manager module writes TOML too. State that only programs read (`state.json`) stays JSON.
- The names and types of the settings do not change. A file may group them under the sections of the settings
  panel (`[appearance]`, `[bar]`, ...); the headings are for the reader and carry no meaning.
- `config/toml.js` reads and writes the files for the shell, the lock and the capture tool. It has no
  process to wait for, so the lock knows its look at its first frame. A change is made in the text of
  the file, so comments and order stay. `latticectl doctor` uses the `toml` crate.
- A `config.json` is taken over once, then renamed to `config.json.old`. This replaces the import of the
  settings of the shell before Lattice.

## Consequences
- Programs outside this repo that read `config.json` must read `config.toml`: in the `nixos` repo the copy for
  the login screen (`greeter.nix`) and the fallback of the `theme` command (`theme.nix`).
- TOML dates are refused: no setting is one.
