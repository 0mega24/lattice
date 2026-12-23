# 0005: Desktop widgets are a list with places

Date: 2026-12-22. Status: accepted.

## Context
The desktop parts had fixed corners on the primary screen. `desktopItems` only turned them on or off. The
user wants true widgets on any screen, set in Nix, in a file or by hand.

## Decision
- `widgets` replaces `desktopItems`: a list of `{ item, screen, x, y }`.
- `screen` is `primary` or an output name. A widget of a missing screen waits for it.
- `x` and `y` count from the left and top edge, or from the right and bottom edge when negative. So a layout
  holds at another resolution, and a card that grows stays at its edge.
- One small window for each widget. A screen-sized surface costs three full buffers per screen.
- `quickshell-card` is a new layer namespace. Shale's `*quickshell*` rule blurs it. The clock keeps
  `quickshell-widgets`, which has no blur.

## Consequences
- An old `desktopItems` in `config.json` has no effect. A Nix configuration that sets it fails to build and
  must use `widgets`.
- The edit mode writes the whole list, so a list set in Nix with `mutableSettings = false` can not be edited.
