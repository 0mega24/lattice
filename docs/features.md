# Features

The 28 features of the design canvas (Lattice board 03), plus what the old shell had.
Status: done, partial, todo, dropped. Each item is checked against the old shell before "done".

| # | Feature | Status | Notes |
|---|---|---|---|
| 1 | Bar | done | floating groups, band in monocle, config.bar modules; one cell for each workspace of the screen, also when an undocked laptop shows two parts of it side by side; a blank screen has none |
| 2 | Island | partial | level, track, rec, notification, media; lyrics line todo |
| 3 | Launcher | partial | one line of see-through pieces from the left edge of the main screen to the right one (super+d), as far off the bottom as the picker is off the right (`launcherGap`); the pieces are round and apart like windows (`pieceGap`, `pieceRadius`); `^` or up lifts all apps, the prefix modes rise as a sheet; the sheet scrolls sideways (left and right, page keys, wheel, the level bar under it), all pieces have one small slant (`chosenSlant`); preview pane, desktop actions todo |
| 4 | Controls | done | power row needs power-profiles-daemon (not installed) |
| 5 | Settings hub | done | sections 1 to 6, / searches; every setting of data/settings.json: colours, sizes, motion, times, warnings, widgets, lock, capture |
| 6 | Displays | done | own panel (super+alt+p, controls → e): drag map, row keys, h/l cycle, ⇧hjkl nudge, t test, y keep, n revert; layouts in ~/.config/lattice |
| 7 | Dashboard | done | old tabs + work tab (agents, machines, bd ready, notes); weather in overview |
| 8 | Notifications | done | |
| 9 | Levels | done | island, edge drawer, controls |
| 10 | Capture | done | capture/ (from HyprQuickFrame, MIT) on Shale: freeze, region, window, screen; the selection stays (dots resize, a drag inside moves it) and can cover more than one screen, saved at the largest scale it touches (a recording keeps to one screen), ↵ or a double click takes it, esc clears it, then quits; c a picture, v a recording, o the options, which are remembered: pointer, wait 3 or 10 s, copy only, edit first, send to phone; for a recording sound (system, microphone, both) and GIF. A card in the corner then offers edit, pin, folder (`captureCard`; it has the keyboard for `captureKeys` seconds after the capture, while the pointer is on it, or after `latticectl shot-keys`: then its letters are lit); a pin stays on top, drag and scroll it. full and pick stay in the shell |
| 11 | Overview | done | the one of Shale (`shalec overview`), super Tab. Over it: the app, the title and the workspace of each window, the mark and the search text (`overviewTitles`, needs a rule in Shale). A window that Shale keeps out of recordings shows its app, not its title, here and wherever the shell writes one (`hidePrivateTitles`) |
| 12 | Lock | done | your session out of focus, or the sharp wallpaper with the clock behind its subject (`lockBackdrop`); dashes or your picture in a ring (`lockPrompt`); date, weather, music, notification count and battery (`lockParts`); spec/decisions/0006 |
| 13 | Clipboard | partial | launcher # mode; needs cliphist installed |
| 14 | Emoji and symbols | done | launcher : mode |
| 15 | Colour picker | done | `latticectl screenshot pick`, loupe |
| 16 | Keys sheet | done | super / |
| 17 | Which-key | done | the keys that can follow, 200 ms after a chord of Shale began, on the focused screen; also a card with the errors of Shale's config after a load that had some |
| 17a | Window labels | done | `latticectl labels [ACTION]`: a key on every window that shows, on all screens (not on a scratchpad window, nor behind a fullscreen one); it goes to the window, or runs the action, a command of Shale with `{}` for the window (`labels node {} -c` closes it); decision 0009 |
| 18 | Wallpaper picker | done | one ribbon from the top of the screen to its bottom, off the right edge (`pickerGap`), cut into slanted slices with round corners and the desktop between them (`pieceGap`, `pieceRadius`); the chosen picture is open, clear and only a little slanted (`chosenSlant`), its words are on a piece of glass below it, the words lean with it (`pickerLean`), a slim slanted scroll bar between the two shows and changes the place in the folder, `e` opens the picture to the left until all of it shows, to move what the screen shows, and the ribbon shows that part; alt with a digit goes to a picture in view (super+alt+w, `latticectl wallpapers`, settings, desktop menu); filter by name and colour family, transition, lead colour and frame per picture; the desktop changes only on enter (after the panel closes) or space |
| 18b | Wallpaper transitions | done | own shaders; default: outline when the image has a subject (map from `scripts/wallmap`, cached), colonies otherwise; `latticectl wallpaper PATH [SHADER]` plays one; the desktop's clock, media and readout step out while one plays; frame times in the log |
| 18c | Spanned wallpaper | done | two or more screens on: Shale's primary keeps the full shell and the saved wallpaper (the others: workspaces only in the bar, no clock, media or System widget), and the side screens follow it (`sideWallpaper`: by place, horizon, facets, mist or the whole wallpaper); a change crosses the screens as one movement on one clock (`wallpaperCrossing`: the primary first, the others from its edge outwards; a late picture fades in); the `spans` helper draws the looks that need a picture for every image of the picker's folder in the background (cache `~/.cache/lattice/span/`); one screen: the full shell on it |
| 18d | Key labels | done | Config.keyLabels: quiet letters (lit in the word or at the end of the row), chips, or shown while alt is held |
| 19 | Privacy | done | pipewire capture streams; own meter ignored |
| 20 | Weather | done | open-meteo; set weatherLocation in config.toml; dashboard card, optional bar module |
| 21 | Power profiles | done | controls row; greyed without power-profiles-daemon |
| 22 | Lyrics | done | lrclib; off by default (Config.lyrics); island line at a fixed width |
| 23 | Notes and todo | done | dashboard work tab notes pad (~/notes/lattice.md) |
| 24 | Dock | done | auto-hide, most launched + running; off by default (Config.dock) |
| 25 | Plugin system | partial | plugins/<name>/Bar.qml bar modules; dash cards and launcher modes todo |
| 26 | Desktop widgets | done | clock, system, storage, media, weather, date and calendar as cards on any screen (`widgets` in config.toml or Nix: item, screen, x, y); arrange them from the desktop menu, settings, the launcher or `latticectl open widgets`: drag, tab and arrows, 1-9 sends to a screen, x removes; a drag on the empty desktop draws a selection box; Config.desktopWidgets: always, desktop (empty desktop only) or off |
| 26a | Clock behind the subject | done | on by itself for each wallpaper with a clear subject (scripts/wallmap), whatever its transition is; the shell looks for a place where the subject covers a part of the digits; drag it, + and - for the size, b for behind, in front or off, 0 back to the found place, kept per wallpaper (`clockPlaces`); size, hidden part, font, weight, spacing, colon, opacity and shadow in settings; no clear subject: the clock in the corner |
| 26c | Session menu | done | full screen, made of type: the chosen word on one line beside a ring of dots; log out, restart and power off are held until the ring is full (`sessionHold`) |
| 26d | Load on the wallpaper | done | the last 80 s of load across the wallpaper: the area behind the subject, the line in front (`loadLayer`, off by default; `g` in the widget editor) |
| 26b | System readout | done | one line per processor, graphics card, drive and share the machine has: busy is a line over time, full is a block (yellow from 85 %, red from 95 %); on the desktop, on the dashboard's system, storage and graphics tabs, and in the bar while a part is over 80 % busy or a drive over 85 % full (`showBusy`). NVIDIA through NVML, amdgpu from sysfs, i915 from DRM fdinfo. Mount changes come from the kernel; network shares are never opened, so they show no size |
| 27 | Lab | dropped | the user dropped the variant system |
| 28 | Authenticator | done | old page and service ported; bar shield; latticectl authix |
| 29 | Login screen | done | `lock/greeter.qml`: the lock screen as a greetd greeter; the host runs it in a bare compositor and keeps a text login as the fallback (spec/decisions/0003) |

Old shell parity: tray menus (done), on-screen keyboard (done), recording overlay (done),
notification and authix buttons in the bar (done).
