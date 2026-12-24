# Plans

## The backing is rewritten after Shale

Shale gets an event stream (`docs/stream.md` there): one socket with the full state, then each change, and commands. Shale,
lattice, dots and nixos move to it in one migration (beads shale-pal3, shale-h52t.16). It replaces `services/Shale.qml`,
`Displays.qml`, `Keybinds.qml`, the `windows`, `displays`, `screenshot` and lock lookups in `helper/`, the greeter's query, and what the
bar, the overview and the desktop widgets read. New with it: which-key, window labels, a card for errors in Shale's config.

Branch `stream` is a draft of that. On 2026-12-23 it reads `screens` and `sections`; Shale's main sends `monitors` and `subspaces`
(protocol 2). Bring it up to date only when Shale has stopped changing. Until then, for every part:

1. Look and data stay apart: a part draws the properties it is given and does not know their source.
2. Shale only through `services/Shale.qml`: no `shalec` in a part, no new helper and no new polling for its state.
3. No new work on the old backing, except a small fix for what is broken today.
4. A lost feature that needs Shale's state waits for the new backing.
5. A selection over two screens needs a Shale from 2026-12-22 or later (94d31084): an older one ends the drag at the seam.
6. What `stream` changed in the bar and the overview goes into `BarSpaces`, `BarTitle` and `services/Spaces.qml`.

## Not there yet

What the older shells had and this one does not.

| Part | What |
|---|---|
| Launcher | search that forgives typos, light and dark, an app's working folder |
| Picker | names and counts of the color families |
| Bar | window list from the title, scroll on tray icons |
| Displays | typed positions, fixed themes |
| Desktop | a widget for the uptime |
