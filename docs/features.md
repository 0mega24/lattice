# Features

What each part of Lattice does, with the settings and commands that belong to it. Every setting is in
[Configuration](config.md); the keys are in [Keys and commands](keys.md). What is missing: [Known issues](known-issues.md).

The wallpapers in the pictures are not part of Lattice. They are from NASA.

## Bar and island

![The desktop: a large clock behind an astronaut, with weather and system widgets](images/desktop.webp)

### Bar

Slices of glass with a gap, one solid bar over a single full window (`barStyle`); its parts and their order: `bar`, for each display `barScreens`.

### Island

One row of glass pieces that changes in its place: clock with the cover as a slice, level, message, new song, lyrics; under the pointer the song opens with cover, line and controls, a message with its text; click, wheel, right click, `latticectl island`; small changes (network, Bluetooth, charger, output, recording, switches, keyboard layout and caps lock: `islandNews`); a second side (`islandSide`); the level is handled in its place; sizes and date are settings (`island...`). One solid bar in monocle (`barSolid`); the bar can hide in monocle or on the other displays (`barHide`).

### Ribbon

The status icons are slices of the bar (`barStatus`); related ones share a ground (`barBlocks`); a press on one opens only that one below it, with a slim slice beside it: that, its head, `.` or a double click on the icon shows all of them as one ribbon at the right (`controlsAlone`): power (hold, `sessionHold`), messages, battery with its graph, levels (volume, microphone, brightness, each program) and outputs, Bluetooth, Wi-Fi and VPN, switches, codes, tray with its menus; ↑↓ rows and pieces, tab the next piece, ←→ a level, letters jump, alt shows the keys, `x` dismisses, leaves a network or forgets a device; sizes are `controls...`, the switches and their order `controls`; the power mode needs power-profiles-daemon.

### Levels

The island for a moment after a key, and the columns of the ribbon.

### Privacy

Pipewire capture streams; own meter ignored.

### Keys on windows

`latticectl labels [ACTION]`: a key on every window that shows, on all displays (not on a scratchpad window, nor behind a full-screen one); it goes to the window, or runs the action, a command of Shale with `{}` for the window (`labels node {} -c` closes it; `labelKeys`). A window that the keys move (`shalec node --chord`): a letter on each window it can go to, then a bar on each side of that one.

### Which-key

The keys that can follow, 200 ms after a key chain of Shale began, on a sheet from edge to edge at the bottom of the focused display.

## Launcher

![The launcher with a row of apps](images/launcher.webp)

### Launcher

One line of see-through pieces from the left edge of the main screen to the right one (super+d), as far off the bottom as the picker is off the right (`launcherGap`); the pieces are round and apart like windows (`pieceGap`, `pieceRadius`); `^` or up lifts all apps, the prefix modes rise as a sheet; the sheet scrolls sideways (left and right, page keys, wheel, the level bar under it), all pieces have one small slant (`chosenSlant`); ctrl o or a right click: what else a hit can do (actions of an app, dock, desktop, keep or delete a copied entry).

### Clipboard

Launcher # mode; needs cliphist; ctrl d keeps an entry in `~/.local/state/lattice/clips` (readable by the user only), kept ones come first; a copied picture has a large preview (`launcherPreview`).

### Emoji and symbols

Launcher : mode.

### Keys sheet

Super /: the keys section of the settings with the cursor in the search; a key that does what another one does is yellow; enter or a click runs it.

### Key labels

Config.keyLabels: quiet letters (lit in the word or at the end of the row), chips, or shown while alt is held.

### Reminders and calendar

"Coming up" in the today piece of the dashboard: `n` writes one, a press does it, a press on a day shows that day; launcher `+ fri 10:30 buy lights`; `latticectl remind "in 20 min tea"`; due ones stay in the island with Done and In 10 min. Calendars (Google: the secret iCal address) by `calendarFeeds`, with a notice before each event (`calendarNotice`).

## Panels

![The dashboard](images/dashboard.webp)

![The controls](images/controls.webp)

### Dashboard

The island opens into one band from edge to edge: system, music, today, weather, storage and work, one open and the others folded to a few words (`dashboardTabs`, `dashboardHeight`, `dashboardDim`).

### Notes and todo

Notes in the work piece of the dashboard (~/notes/lattice.md).

### Weather

Open-meteo; set weatherLocation in config.toml; weather piece of the dashboard (hours and days), the island, optional bar module.

### Power profiles

Controls row; grayed without power-profiles-daemon.

### Session menu

The piece "Leave" of the ribbon; log out, restart and power off are held (`sessionHold`).

### Authenticator

A piece of the ribbon for one-time codes; alt with a digit copies, alt+e edits; bar shield; `latticectl authix`. It needs a separate program that is not public yet.

### Password question

PolicyKit: the screen steps back, the ring of the lock with what is asked and what to do; a letter lights an arc, enter or a click on the ring allows, esc cancels.

## Overview and windows

![The overview of all workspaces](images/overview.webp)

### Overview

A press on the slice of the current workspace, or `latticectl overview`: the slices of the bar open into a band of leaning pictures, drawn from the wallpaper and the windows at their places, with only the number below the folded ones (`overviewSize`, `overviewDim`); arrows, tab, wheel and digits; letters look for a window of this display.

### Window overview

The one of Shale (`shalec overview toggle`), super Tab. Over it: the app and the title of each window, the names of the workspaces and what is typed (`overviewTitles`).

### Tabs

Windows that share a place (`tabs.enabled` in Shale, off by default): the icon and the title on each tab (`tabTitles`, `tabIcons`), dark or light by the color Shale gives the tab. Shale draws the tabs and has their clicks and drags.

### Private windows

A window that Shale keeps out of captures (`private = "hide"`) shows its app, not its title, wherever the shell writes one (`hidePrivateTitles`), and has no picture in the overview.

### Errors in Shale's config

A card at the top right after a load with errors, until a click or a load without.

### Hung Xwayland

One notification when Shale ended an Xwayland that did not answer, and all X11 programs with it.

## Wallpapers

![The wallpaper picker](images/wallpapers.webp)

### Wallpaper picker

One ribbon from the top of the screen to its bottom, off the right edge (`pickerGap`), cut into slanted slices with round corners and the desktop between them (`pieceGap`, `pieceRadius`); the chosen picture is open, clear and only a little slanted (`chosenSlant`), its words are on a piece of glass below it, the words lean with it (`pickerLean`), a slim slanted scroll bar between the two shows and changes the place in the folder, `e` opens the picture to the left until all of it shows, to move what the screen shows, and the ribbon shows that part; alt with a digit goes to a picture in view (super+alt+w, `latticectl wallpapers`, settings, desktop menu); filter by name and color family, transition, lead color and frame per picture; the desktop changes only on enter (after the panel closes) or space.

### Wallpaper transitions

Own shaders; default: outline when the image has a subject (map from `scripts/wallmap`, cached), colonies otherwise; `latticectl wallpaper PATH [SHADER]` plays one; the desktop's clock, media and readout step out while one plays; frame times in the log.

### Spanned wallpaper

Two or more screens on: Shale's primary keeps the full shell and the saved wallpaper (the others: workspaces only in the bar, no clock, media or System widget), and the side screens follow it (`sideWallpaper`: by place, horizon, facets, mist or the whole wallpaper); a change crosses the screens as one movement on one clock (`wallpaperCrossing`: the primary first, the others from its edge outwards; a late picture fades in); the `spans` helper draws the looks that need a picture for every image of the picker's folder in the background (cache `~/.cache/lattice/span/`); one screen: the full shell on it.

### Video wallpapers

A video (mp4, webm, mkv, mov) in the wallpaper folder is a wallpaper by its first frame; one with the name of a picture (city.jpg, city.mp4) plays over that picture. No sound; plays while plugged in (`wallpaperVideo`), on the displays of `videoScreens`, stops under windows, on the lock screen, while you are away and with Reduce motion. The clock, layers and effects lie over it: they are made for the first frame, so they fit a video whose camera stands still. Needs Qt Multimedia and `ffmpeg`.

### Effects on the wallpaper

Rain, snow, mist, smoke, motes or an aurora, or what the weather is (`wallpaperEffect`; in the picker `x`, for one wallpaper): some of it in front of the picture, some behind what is near, the rest behind what is far (`effectLayer`). Stronger with the music or the load (`effectFollows`). Stops under windows, on the lock screen, while you are away, with Reduce motion, and on battery unless `effectRateBattery` is above 0. The pointer clears mist, pushes snow and motes, bends rain and leaves smoke (`effectPointer`); widgets, clock and graph lean away from it by their depth (`parallax`). One weather over all displays (`effectScreens`: main, all, others). All of it is in the widget editor under `e`.

### Clock behind the subject

On by itself for each wallpaper with a clear subject (scripts/wallmap), whatever its transition is; the shell looks for a place where the subject covers a part of the digits; drag it, + and - for the size, b for behind, in front or off, 0 back to the found place, kept per wallpaper (`clockPlaces`); size, hidden part, font, weight, spacing, colon, opacity and shadow in settings; no clear subject: the clock in the corner.

### Layers in the wallpaper

Up to three steps in the depth of a picture (near, middle, far; scripts/wallmap, local models): the clock (`clockPlaces`), the load graph (`loadLayer`) and each widget (`widgets`) can go behind one; `b` in the widget editor. A widget can also go by its place (behind what covers a little of its side), or move to the nearest edge of a layer (`widgetDepth`, `widgetCover`; never through its middle, and shortcuts stay in front). Line art on one color is keyed, and covers with its body or only its lines (`subjectStyle`); `subjectFeather` softens the edge.

A picture that comes out wrong takes masks by hand: black and white, white covers, in `masks/` beside it: `<name>.png` for the subject, `<name>.near.png`, `.middle.png` and `.far.png` for the layers. `scripts/wallmap edit IMAGE` writes what was found there, to paint over in any editor; `latticectl layers` then shows it in the running shell.

### Load on the wallpaper

The last 80 s of load across the wallpaper (`loadLayer`, off by default; `g` in the widget editor): one graph with its area behind the subject, or one landscape for each layer: CPU behind what is near, GPU behind the middle, memory behind what is far, each from the edge of its own layer. Landscape or bars (`loadShape`); on the main display, all, the others, or one across all (`loadScreens`).

## Desktop

![The dock and shortcuts on the desktop](images/dock.webp)

### Desktop widgets

Clock, system, storage, media, weather, date and calendar as cards on any screen (`widgets` in config.toml or Nix: item, screen, x, y); arrange them from the desktop menu, settings, the launcher or `latticectl open widgets`: one line with what there is, a second one for what is chosen; drag, tab and arrows, 1-9 sends to a screen, x removes; a drag on the empty desktop draws a selection box, a click there ends it; Config.desktopWidgets: always, desktop (empty desktop only) or off.

### Desktop shortcuts

Widget `shortcuts`; added from the right-click menu of the desktop (an app, or a typed place, link or `>` command), by a drop or with ctrl d in the launcher; a drag moves one, a right click renames it, changes its icon or removes it.

### Dock

Auto-hide; the kept ones (`dockPinned`), the most launched (`dockFrequent`) and what runs; a right click: new window, actions of the app, keep in or remove from the dock, close, add apps; a drag moves an app or, up and away, unpins it; the list is in Settings, Appearance; off by default (`dock`).

### System readout

One line per processor, graphics card, drive and share the machine has: busy is a line over time, full is a block (yellow from 85 %, red from 95 %); on the desktop, in the system and storage pieces of the dashboard, and in the bar while a part is over 80 % busy or a drive over 85 % full (`showBusy`). NVIDIA through NVML, amdgpu from sysfs, i915 from DRM fdinfo. Mount changes come from the kernel; network shares are never opened, so they show no size.

### Lyrics

lrclib; off by default (Config.lyrics); island line at a fixed width.

## Screenshots

![The screenshot tool](images/capture.webp)

![The card after a screenshot](images/shot.webp)

### Capture

`capture.qml` (from HyprQuickFrame, MIT): the screen freezes; drag an area, click a window (tab: the next one) or press space for the screen, all from the same start. The words stand beside the selection, on nothing but the dimmed screen, or in a row where it leaves no room (`capture/components/place.js`): save (also copies), copy, edit, pin (stays where it was), text (tesseract), video, phone (kdeconnect); enter does the first one (`captureEnter`). Options, remembered: mouse shown, wait 3 or 10 s; for a video audio (system, microphone, both) and GIF. Edges and corners resize, shift keeps the shape, a drag inside moves, arrows move, shift with arrows resizes, ctrl is one pixel; more than one screen at the largest scale it touches (a recording keeps to one); the size is that of the picture. esc or a right click clears, then leaves. After it the picture is in a corner, clear, with edit, pin, text, folder or save, and delete on glass below it; the line between them is the time left (`captureCard`, `captureKeys`, `latticectl shot-keys`); drag and scroll a pin. full and pick stay in the shell.

### Color picker

`latticectl screenshot pick`, loupe.

## Lock and login

![The lock screen](images/lock.webp)

### Lock

The big clock in front of the blurred session, a login with a ring beside it (`lockRingSize`), all placed from the wallpaper's clock place (`lockFollow`); music with cover, progress and keys (media keys; ctrl with space and arrows); battery on laptops only; power menu (ctrl p) that asks for the password; or the sharp wallpaper with the clock behind its subject (`lockBackdrop`); dashes instead of the ring (`lockPrompt`); what shows: `lockParts`.

### Login screen

`greeter.qml`: the lock screen as a greetd greeter; the host runs it in a bare compositor and keeps a text login as the fallback ([architecture](architecture.md#login-screen)).

## Settings and plugins

![The settings panel](images/settings.webp)

### Settings hub

Every word of the shell is in `lang/en.json`, a language is one more file (`language`, [Languages](languages.md)); the line and the sheet of the launcher: sections as pieces (1 to 6, tab, ← →), the rows of the open one in columns that scroll sideways, a word about the row in use; every setting of data/settings.json; ↑↓ and page keys choose, ← → change (shift: further), enter uses, del goes back to the usual value, `/` finds in every section, alt shows the row keys; the bar of each display (`bar`, `barScreens`): drag a piece or shift with h j k l.

### Displays

A section of the settings (super+alt+p, controls → e): a map of the displays to drag, `[` `]` or a press picks one, row keys, ⇧hjkl nudge, t test, y keep, n revert, u undo; layouts in ~/.config/lattice.

### Plugin system

Folders in `~/.config/lattice/plugins` or `plugins/` add parts of the bar, launcher modes and dashboard pieces: [Plugins](plugins.md).
