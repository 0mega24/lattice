# 0010: Settings of parts that went

Date: 2026-12-24. Status: accepted.

## Context
Some settings changed nothing any more, or only worked with a font that the shell no longer uses.

## Decision
- Gone: `panelOpacity` and `panelScale` (the old panels), `focusWidth` (there are no focus rings), and the `Round`, `Slant` and `Mono`
  settings of each font (only Recursive had them). Recursive is no longer in `fonts/`; installed, it still works as a font.
- `fontClock` is `0xProto` by default; empty is still the font of the text.
- `capture.toml` is no longer read: a second file that no page named, for colors, an editor and a command after a save. The editor is
  `captureEditor`, the rest follows the shell.
- An old name in a `config.toml` stays in the file and does nothing, as every name that the shell does not know.

## Consequences
- The home-manager module refuses the old names: take them out of the Nix settings at the next update.
