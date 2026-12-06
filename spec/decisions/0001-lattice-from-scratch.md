# 0001: Lattice is a new shell, not a change of the old config

Date: 2026-12-06. Status: accepted.

## Context
The old config in `~/.config/quickshell` grew panel by panel. Each panel had its own style, and many
features did not work as expected. A variant hot-swap system for experiments was started and dropped.

## Decision
Write a new shell, Lattice, in `~/projects/lattice`, from one design language (Carbon grid and motion,
Material morphing, keyboard-native rows). Copy the services and scripts that work; rewrite all surfaces.
The old config is kept as a git repo with tag `archive-2026-12-06` and a tarball in `~/archives`.

## Consequences
- Both shells can run from their folders; `latticectl switch` and `revert` change between them.
- Settings move to `~/.config/lattice/config.json`. The first start imports the old `settings.json`.
- Features of the old shell that are not in Lattice v1 (settings hub, dashboard, overview, capture, ...)
  come back in later phases.
