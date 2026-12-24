# The retheme

Goal: a shell that looks like nothing else, usable every day, with every part clearly from the same hand. No feature is lost.
The picker, the launcher and the lock as they run are the design; every other part is built from them. The two web
boards are history: where a board and a running part differ, the running part is right. The same plan, with pictures,
is the page "Lattice retheme: the plan".

One part at a time: build it, test it headless, put it live, get the user's opinion, fix it, write the decision
here and on the page, then the next part. Beads: epic lattice-tay.

## Parts

- [x] Font: Recursive, each use adjustable (PR 47)
- [x] 1 Wallpaper picker (tay.27), live, approved
- [x] 2 Launcher (tay.28), live, approved
- [x] 3 Lock screen (tay.29), live, approved
- [x] 4 Screenshot tool (tay.30), live (PR 83), waits for an opinion
- [ ] 5 Bar and island (tay.31): island done, the look of the bar live and waits for an opinion; its Shale parts after the new Shale
- [ ] 6 Controls, Wi-Fi, Bluetooth, sound (tay.32): live, waits for an opinion
- [ ] 7 Notifications (tay.33)
- [ ] 8 Dashboard and system readout (tay.34)
- [ ] 9 Settings and displays (tay.35)
- [ ] 10 Overview (tay.36)
- [ ] 11 Power menu, codes, password question (tay.37)
- [ ] 12 Desktop clock, widgets and their editor (tay.38; the clock fixes tay.4 to .7 go here)
- [ ] Last: one pass over everything together (tay.39), then the code sweep (tay.25)

## Branches

- `rebuild` has only the finished parts: picker, launcher, lock, screenshot tool, and the part that is being built. Everything
  new is built and tested there, so the old parts do not lead it. It never goes to `main` as it is.
- `main` is what runs. It keeps the old parts, so no feature is missing, until their new version is there. A new part goes
  over as soon as it works there, also beside old ones (the island in the old bar): the user judges a part by using it.

## Design language

Read off the three finished parts. A new part has to pass all of them.

1. **One thing is open, the rest is folded.** The open picture, the open app and the clock are large and complete; what is
   around them is a slice, an icon or one quiet line.
2. **The thing itself is the interface.** Pictures, icons and digits carry the part. Few words; no line explains the tool.
3. **Glass only where it is needed.** Words over live windows stand on a piece of glass: the terminal's dark tone at 40 %
   (`launcherGlass`) over a blur of the windows really below (`glassShows`, `glassBlur`). Where the screen has stepped back,
   blurred (lock) or dimmed (screenshot tool), words stand on it plainly.
4. **No outlines, no shade over a picture,** no gradient either. A gap, a tone and size set things apart. The one line
   allowed is the white frame around a part of a picture (edit in the picker, the selection of a screenshot).
5. **It belongs to an edge:** comes from it, stands 48 px off it (`pickerGap`, `launcherGap`), runs the whole way along it.
   Pieces have 14 px corners and 8 px gaps (`pieceRadius`, `pieceGap`); inner corners share the centre of the outer ones.
6. **The slant is a cut between neighbours.** 5 degrees in one part (`chosenSlant`), 10 only for folded pictures
   (`pickerSlant`). A thing that stands alone is straight. Words lean only on a piece that leans (`pickerLean`).
   Nothing small is slanted and round at once.
7. **Quiet ground, colour in small things.** Ground: the wallpaper's base tone. Words: near white and one muted tone. Accent:
   keys, signs, icons. Chosen: `Colors.glassChosen`, never a loud fill.
8. **One text size in a part, and one large thing:** the name, the clock or the measurement.
9. **Placed by rules, not by numbers.** What belongs to the wallpaper stays there, the rest finds room around it. Check
   every wallpaper, 1366x768, 1920x1200 and 3840x2160, light and dark.
10. **Movement follows the hand** without steps, then glides to the nearest (`Follow`). A mode grows out of what is there;
    nothing shrinks or jumps. At most three rows, words hold still, nothing is shown twice.
11. **Keys and mouse both work,** and every look is a setting (Nix, `config.toml`, settings page).

## The finished parts, and the decisions in them

- **Picker.** One vertical ribbon at the right, top to bottom. The open picture is clear and nearly straight; it and its card are centred
  together. Name, facts and keys on glass below the picture, leaning with it. A slim slanted bar between them, running
  the other way. The ribbon shows the part a frame chose. `e`: only that picture straightens and opens to the left, as tall as
  before; the frame follows round corners; on save the desktop glides there (`wallpaperGlide`). Alt with a digit goes to a picture.
- **Launcher.** One line of glass pieces, edge to edge at the bottom of the main screen. The chosen app is open with name and note,
  the others are icons. One text size (`launcherText`). All apps and the modes rise as columns three rows high, filled from
  the top down, all as wide, and scroll sideways.
- **Lock.** The blurred session with the clock pulled forward, exactly at its desktop place; it moves only for the screen
  edge or for the login. Beside it, on the side with more room, one stack: ring (the old i3 one), name, what to do. No card,
  no outline. Music and power at the bottom, at the top when the clock is low. The controls work; a power act asks for
  the password after the choice; the battery is for laptops only. No glass at the edge either: the music is laid out as
  the open song of the island (cover, title, line, buttons below), plain on the blur; messages, battery and power are a
  quiet line in the other corner.
- **The slant is a cut.** It stands only between two neighbours. A line of slices runs off the edge of the screen, as the launcher and the
  picker do; where it cannot, the side that faces nothing is straight. A slanted side with nothing beside it looks out of place.
- **Bar.** One line of slices of glass (`BarPiece`) with the corners and the text size of the island. The outer slices run off the screen.
  What is active has the chosen ground, never a block of the bare accent. The slices of the status icons are always there, one each.
- **Controls.** Not a panel: the switches and the rest of the icons come out beside the status slices, and the open icon has its section
  below it: lines that go on with the gap and the corners of the bar and run off the right edge. A name and its value are two slices with
  a cut between them, at one place in the whole list; a level is a slice cut in two where it stands. **Each section is as wide as its
  content needs** (at most `controlsWidth`), and short things share a line (`ControlPack`): the same density everywhere and no empty
  glass. A switch that is on is filled. Tried and dropped: a card with tiles, a list of all, loose pieces that get wide, a sheet below loose
  round icons ("too isolated"), one straight panel ("loses the slants"), slices that lean across (the gap below the bar grows), a line as
  thick as the launcher's, one width for every section ("flattening everything"), sections that lean as a whole ("slant into nothing").
- **Dashboard.** The island opens into one band from edge to edge under the bar: system, music, today, weather, storage, work. One piece is
  open, the others stay folded with a few words; the cover becomes music, the clock today. The rest of the screen is dimmed and blurred by a
  veil that comes down as a sheet: Shale blurs below every pixel that is not clear, so a veil that fades in would pop.

## Tried and dropped

Do not bring these back: windows that step down or shrink for a part; wallpapers across the top or as thin spines; the ribbon shape
for the launcher; huge typed text or a list of results; a dial on the lock, spikes, the login inside the clock, a card
around the login; only the wallpaper behind the lock; blur of the wallpaper through the windows; thin lines around glass;
a gradient under words; a line of pieces that drops down below the island; glass cards at the edge of the lock; upright scroll bars; a tile of glass for each action, keys in the corners of tiles; slanted boxes, slanted colouring, a hint line or glass behind the words in the
screenshot tool.

## Next

1. Done: part 4 (PR 83) and the faults of the feature check (PR 84).
2. The island, the first half of part 5: live beside the old bar groups, waits for an opinion. Asked for on 2026-12-23: it changes in its
   place, as the old one, and nothing pops up below it. One row of launcher glass: the cover as a slice, then the clock,
   which opens for a level, a message or a new song. Under the pointer the song opens in areas: cover, words, line, controls.
   Tiled the bar floats; in monocle it is one solid bar with the window (`barSolid`); it can hide in monocle or on the other
   displays and then comes over the window (`barHide`). Sizes, date format and cover are settings (`island...`).
   Asked for later that day, and live: the row as a whole is centred, with a second side right of the clock (`islandSide`); a level
   stays under the pointer and is handled there (mute, line, next output), no old panel; the accent is in the colon; the glass can go
   (`islandGlass`); the cover is there while music plays (`islandArt`). The island is where small changes of state are told
   (`ShellState.tell`, `services/Changes.qml`, `islandNews`): a new part tells its changes there, not with `notify-send`.
3. Part 6, the controls: live, waits for an opinion (`controls...` settings). With the look of the bar (part 5), done together: a section under an old bar looked strange. Volume per program, leaving a network, forgetting a
   device, direct switches, long lists and the recording are back; the uptime goes to the dashboard (8).
4. The parts that hardly need Shale, one at a time: 7, 8, 11, 12 and the settings half of 9.
5. The move to the new Shale, when the user says it is finished. It moves up when Shale is finished earlier.
6. The parts that show Shale's state, on the new backing: the bar, the overview (10), the display editor. Then the last pass.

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
