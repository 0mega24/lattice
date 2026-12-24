# Design

**The bar is folded.** Every piece of the bar is a folded slice of a band that runs from one edge of the screen to the opposite one:
press it and that same piece opens, its neighbours stay folded beside it. The picker, the launcher and the bar are one object, folded or
open. The goal is a shell that looks like nothing else, works every day, and has every part clearly from the same hand.

## Parts

| Part | What it opens into |
|---|---|
| Bar | slices with a gap when windows are tiled, one solid strip above a single full window; a set for each display (`bar`, `barScreens`) |
| Island | level, song, message and state in its own place; pointer on the cover: the song controls; click: the dashboard |
| Status slices | one ribbon at the right, the sibling of the picker: leave, messages, battery, sound, Bluetooth, Wi-Fi, switches, codes, tray |
| Dashboard | six pieces under the bar: system, music, today, weather, storage, work |
| Workspace slices | the overview: leaning pictures of the workspaces, their names below |
| Launcher, settings | one line at the bottom and one sheet above it |
| Which-key | one sheet at the bottom, as far up as the launcher |
| Lock, password question | one ring, one name, one line that says what to do |
| Desktop | clock, date, music and readings as words on the picture, nothing behind them |

## Design language

A new part has to pass all of them.

1. **One thing is open, the rest is folded.** The open picture, the open app and the clock are large and complete; what is
   around them is a slice, an icon or one quiet line.
2. **The thing itself is the interface.** Pictures, icons and digits carry the part. Few words; no line explains the tool.
3. **Glass only where it is needed.** Words over live windows stand on a piece of glass: the terminal's dark tone at 40 %
   (`launcherGlass`; 56 % for the bands, `bandGlass`; 76 % over one full window, `glassSolid`) over a blur of the windows really below (`glassShows`, `glassBlur`). Where the screen has stepped back,
   blurred (lock) or dimmed (screenshot tool), words stand on it plainly.
4. **No outlines, no shade over a picture,** no gradient either. A gap, a tone and size set things apart. The one line
   allowed is the white frame around a part of a picture (edit in the picker, the selection of a screenshot).
5. **It belongs to an edge** and runs off the screen at both ends. The upright ones stand 48 px off the right edge (`pickerGap`).
   Pieces have 14 px corners and 8 px gaps (`pieceRadius`, `pieceGap`); inner corners share the centre of the outer ones.
6. **The slant is a cut between neighbours.** Pieces beside each other: level tops, leaning sides, upright words. Whatever hangs below
   the bar is one of these (the bar above it is level): the dashboard, a single control with the slim slice for the others beside it.
   Pieces above each other, in the ribbon:
   upright sides, leaning tops, and the words lean with them. Never both. 5 degrees in one part (`chosenSlant`), 10 only for folded pictures
   (`pickerSlant`). A thing that stands alone is straight. Nothing small is slanted and round at once.
7. **Quiet ground, colour in small things.** Ground: the wallpaper's base tone. Words: near white and one muted tone. Accent:
   keys, signs, icons. Chosen: `Colors.glassChosen`, never a loud fill.
   A level is a cut in the piece (battery, sound, disks); a thin line is only for seeking and in the settings. Yellow only warns.
   **Low, not thick.** A bar, a line and a folded piece hold one line of words with about 10 px above and below (bar 26, lines 40, rows 34).
   Nothing is stretched to fill the screen: height that is left opens another piece (in the ribbon the levels, then the switches), and a list
   that has no room scrolls with a slim bar. A level is a thin column (`controlsColumn`) with its name and number beside it.
8. **One text size in a part, and one large thing:** the name, the clock or the measurement.
9. **Placed by rules, not by numbers.** What belongs to the wallpaper stays there, the rest finds room around it. Check
   every wallpaper, 1366x768, 1920x1200 and 3840x2160, light and dark.
10. **Movement follows the hand** without steps, then glides to the nearest (`Follow`). A mode grows out of what is there;
    nothing shrinks, jumps or pops up. The screen steps back (blur and dim) behind the dashboard, the overview, the lock and the password
   question; windows never move. At most three rows, words hold still, nothing is shown twice.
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
- **Workspaces and gaps in the bar** (asked for on 2026-12-23). A workspace is only its number: faint when empty, bright with windows, on the
  chosen ground while it shows. No icons, no title in there; the title is a piece of its own (`window` in `bar`). A gap has one width from top
  to bottom: where two slices meet the corners are small (`barCut`), only the ends of a row are round. In the overview the windows go on below
  the slanted sides, so no wedge of wallpaper makes a gap look wider.
- **Ribbon.** The status slices turn the corner: the rightmost is on top. One piece is open, the others are a line or two with their figure.
  Levels are upright cuts side by side, networks and devices are lists, switches one list with a sign that lights. Order and choice: `controls`,
  `barStatus`; sizes `controlsWidth`, `controlsHeight`, `controlsFold`, `controlsLevel`.
- **Dashboard.** The island opens into one band from edge to edge under the bar: system, music, today, weather, storage, work. One piece is
  open, the others stay folded with a few words; the cover becomes music, the clock today. The rest of the screen is dimmed and blurred by a
  veil that comes down as a sheet: Shale blurs below every pixel that is not clear, so a veil that fades in would pop.

- **Keys on windows.** A label on a window, the letters of a move and the bars along the sides are one part (`WindowKey`): a straight piece of the
  lighter glass, so it is found on a dark window, with the key as its one large thing. The name stands beside it only where the
  window does not say it (monocle). A bar is as thin as a label is high: the window stays readable.

## Tried and dropped

Do not bring these back: controls as a card with tiles, a list of everything, loose pieces that get wide, a sheet or lines of different widths hung
below the icons ("too isolated", "slant into nothing"), a straight panel ("loses the slants"); the whole bar pulled down as one sheet;
windows that step down or shrink for a part; wallpapers across the top or as thin spines; the ribbon shape
for the launcher; huge typed text or a list of results; a dial on the lock, spikes, the login inside the clock, a card
around the login; only the wallpaper behind the lock; blur of the wallpaper through the windows; thin lines around glass;
a gradient under words; a line of pieces that drops down below the island; glass cards at the edge of the lock; upright scroll bars; a tile of glass for each action, keys in the corners of tiles; slanted boxes, slanted colouring, a hint line or glass behind the words in the
screenshot tool.
