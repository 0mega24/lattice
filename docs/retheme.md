# The retheme

Goal: a shell that looks like nothing else, with every part clearly from the same hand. No feature is lost.
One part at a time: build it in the real shell or as a running prototype, test it headless, put it live, get the
user's opinion, fix it, then the next part. One part is open at a time. Beads: epic lattice-tay.

## Parts

- [x] Font: Recursive, each use adjustable (PR 47)
- [x] 1 Wallpaper picker (tay.27), live; changes asked, see below
- [ ] 2 Launcher (tay.28): design approved as a prototype; the port is on branch `launcher`, not live
- [ ] 3 Lock screen with the dial from the bottom edge (tay.29; option C liked)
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

1. Straight is the rule, the slant is the accent (the user: "it should be an accent not a primary thing"). What is
   chosen is upright; only what is folded around it is cut at 10 degrees (`Theme.tan`).
2. A part belongs to one edge of the screen, comes from there and floats a little off it.
3. Clear dark glass that shows the windows; no frosted cards.
4. The wallpaper's colour is in words and icons, not in the ground.
5. Small and calm: three rows at most, words hold still, nothing overlaps, nothing is shown twice.
6. Keys and mouse both work; every look is a setting (Nix, file, settings page).

## Next

- Picker: the chosen picture not slanted, the others slanted; a little narrower; a little off the screen edge.
  The user calls the straight one "just an idea": show it live. First values: 540 px on the laptop (was 640), 12 px off.
- Launcher: the same rule for the chosen app. Whether it floats off the edge is open; first try: yes, 12 px, a setting.
  Done: all modes open and photograph well at 1920x1200 with 30 windows, no overlaps found, `make check` passes.
  Not done: scrolling to the ends, the mouse, launching, closing, 3840x2160 and 1366x768, light mode, IPC toggle.
