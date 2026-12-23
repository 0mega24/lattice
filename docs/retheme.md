# The retheme

Goal: a shell that looks like nothing else, with every part clearly from the same hand. No feature is lost.
One part at a time: build it in the real shell or as a running prototype, test it headless, put it live, get the
user's opinion, fix it, then the next part. One part is open at a time. Beads: epic lattice-tay.

## Parts

- [x] Font: Recursive, each use adjustable (PR 47)
- [x] 1 Wallpaper picker (tay.27), live, second version waits for the opinion
- [x] 2 Launcher (tay.28), live, waits for the opinion
- [x] 3 Lock screen (tay.29), live, waits for the opinion: clock in front at its own place, login (no card) beside it, placed by rules
- [ ] 4 Screenshot tool, words at the selection (tay.30; liked)
- [ ] 5 Bar and island (tay.31)
- [ ] 6 Controls, Wi-Fi, Bluetooth, sound (tay.32)
- [ ] 7 Notifications (tay.33)
- [ ] 8 Dashboard and system readout (tay.34)
- [ ] 9 Settings and displays (tay.35)
- [ ] 10 Overview (tay.36)
- [ ] 11 Power menu, codes, password question (tay.37)
- [ ] 12 Desktop clock, widgets and their editor (tay.38; the clock fixes tay.4 to .7 go here)
- [ ] Last: one pass over everything together (tay.39), then the code sweep (tay.25)

## Design

1. The slant is an accent (the user: "it should be an accent not a primary thing"). One surface has one small slant
   (`chosenSlant`), so its joints and rows are parallel; only the folded pictures of the picker are steeper
   (`pickerSlant`). Small things (colour squares, thin bars) are not slanted and round at once. A round corner inside
   another has the same centre.
2. A part belongs to one edge of the screen, comes from there and floats a little off it.
3. Glass: the dark tone of the terminals, thin (40 %, `launcherGlass`), over a blur of the windows that are really below
   it (`glassShows`), softer than that of the terminals (`glassBlur`, the rule `blur_strength` of Shale), so that lines of text
   can be told apart. Not the wallpaper through the
   windows (the user: "looks like an xray blur"), and never so dense that nothing shows.
4. Nothing is laid over a picture, no gradient either: its words have their own piece.
   Colours and glass as in the user's own programs (terminal, Zed, Discord, Spotify), which get the same palette: a
   dark surface of the wallpaper's base colour (`launcherGlass`, `launcherBlur`), a thin line around it, ink and one muted tone for words. The accent is only for keys, signs and
   icons; what is chosen has the container tone (`Colors.glassChosen`), never light or loud. Check over several wallpapers.
   A scroll bar is a slim piece of its own (`Rail`) with the slant of the pieces beside it, never a line laid on one.
   A mode does not shrink what is there: it grows out of it. In the frame edit of the picker only the edited picture
   stands straight; the others and the words keep their slant, wedges stay open between them.
   Scrolling follows the wheel, the fingers or the bar without steps, and glides to the nearest one when let go (`Follow`).
   Words on a slanted piece may lean with it.
5. Small and calm: three rows at most, words hold still, nothing overlaps, nothing is shown twice.
6. Soft like the user's windows: round corners (`pieceRadius` 14) and gaps with the desktop in them (`pieceGap` 8). A part
   that runs along an edge goes the whole way and stands 48 px off it.
7. Keys and mouse both work; every look is a setting (Nix, file, settings page).

## Next

- Sixth opinion (2026-12-23): the frame edit straightened and shrank everything, the upright scroll bars did not fit, the
  words should lean. Built, waits for the look. The user wants these two right before any other part.
- Seventh opinion (2026-12-23): the sheet of the launcher scrolls sideways. Eighth: smooth scrolling that glides to the
  nearest one, the bar of the picker the other way round, the edited picture straight. Ninth: the frame goes round
  the corners of the picture; lanes fill from the top down, three high, all as wide. Tenth: the ribbon shows
  the part of a picture that its frame chose; alt with a digit in the picker. Eleventh: one
  text size in the whole launcher (`launcherText`). Twelfth: the desktop moves
  and zooms to a saved frame (`wallpaperGlide`). Thirteenth: the first square of the card
  is the accent of a picture without a chosen colour. Fourteenth: thin glass over the windows, no xray, with a lighter blur of its own. Built, waits for the look.
- Part 3 (2026-12-23), what the user said: no literal dial, nothing spiky; the ring of the old i3 lock; the blurred screen
  with the clock pulled forward, not only the wallpaper; the login beside the clock, as one clear stack in proportion;
  placement by rules, tried on every wallpaper; no outline around glass; the media controls must work. The older lock on
  the desktop machine was a good model (initial in the ring, name, cover card, lighter blur).
  Then: no slanted card around the login, and the clock stays exactly where the desktop has it.
- After that: part 4, the screenshot tool.
