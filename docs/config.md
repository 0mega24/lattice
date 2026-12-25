# Configuration

Generated from `data/settings.json` by `make docs`. Do not edit by hand.

Lattice reads four layers, each over the one before:

1. The defaults below.
2. `~/.config/lattice/defaults.toml`: your own defaults, or the `settings` of the home-manager module.
   The shell never writes it.
3. `~/.config/lattice/config.toml`: what you change in the settings panel (super alt v). The shell writes
   only the settings that differ from layers 1 and 2.
4. `~/.config/lattice/fixed.toml`: final settings, from the home-manager module with
   `mutableSettings = false`. The panel shows them as set in nix and does not change them.

An object setting keeps the default of each key you leave out: `bar.left` alone does not change
the other bar groups.

The files reload while the shell runs. A value of the wrong type is skipped, and the layer below shows.
In a path, `~/` is the home folder.

## By hand

`config.toml` is plain text ([TOML](https://toml.io)): `name = value`, texts in quotes, `#` before a comment.
The headings are the ones of this page. They are there for the reader: a setting also works at the top of
the file, without a heading.

```toml
wallpaper = "~/Pictures/dawn.jpg"

[appearance]
mode = "dark"
chosenSlant = 5   # 0 is straight
pickerGap = 48

[general]
launcherGlass = 0.88

[bar]
barSize = 32
left = ["mark", "workspaces", "window"]

[wallpaperFrames]
"dawn.jpg" = { x = 0.45, y = 0.5, zoom = 1 }
```

The settings panel writes to the same file and changes only the value you changed: your comments and your
order stay. After a mistake the shell keeps its settings and says the line. `latticectl doctor` checks the
files too. A `config.json` of an older version is taken over once and kept as `config.json.old`.

## With Nix

Every setting below is an option of the home-manager module, with its type, range and choices checked
when the configuration is built:

```nix
{
  imports = [ inputs.lattice.homeManagerModules.default ];
  programs.lattice = {
    enable = true;
    settings = {
      mode = "dark";
      barOpacity = 0.7;
      bar = {
        left = [ "mark" "workspaces" "window" ];
        center = [ "island" ];
        right = [ "tray" "status" "notifications" "power" ];
      };
    };
    # mutableSettings = false; # the panel can not change what is set here
  };
}
```

## General

| Key | Values | Default | What it does |
|---|---|---|---|
| `language` | text | `"auto"` | Language of the shell, such as en or de. Auto follows the session. Add or change one in ~/.config/lattice/lang/CODE.json. |
| `use24Hour` | bool | `true` | Show the clock as 13:05 instead of 1:05 pm. |
| `nightLight` | bool | `false` | Makes screen colors warmer. Needs wlsunset. |
| `nightLightTemp` | 2500 to 5500 | `3800` | Color temperature of night light. Lower is warmer. |
| `doNotDisturb` | bool | `false` | Hides notification pop-ups. Notifications still collect in the list. |
| `weatherUnits` | `"celsius"`, `"fahrenheit"` | `"celsius"` | Units for the weather in the bar, dashboard and desktop widgets. |
| `weatherLocation` | text | `""` | A city name, such as "Berlin", looked up on Open-Meteo. Leave empty to turn weather off. |
| `calendarFeeds` | text | `""` | Addresses of calendars to show (iCal), with spaces between them. In Google Calendar: the settings of a calendar, Secret address in iCal format. An .ics file, or a file with one address per line, works too: use one with Nix, whose store everybody on the machine can read. |
| `calendarNotice` | 0 to 120 | `10` | How long before an event the island tells it. 0 is never. |
| `calendarEvery` | 5 to 240 | `15` | How often the calendars are read. |
| `notesFile` | path | `"~/notes/lattice.md"` | The text file behind the notes on the dashboard's Work tab. |
| `terminal` | path | `"~/.config/shale/terminal.sh"` | The command that opens a terminal. |
| `launcherModes` | `"windows"`, `"run"`, `"calc"`, `"symbols"`, `"keys"`, `"clipboard"`, `"shell"`, `"remind"` | `["windows","run","calc","symbols","keys","clipboard","shell","remind"]` | Prefix modes in the launcher, in order. Apps (no prefix) are always on. plugin:<name> adds one from a plugin. |
| `dashboardTabs` | `"system"`, `"music"`, `"today"`, `"weather"`, `"storage"`, `"work"` | `["system","music","today","weather","storage","work"]` | Dashboard tabs, left to right; keys 1–9 open them in this order. Keep at least one. Music shows while a player runs, Weather once a location is set. plugin:<name> adds one from a plugin. |
| `dashboardHeight` | 320 to 800 | `372` | Height of the dashboard. The shell's text size also scales it. |
| `dashboardDim` | 0 to 0.9 | `0` | How much the rest of the screen darkens and blurs behind the dashboard. 0 leaves it as it is. |
| `dashboardLoads` | `"processor"`, `"memory"`, `"graphics"`, `"battery"` | `["processor","memory","graphics"]` | What the dashboard's System overview shows, top to bottom. |
| `captureCard` | 0 to 60 | `8` | How long the preview stays in the corner after a capture. It stays while the pointer is over it. 0 shows a notification instead. |
| `captureCorner` | `"bottom-right"`, `"bottom-left"`, `"top-right"`, `"top-left"` | `"bottom-right"` | Where the preview appears after a capture. |
| `captureKeys` | 0 to 30 | `0` | How long the preview takes the keyboard after a capture, so its shortcuts work right away. 0 never takes it: use the mouse, or bind `latticectl shot-keys`. |
| `captureHover` | bool | `false` | The preview also takes the keyboard while the pointer is over it. |
| `captureEditor` | `"satty"`, `"gradia"` | `"satty"` | The app that opens screenshots when you choose Edit. |
| `captureDim` | 0 to 0.95 | `0.8` | How much the screenshot tool darkens the area outside the selection. |
| `captureEnter` | `"save"`, `"copy"` | `"save"` | What Enter and double-click do with the selection: save and copy, or copy only. The other action has its own key. |
| `captureWords` | 12 to 40 | `19` | Size of the text next to the selection. |
| `pinSize` | 0.1 to 1 | `0.35` | Largest share of the screen a pinned screenshot uses at first. Scroll on it to resize. |
| `hidePrivateTitles` | bool | `true` | Windows that Shale keeps out of screenshots and recordings (its rule `private = "hide"`) show their app name instead of their title everywhere in the shell. |
| `screenshotFolder` | path | `""` | Where screenshots are saved. If empty, Screenshots in your Pictures folder. |
| `recordingFolder` | path | `""` | Where recordings are saved. If empty, Recordings in your Videos folder. |
| `gifRate` | 5 to 30 | `12` | Frames per second of a recording saved as GIF. |
| `gifWidth` | 200 to 2560 | `900` | Maximum width of recordings saved as GIF. |
| `weatherEvery` | 10 to 240 | `30` | How often the weather updates. |
| `launcherPreview` | 0 to 600 | `220` | Height of the large preview of a copied picture in the clipboard list. 0 turns it off. |
| `launcherRows` | 1 to 8 | `3` | How many result rows show above the launcher. The rest scroll sideways. |
| `overviewSize` | 0.3 to 0.8 | `0.62` | Height of workspace previews in the overview, as a fraction of the screen height. |
| `overviewDim` | 0 to 1 | `0.6` | How much the screen darkens behind the overview. 0 leaves only the blur. |
| `overviewTitles` | bool | `true` | Shows apps, titles, workspace names, and the search text over the window overview of Shale (`shalec overview`). |
| `tabTitles` | bool | `true` | Writes the title of each window on its tab, where windows share a place (`tabs.enabled` in Shale). Shale draws the tabs. |
| `tabIcons` | bool | `true` | Shows the app icon before the title of a tab. |
| `labelKeys` | text | `"abcdefghijklmnopqrstuvwxyz"` | The keys `latticectl labels` puts on the windows, in order. Windows on the left get the first ones. |
| `launcherHeight` | 30 to 96 | `40` | Height of the launcher at the bottom of the screen. |
| `launcherText` | 10 to 24 | `15` | Text size in the launcher. The shell's text size also scales it. |
| `launcherGap` | 0 to 400 | `48` | Space between the launcher and the bottom of the screen. |

## Bar

| Key | Values | Default | What it does |
|---|---|---|---|
| `controls` | `"quiet"`, `"night"`, `"awake"`, `"mode"`, `"profile"`, `"layout"`, `"keyboard"`, `"dock"`, `"lyrics"`, `"record"`, `"lock"`, `"keys"`, `"settings"` | `["quiet","night","awake","mode","profile","layout","keyboard","dock","lyrics","record","settings"]` | Which quick settings the control center shows, in order. Hidden ones still work by their key. Space turns one on or off; h and l move it. |
| `barStatus` | `"switches"`, `"network"`, `"bluetooth"`, `"levels"`, `"battery"` | `["switches","network","bluetooth","levels","battery"]` | Status icons in the bar, in order. Each opens its section of the control center, which also has the hidden ones. |
| `controlsAlone` | bool | `true` | An icon in the bar opens only its own section, below it. A double click on the icon, a click on the section's heading, or the . key shows all of them. Off: all of them open every time. |
| `controlsLevels` | `"volume"`, `"microphone"`, `"brightness"`, `"programs"` | `["volume","microphone","brightness","programs"]` | Sliders in the control center, in order. |
| `showStats` | bool | `false` | Shows CPU and memory use in the bar. |
| `showBusy` | bool | `true` | Also shows a CPU or GPU over 80 % busy, or a drive over 85 % full, while that lasts. |
| `barSize` | 20 to 48 | `26` | Height of the bar groups. |
| `barGap` | 0 to 24 | `4` | Space around the bar and between its groups. |
| `barCut` | 0 to 14 | `5` | How round the corners are where two bar segments meet. Small values keep the gap even. The outer ends use the tile corner radius. |
| `barText` | 10 to 24 | `15` | Text size for the whole bar. The island has its own text size. |
| `barPad` | 4 to 24 | `10` | Space at both ends of each part of the bar. The gaps inside a part follow it. |
| `windowGap` | 0 to 24 | `4` | Shale's outer window gap (outer_gap in its config), so the full-width bar covers it. |
| `barTitle` | 0.05 to 0.5 | `0.14` | Largest share of the screen width the window title uses. |
| `islandClock` | 10 to 28 | `16` | Size of the time in the island, and of slider values. |
| `islandText` | 10 to 24 | `15` | Size of the date and other text in the island. |
| `islandDate` | text | `"ddd d MMM"` | Date format in Qt.formatDate style: ddd Wed, d 23, MMM Dec, MM 12, yyyy 2026. Leave empty to hide the date. |
| `islandCover` | 0 to 160 | `50` | Width of the album art beside the clock while music plays. At 0 it is hidden, and only latticectl island opens the player. |
| `islandHeight` | 32 to 96 | `48` | Height of a notification expanded under the pointer. |
| `islandSong` | 80 to 240 | `128` | Height of the expanded player with album art and controls. |
| `islandArt` | `"always"`, `"playing"`, `"change"` | `"playing"` | When album art appears beside the clock. Hovering over the island always shows it. |
| `islandNews` | `"network"`, `"bluetooth"`, `"power"`, `"output"`, `"recording"`, `"switches"`, `"keyboard"` | `["network","bluetooth","power","output","recording","switches","keyboard"]` | Changes the island shows briefly. |
| `newsTime` | 0.5 to 10 | `2.5` | How long a status update shows in the island. |
| `islandGlass` | bool | `true` | When off, the island's text sits directly on the wallpaper while idle. |
| `islandSide` | `"music"`, `"messages"`, `"weather"`, `"battery"` | `["music","weather"]` | Shows the first of these that has something to show and is not already in the bar. If none is chosen, the space stays empty. |
| `levelTime` | 0.5 to 10 | `1.6` | How long the island shows a volume or brightness change. |
| `trackTime` | 0 to 30 | `4` | How long a new track shows in the island. 0 turns it off. |
| `toastTime` | 1 to 30 | `4.5` | How long a notification shows in the island. It stays in the list afterward. |
| `hideDelay` | 0.1 to 5 | `0.6` | How long the dock and a hidden bar wait to hide after the pointer leaves. |
| `batteryLow` | 5 to 50 | `15` | Charge level below which the battery icon turns red. |
| `diskNote` | 50 to 99 | `85` | Usage at which a drive turns yellow and shows in the bar. |
| `diskFull` | 50 to 100 | `95` | Usage at which a drive turns red. |
| `heatNote` | 40 to 110 | `80` | Temperature at which a sensor turns yellow. |
| `heatHigh` | 40 to 115 | `90` | Temperature at which a sensor turns red. |
| `busyLoad` | 30 to 100 | `80` | Load at which a CPU or GPU shows in the bar after 10 seconds. |
| `controlsWidth` | 320 to 700 | `440` | Width of the control center, the panel at the right with sound, network, notifications and power. |
| `menuHeight` | 0.2 to 0.95 | `0.6` | Tallest a menu gets, such as that of a tray icon, as a share of the screen. A longer one scrolls. |
| `controlsHeight` | 26 to 96 | `34` | Height of a row in the control center. |
| `controlsText` | 10 to 24 | `15` | Text size in the control center. The shell's text size also scales it. |
| `controlsFold` | 28 to 120 | `40` | Height of a collapsed control center section. Sliders get the remaining height. |
| `controlsLevel` | 160 to 1200 | `240` | Least height of the sliders in the control center. |
| `controlsColumn` | 20 to 90 | `30` | Width of a slider column in the control center. |
| `sessionHold` | 0 to 3000 | `900` | How long to hold Log out, Restart and Power off in the power menu. 0 means no hold. |

## Appearance

| Key | Values | Default | What it does |
|---|---|---|---|
| `mode` | `"dark"`, `"light"` | `"dark"` | Dark or light. Colors always come from the wallpaper. |
| `radiusPanel` | 8 to 20 | `14` | Panel corners. Bar groups, rows and chips follow it so nested corners stay concentric. Shale's windows use 14. |
| `iconDuotone` | bool | `true` | Draws app icons in two tones of the wallpaper color in the launcher, dock, bar, tray and overview. |
| `iconColor` | 0 to 1 | `0.35` | How much of an icon's original color stays in two-tone mode. 0 uses only the wallpaper color. |
| `keyLabels` | `"quiet"`, `"chips"`, `"alt"` | `"quiet"` | How panels show shortcut keys: a highlighted letter, a key chip before each row, or nothing. Holding Alt always shows them, and keys work either way. |
| `textScale` | 0.8 to 1.4 | `1` | Scales every text size of the shell. |
| `fontSans` | text | `"Geist"` | Font for text, titles and typing. Geist comes with the shell; any installed font works too. |
| `fontMono` | text | `"Geist Mono"` | Font for keys and code. Geist Mono comes with the shell; any installed font works too. |
| `fontWordsWeight` | 300 to 1000 | `420` | How bold text is, from 300 to 1000. |
| `fontTitleWeight` | 300 to 1000 | `720` | How bold titles and selected items are, from 300 to 1000. |
| `fontTypedWeight` | 300 to 1000 | `560` | How bold typed text is, from 300 to 1000. |
| `fontKeyWeight` | 300 to 1000 | `640` | How bold keys are, from 300 to 1000. |
| `fontCodeWeight` | 300 to 1000 | `400` | How bold code and one-time codes are, from 300 to 1000. |
| `wallpaperDirectory` | path | `"~/Pictures"` | The folder the wallpaper picker shows. |
| `panelOpacity` | 0 to 1 | `0.56` | How see-through everything is: panels take this value, and the bar, launcher, island and dock follow it, each a little lighter or denser. 0 leaves only the blur, 1 is solid. In light mode, surfaces stay denser. |
| `barOpacity` | 0 to 1 | `0.82` | Opacity of the floating bar groups. It follows Opacity until you set it. 0 leaves only the blur. |
| `barStyle` | `"auto"`, `"float"`, `"band"` | `"auto"` | Floating: separate groups. Full width: one edge-to-edge bar. Auto: full width while Shale's monocle layout is on. |
| `barSolid` | 0 to 1 | `1` | Opacity of the full-width bar, in monocle and where it auto-hides. 1 is fully opaque. |
| `barHide` | `"monocle"`, `"side"` | `[]` | Where the bar stays hidden until the pointer reaches the top edge. It hides again after the hide delay. |
| `reduceMotion` | bool | `false` | Shorten or skip animations. |
| `barsRate` | 0 to 60 | `20` | How often the bars that move with the music change. More is smoother and costs more power. 0 keeps them still. |
| `barsRateBattery` | 0 to 60 | `8` | The same while a laptop runs on its battery. 0 keeps them still. |
| `sideWallpaper` | `"place"`, `"horizon"`, `"facets"`, `"mist"`, `"same"` | `"place"` | What other displays show. Horizon extends the wallpaper's edge in low poly; Facets mirrors it into low-poly shards; Mist fades the edge into soft, dark light; Same shows the whole wallpaper. By position uses Horizon beside the main display and Same above or below it. |
| `wallpaperCrossing` | `"match"`, `"stretch"`, `"shards"`, `"wave"`, `"fade"`, `"together"`, `"separate"` | `"match"` | How a new wallpaper reaches the other displays. Stretch pulls the edge outward; Shards flips triangles; Wave continues the main display's transition; Fade cross-fades; All at once plays the same transition everywhere; Each on its own plays it on each display when its image is ready; Match style fits the Other displays setting. |
| `desktopWidgets` | `"always"`, `"desktop"`, `"off"` | `"always"` | When desktop widgets appear. |
| `dock` | bool | `false` | An auto-hiding dock at the bottom edge. Move the pointer to the edge to show it. |
| `dockApps` | 3 to 16 | `8` | How many of your most used apps the dock shows. |
| `dockFrequent` | bool | `true` | Fill the dock with the apps you start most, after the pinned ones. Off: only pinned and running apps. |
| `lyrics` | bool | `false` | Shows the current lyric line in the island. Sends the track name to lrclib.net. |
| `wallpaperVideo` | `"plugged"`, `"always"`, `"off"` | `"plugged"` | When the video of a wallpaper plays. A video (mp4, webm, mkv, mov) in the wallpaper folder is a wallpaper by its first frame; one with the name of a picture plays over that picture. It has no sound and stops under windows, on the lock screen, while you are away and with Reduce motion. Needs Qt Multimedia and ffmpeg. |
| `videoScreens` | `"main"`, `"all"`, `"others"` | `"all"` | Where a video wallpaper moves. Each display that shows it decodes it again. |
| `wallpaperEffect` | `"off"`, `"weather"`, `"rain"`, `"snow"`, `"mist"`, `"smoke"`, `"motes"`, `"aurora"` | `"off"` | Something that moves over the wallpaper, between its layers. Like the weather shows rain, snow or mist when it is so outside (needs a weather location). Smoke rises only where you move the pointer and costs nothing while you do not. In the wallpaper picker, x sets it for one wallpaper. It stops under windows, on the lock screen, while you are away and with Reduce motion. |
| `effectAmount` | 0.05 to 1 | `0.5` | How much rain, snow, mist or light there is. |
| `effectLayer` | `"depth"`, `"front"`, `"subject"`, `"near"`, `"middle"`, `"far"` | `"depth"` | Where the effect is in the depth of the wallpaper. Through the picture spreads it out: some in front, some behind what is near, the rest behind what is far. |
| `effectPointer` | bool | `true` | The pointer clears a way through mist, pushes snow and motes aside and stirs the rain. |
| `effectScreens` | `"main"`, `"all"`, `"others"` | `"all"` | Where the effect shows. Over more than one display it is one weather: what leaves one comes in on the next. Displays with another picture have it in front only. |
| `parallax` | 0 to 10 | `0` | How far widgets, the big clock, the graph and the effect lean away from the pointer, less the deeper they are in the picture. 0 turns it off. On battery it follows Effect on battery. |
| `effectFollows` | `"music"`, `"load"`, `"nothing"` | `"music"` | What makes the effect stronger: the music that plays, how busy the CPU and GPUs are, or nothing. |
| `effectRate` | 0 to 60 | `30` | How often the effect moves. More is smoother and costs more power. 0 turns it off. |
| `effectRateBattery` | 0 to 60 | `0` | The same while a laptop runs on its battery. 0 turns the effect off there. |
| `accentLift` | 0.35 to 0.85 | `0.55` | Lowest lightness for an accent taken from a dark wallpaper. Higher is paler. In light mode, it caps the lightness instead. |
| `accentStrength` | 0.4 to 2 | `1.1` | How strong the accent is compared with the wallpaper color. 100 % keeps it unchanged. |
| `deepClock` | bool | `true` | Shows a big clock behind the wallpaper's subject when the image has a clear one. Needs subject maps (scripts/wallmap). |
| `clockSize` | 0.08 to 0.5 | `0.24` | Height of the clock digits relative to the screen. Shrinks when the image leaves less room. |
| `clockCover` | 0.05 to 0.6 | `0.35` | How much of the digits can go behind the subject when the shell places the clock. |
| `clockWeight` | 100 to 900 | `700` | How bold the big clock is, as far as its font has weights. |
| `clockOutline` | -12 to 20 | `0` | Moves the outline of the wallpaper's subject out (above 0) or in. In Edit widgets, [ and ] set it for one wallpaper. For an outline of your own, put a black and white picture in masks/ next to the wallpaper, with the wallpaper's name and .png. |
| `subjectFeather` | 0 to 24 | `0` | How far the edge of the wallpaper's subject fades over what is behind it. 0 is a sharp edge. The lines of line art stay sharp. |
| `subjectStyle` | `"solid"`, `"lines"` | `"solid"` | For a drawing of lines on one color: whether its whole body covers the clock, or only its lines, so the clock shines through. |
| `clockSpacing` | -0.2 to 0.2 | `-0.02` | Space between the clock digits, relative to font size. Below 0 moves them closer. |
| `fontClock` | text | `"0xProto"` | Font for the big clock. 0xProto (bold), Geist and Geist Mono come with the shell; any installed font works too. Leave empty to use the text font. |
| `clockAccent` | bool | `true` | Shows the clock's colon in the accent color. |
| `clockOpacity` | 0.1 to 1 | `1` | How solid the big clock is. |
| `clockShadow` | 0 to 1 | `0.35` | The soft shadow under the big clock. 0 turns it off. |
| `widgetOpacity` | 0 to 1 | `0` | Opacity of the background behind desktop widgets. 0 puts text right on the wallpaper. |
| `clockDate` | `"clock"`, `"place"` | `"clock"` | Where the date appears when the big clock is on: below its digits, or in its own widget spot. |
| `shortcutSize` | 24 to 96 | `44` | Size of the icons of the desktop shortcuts. |
| `shortcutColumns` | 1 to 20 | `6` | How many desktop shortcuts stand beside each other. 1 makes a column. |
| `widgetStyle` | `"gauges"`, `"lines"` | `"gauges"` | How the system and storage widgets show their values: large gauges side by side, or a small table with graphs. |
| `songPlace` | `"clock"`, `"place"` | `"clock"` | Where the current song appears when the big clock is on: below its date, or in its own widget spot. |
| `songCover` | bool | `false` | Shows the album cover in the music widget. |
| `songBars` | bool | `true` | Shows bars that move with the music in the music widget. |
| `widgetGrid` | 1 to 48 | `12` | Grid step for moving widgets. |
| `widgetDepth` | `"front"`, `"auto"`, `"seek"` | `"front"` | Where widgets are in the depth of the wallpaper, unless one has its own layer (Edit widgets, b). By place: behind the layer that covers a little of it there. Move to an edge: a widget also goes to the nearest place where a layer covers a little of it. |
| `widgetCover` | 0.05 to 0.4 | `0.2` | How much of a widget the wallpaper may cover. A clock may lose more than this, a row of numbers less. |
| `loadLayer` | `"off"`, `"depth"`, `"behind"`, `"near"`, `"middle"`, `"far"`, `"front"` | `"off"` | Shows system load from the last 80 seconds as a line across the wallpaper. Behind the subject puts the filled area behind the subject and the line in front. One layer each shows three landscapes: CPU behind what is near in the picture, GPU behind the middle and memory behind what is far. |
| `loadSource` | `"busiest"`, `"processor"` | `"busiest"` | What the graph tracks: the busiest of the CPU and GPUs at each moment, or only the CPU. |
| `loadShape` | `"line"`, `"bars"` | `"line"` | A rounded landscape, or a bar for each reading. |
| `loadScreens` | `"main"`, `"all"`, `"others"`, `"across"` | `"main"` | Where the graph shows. One across all goes from the left edge of the desktop to the right one. |
| `loadGlide` | bool | `true` | A new reading slides in instead of jumping. Rests on battery when Effect on battery is 0. |
| `loadNames` | bool | `true` | CPU, GPU and Memory at the start of their landscapes. |
| `loadHeight` | 0.05 to 1 | `0.35` | Height of the graph at 100 %, relative to the screen. |
| `loadBase` | 0 to 0.9 | `0.3` | Height of the graph's 0 % line above the bottom of the screen. With one layer each, a landscape starts at the edge of its own layer instead. |
| `loadOpacity` | 0 to 1 | `0.5` | Opacity of the area under the line. 0 shows only the line. |
| `loadStroke` | 0 to 8 | `2` | Thickness of the graph line. 0 shows only the area. |
| `rowHeight` | 24 to 52 | `30` | Row height in all panels. Lower is more compact. |
| `pickerSlant` | 0 to 15 | `10` | How steep the cuts between images in the wallpaper picker are. 0 is straight. |
| `chosenSlant` | 0 to 15 | `5` | Slant of the selected wallpaper and launcher tiles. 0 is straight. |
| `pieceGap` | 0 to 40 | `8` | Space between tiles in the wallpaper picker and launcher. The desktop shows through. |
| `pieceRadius` | 0 to 40 | `14` | How round tile corners are. 0 is square. |
| `motionSpeed` | 0.25 to 4 | `1` | Animation speed. 200 % is twice as fast. |
| `colorTint` | 0 to 2.5 | `1` | How much the wallpaper color tints bar and panel backgrounds. 0 is gray. |
| `groundLight` | -0.08 to 0.15 | `0` | Makes backgrounds lighter in dark mode or darker in light mode. Below 0 does the opposite. |
| `spotifyTheme` | text | `""` | The Spicetify theme that gets the colors of the wallpaper, by the name of its folder in ~/.config/spicetify/Themes. Its color.ini is written anew. Leave empty for none. |
| `vesktopTheme` | text | `""` | The folder in ~/.config/vesktop/themes that gets the colors of the wallpaper. It needs a theme.css made from the theme Midnight; turn on midnight.css in Vesktop, which is written anew and loads both. Leave empty for none. |
| `colorRed` | text | `""` | Color for errors and recording, as #rrggbb. Leave empty for the default. |
| `colorYellow` | text | `""` | Color for warnings, as #rrggbb. Leave empty for the default. |
| `colorGreen` | text | `""` | Color for success, as #rrggbb. Leave empty for the default. |
| `pickerSize` | 0.7 to 2 | `1` | Width of the wallpaper picker. |
| `pickerReach` | 1.5 to 7 | `4` | How many wallpapers show above and below the selected one. |
| `pickerGap` | 0 to 400 | `48` | Space between the picker and the right edge of the screen. |
| `wallpaperGlide` | 0 to 4000 | `900` | How long the wallpaper takes to pan and zoom to the crop saved in the picker. 0 is instant. |
| `pickerLean` | bool | `true` | Captions below the selected wallpaper slant with its tile. When off, they stay level. |
| `dockSize` | 32 to 80 | `44` | Size of app icons in the dock. |
| `launcherGlass` | 0 to 1 | `0.4` | Background opacity of the launcher, island, dock, pop-ups, on-screen keyboard and wallpaper picker. It follows Opacity until you set it. |
| `glassSolid` | 0 to 1 | `0.76` | Background opacity of panels when one window fills the screen (monocle), where the window behind may be white. Never less than Opacity. It follows Opacity until you set it. |
| `launcherBlur` | bool | `true` | Blurs what is behind the launcher. When off, windows stay sharp, so raise launcher opacity. |
| `glassShows` | `"windows"`, `"wallpaper"` | `"windows"` | What the bar, panels, launcher and dock blur: the windows behind them, or only the wallpaper. |
| `glassBlur` | 0 to 10 | `3` | How strongly the bar, panels, launcher and dock blur what's behind them, up to Shale's blur.strength (10 matches it). Needs a Shale with the blur_strength rule; older versions use their own strength. |

## Lock

| Key | Values | Default | What it does |
|---|---|---|---|
| `idleLock` | bool | `true` | Locks the session after a period of inactivity. |
| `lockTimeout` | `60`, `120`, `300`, `600`, `900`, `1800` | `300` | How long without input before the session locks. |
| `lockBackdrop` | `"session"`, `"wallpaper"` | `"session"` | What the lock screen shows: your session blurred, or the wallpaper with the big clock behind its subject. |
| `lockPrompt` | `"ring"`, `"dashes"` | `"ring"` | How typing shows on the lock screen. Ring lights an arc for each key and hides the password length, with ~/.face inside if you have one. Dashes rise as you type. |
| `lockRingSize` | 0.5 to 1.6 | `1` | Size of the password ring. |
| `lockFollow` | bool | `true` | Places the lock screen clock where the desktop clock is, with the password field beside it. When off, both stay centered. |
| `lockParts` | `"date"`, `"weather"`, `"media"`, `"notifications"`, `"battery"`, `"power"` | `["date","weather","media","notifications","battery","power"]` | What the lock screen shows besides the clock and password. Notifications show only as a count, never their content. |
| `lockDim` | 0 to 0.9 | `0.4` | How much the lock screen darkens its background. |
| `lockBlur` | 0.3 to 1 | `0.5` | How blurred your session is behind the lock screen. The minimum is 30 %, so text can't be read. |
| `suspendCommand` | text | `"loginctl suspend"` | The command that puts the computer to sleep. |

## Only in the file

| Key | Values | Default | What it does |
|---|---|---|---|
| `settingsAll` | bool | `false` | Whether the settings show every setting, or the ones most people change and those you changed. The key `.` in the settings switches it. The search always finds all. |
| `dockPinned` | list | `[]` | Apps that stay in the dock, in this order, by the name of their .desktop file without the ending, such as firefox. The list is in Settings, Appearance. In the dock, drag an app to move it, or right-click it to pin or unpin it. |
| `wallpaper` | path | `""` | The current wallpaper. Set by the wallpaper picker. |
| `wallpaperTransition` | object | `{"shader":"outline","duration":2000,"fallback":"colonies","fallbackDuration":1800}` | The transition to a new wallpaper: shader and duration in ms. Outline needs a subject map (scripts/wallmap); fallback is used without one. |
| `wallpaperTransitions` | object | `{}` | A transition per wallpaper file name, for example { "city.jpg": { "shader": "liquid" } }. |
| `wallpaperEffects` | object | `{}` | The effect for each wallpaper, by file name: { effect, amount, layer }, for example { "city.jpg": { "effect": "rain" } }. Set in the wallpaper picker. |
| `wallpaperFrames` | object | `{}` | Where each wallpaper sits on screen, by file name: { x, y, zoom }. Set in the wallpaper picker. |
| `widgets` | list | `[{"item":"clock","screen":"primary","x":60,"y":-48},{"item":"media","screen":"primary","x":60,"y":-228},{"item":"system","screen":"primary","x":-24,"y":-24},{"item":"storage","screen":"primary","x":-408,"y":-24},{"item":"weather","screen":"primary","x":-24,"y":60}]` | The desktop widgets: { item, screen, x, y, layer }. item: clock, system, storage, media, weather, date, calendar or shortcuts. screen: primary or an output name such as DP-2. x and y are pixels from the left and top edge, or from the right and bottom edge when negative. layer: subject, near, middle or far puts it behind that part of the wallpaper, where the picture has it. Arrange them with the desktop menu or `latticectl open widgets`. |
| `shortcuts` | list | `[]` | Shortcuts on the desktop (widget shortcuts): the id of an app such as firefox, a file or folder such as ~/Documents, a link, or > and a command. An entry can be { open, name, icon } with a name and an icon of its own: a file, or a name from the icon theme or from components/icons.js. To add one, right-click the desktop and choose Add shortcut, drop files and links on the desktop, or press ctrl d on an app in the launcher. Right-click a shortcut to rename it, change its icon or remove it. |
| `clockPlaces` | object | `{}` | The big clock for each wallpaper, by file name: { x, y, size, layer, outline, feather, style }. x and y are its middle and size the height of its digits, from 0 to 1 of the screen. layer: auto (behind the subject), near, middle or far (behind that layer in depth, where the picture has it), front or off. outline: how far the subject's outline moves out, in pixels. Set with the desktop menu, Edit widgets. |
| `barBlocks` | list | `[["workspaces"],["switches","network","bluetooth"],["levels","battery"],["notifications","authix","power"]]` | Which parts of the bar share one block when they stand next to each other. Each inner list is a block. Names: workspaces, and those of the right side and the status icons. An empty list gives every icon a piece of its own. |
| `workRepos` | list | `[]` | Repos whose bd ready list the dashboard's Work tab shows. |
| `bar` | object | `{"left":["mark","workspaces","window"],"center":["island"],"right":["privacy","stats","recording","tray","status","notifications","authix","power"]}` | Bar modules per group, in order. Unknown names are skipped; plugin:<name> loads plugins/<name>/Bar.qml. The bar of the main display. Edit in settings › bar. |
| `barScreens` | object | `{"side":{"left":[],"center":["workspaces"],"right":[]}}` | The bar of the other displays: left, center and right as in bar, for one display by the name of its output (DP-2, HDMI-A-1), or as side for all that have no bar of their own. A module that a display does not have still opens there, from the right edge. |
