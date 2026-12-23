# The retheme

Goal: a shell that looks like nothing else, with every part clearly from the same hand. No feature is lost.
One part at a time: build it in the real shell or as a running prototype, test it headless, put it live, get the
user's opinion, fix it, then the next part. One part is open at a time. Beads: epic lattice-tay.

## Parts

- [x] Font: Recursive, each use adjustable (PR 47)
- [x] 1 Wallpaper picker (tay.27), live, second version waits for the opinion
- [x] 2 Launcher (tay.28), live, waits for the opinion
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

1. The slant is an accent (the user: "it should be an accent not a primary thing"). What is chosen is almost
   straight, with a tiny slant (`chosenSlant`); only what is folded around it is cut at 10 degrees (`pickerSlant`).
2. A part belongs to one edge of the screen, comes from there and floats a little off it.
3. Clear dark glass that shows the windows; no frosted cards.
4. The wallpaper's colour is in words and icons, not in the ground.
5. Small and calm: three rows at most, words hold still, nothing overlaps, nothing is shown twice.
6. Soft like the user's windows: round corners (`pieceRadius` 14) and gaps with the desktop in them (`pieceGap` 8). A part
   that runs along an edge goes the whole way and stands 48 px off it.
7. Keys and mouse both work; every look is a setting (Nix, file, settings page).

## Next

- Third opinion on the picker and the launcher (2026-12-23): the launcher as far off the bottom as the picker is off the
  right, and edge to edge; round corners and gaps, as the user's windows have. Built, waits for the user's look.
- After that: part 3, the lock screen with the dial from the bottom edge.
