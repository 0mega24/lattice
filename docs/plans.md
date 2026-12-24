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
6. `git merge-tree origin/main origin/stream` stays free of conflicts. For that `workspacesC` and `windowC` in `surfaces/Bar.qml` are
   still there, not in use. At the move: take what `stream` made of their data into `spacesC` and `titleC`, then delete the two.

## Features that come back

Found by reading the code of the two older shells (`~/.config/quickshell`, and f02151e). Not tried live.

| Part | What |
|---|---|
| Launcher | run in a terminal, search that forgives typos, suspend, light and dark, long clipboard preview, an app's working folder |
| Picker | names and counts of the colour families, light or dark state, transitions in one row |
| 5 Bar | window list from the title, scroll on tray icons, ctrl tab between panels, seek in the media card, icons that show state, IPC `keyboard` and `island` |
| 6 Controls | volume per app, disconnect a network, forget a Bluetooth device, direct Wi-Fi and Bluetooth switches, lists over nine, recording block, header with uptime |
| 7 Notifications | card with picture, body and actions; pause under the pointer; critical ones stay; long text; captures in the list |
| 8 Dashboard | memory graph, battery time, storage totals |
| 9 Displays | typed positions, choosing an off screen by mouse, list of modes, night light slider, fixed themes, tooltips |
| 11, 12 | action name on the password question, uptime widget, a click on the lock's ring submits |
