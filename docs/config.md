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
      panelOpacity = 0.7;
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
| `use24Hour` | bool | `true` | Show the clock as 13:05 instead of 1:05 pm. |
| `nightLight` | bool | `false` | Warm the screen colour with wlsunset. |
| `nightLightTemp` | 2500 to 5500 | `3800` | Colour temperature of the night light; lower is warmer. |
| `doNotDisturb` | bool | `false` | Keep notifications in the list without showing them. |
| `weatherUnits` | `"celsius"`, `"fahrenheit"` | `"celsius"` | Units for the weather in the bar, dashboard and desktop widgets. |
| `weatherLocation` | text | `""` | A place name for open-meteo, for example "Berlin". Empty turns weather off. |
| `notesFile` | path | `"~/notes/lattice.md"` | The notes file of the work piece of the dashboard. |
| `terminal` | path | `"~/.config/shale/terminal.sh"` | The command that opens a terminal. |
| `controls` | `"quiet"`, `"night"`, `"awake"`, `"mode"`, `"profile"`, `"keyboard"`, `"dock"`, `"lyrics"`, `"record"`, `"lock"`, `"keys"`, `"settings"` | `["quiet","night","awake","mode","profile","keyboard","dock","lyrics","record","settings"]` | The rows of the switches in the ribbon at the right, in order. The letter of one that is not in the list works too. space turns one on or off, h / l move it. |
| `barStatus` | `"switches"`, `"network"`, `"bluetooth"`, `"levels"`, `"battery"` | `["switches","network","bluetooth","levels","battery"]` | The status icons in the bar, in order. Each opens into its piece of the ribbon at the right; the ribbon has the ones that are not here too. |
| `controlsLevels` | `"volume"`, `"microphone"`, `"brightness"`, `"programs"` | `["volume","microphone","brightness","programs"]` | The sliders of the levels in the controls, in order. |
| `launcherModes` | `"windows"`, `"run"`, `"calc"`, `"symbols"`, `"keys"`, `"clipboard"`, `"shell"` | `["windows","run","calc","symbols","keys","clipboard","shell"]` | The prefix modes of the launcher, in the order of its line. Apps (no prefix) are always on. |
| `dashboardTabs` | `"system"`, `"music"`, `"today"`, `"weather"`, `"storage"`, `"work"` | `["system","music","today","weather","storage","work"]` | The pieces of the dashboard, from left to right; keys 1-9 follow it. At least one. Music shows with a player, weather with a place. |
| `dashboardHeight` | 320 to 800 | `372` | How tall the band of the dashboard is. The text size of the shell scales it too. |
| `dashboardDim` | 0 to 0.9 | `0.5` | How far the rest of the screen steps back while the dashboard is open. 0 leaves it as it is. |
| `captureCard` | 0 to 60 | `8` | How long the card of a finished capture stays in the corner. It waits while the pointer is on it. 0: a notification instead. |
| `captureCorner` | `"bottom-right"`, `"bottom-left"`, `"top-right"`, `"top-left"` | `"bottom-right"` | Where the card of a finished capture shows. |
| `captureKeys` | 0 to 30 | `5` | How long the card of a finished capture has the keyboard, so its lit letters work at once. Any other key gives it back. 0: only while the pointer is on the card. |
| `captureEditor` | `"satty"`, `"gradia"` | `"satty"` | The program that Edit opens a screenshot in. |
| `captureDim` | 0 to 0.95 | `0.8` | How dark the capture tool makes what is not selected. |
| `captureEnter` | `"save"`, `"copy"` | `"save"` | What enter and a double click do with the selection: save a file and copy it, or copy it without a file. The other one has its own key. |
| `captureWords` | 12 to 40 | `19` | How large the words at the selection are. |
| `pinSize` | 0.1 to 1 | `0.35` | The most of the screen a pinned screenshot takes at first. Scroll on it to change it. |
| `screenshotFolder` | path | `""` | The folder for screenshots. Empty: Screenshots in your pictures folder. |
| `recordingFolder` | path | `""` | The folder for recordings. Empty: Recordings in your videos folder. |
| `gifRate` | 5 to 30 | `12` | Frames per second of a recording saved as GIF. |
| `gifWidth` | 200 to 2560 | `900` | The most a recording saved as GIF is wide. |
| `dockSize` | 32 to 80 | `44` | The size of an app in the dock. |
| `weatherEvery` | 10 to 240 | `30` | How often the weather is read. |
| `launcherRows` | 1 to 8 | `3` | How many rows rise above the launcher line. The rest scrolls sideways. |
| `controlsWidth` | 320 to 700 | `440` | How wide the ribbon at the right is: controls, messages, power. |
| `controlsHeight` | 26 to 96 | `34` | How tall a row in the ribbon at the right is. |
| `controlsText` | 10 to 24 | `15` | The one size of all words in the ribbon at the right. The text size of the shell scales it too. |
| `controlsFold` | 28 to 120 | `40` | How tall a folded piece of the ribbon is. The levels get the height that is left. |
| `controlsLevel` | 160 to 1200 | `240` | How tall the levels in the ribbon want to be. On a screen with more room the switches open below them too. |
| `controlsColumn` | 20 to 90 | `30` | How wide the column of a level in the ribbon is. |
| `overviewSize` | 0.3 to 0.8 | `0.62` | How tall the pictures of the workspaces in the overview are, as a part of the screen's height. |
| `overviewDim` | 0 to 1 | `0.6` | How far the screen behind the overview steps back; 0 leaves only the blur. |
| `launcherHeight` | 30 to 96 | `40` | How tall the launcher line at the bottom of the screen is. |
| `launcherGlass` | 0.2 to 1 | `0.4` | How dense the ground of the launcher and of the words in the wallpaper picker is. What is blurred below it shows through the rest. In light mode it is half as thin. |
| `bandGlass` | 0.2 to 1 | `0.56` | How dense the glass is of what the bar opens into (the ribbon, the dashboard, the overview) and of the settings. |
| `glassSolid` | 0.2 to 1 | `0.76` | How dense the glass is where one window fills the screen (monocle): the page below may be white. |
| `launcherBlur` | bool | `true` | Blur what is below the launcher, as below a terminal. Off, the windows stay sharp: then make its glass denser. |
| `launcherText` | 10 to 24 | `15` | The one size of all words in the launcher. The text size of the shell scales it too. |
| `launcherGap` | 0 to 400 | `48` | The space between the launcher line and the bottom of the screen. |
| `sessionHold` | 0 to 3000 | `900` | How long log out, restart and power off are held in the session menu. 0: at once. |

## Appearance

| Key | Values | Default | What it does |
|---|---|---|---|
| `mode` | `"dark"`, `"light"` | `"dark"` | Dark or light. The colours always come from the wallpaper. |
| `radiusPanel` | 8 to 20 | `14` | Panel corners. Bar groups, rows and chips follow it so nested corners stay concentric. Shale's windows use 14. |
| `iconDuotone` | bool | `true` | Draw app icons in two tones of the wallpaper colour, in the launcher, dock, bar, tray and overview. |
| `iconColour` | 0 to 1 | `0.35` | How much of its own colour an app icon keeps in two tones. 0 leaves only the wallpaper's. |
| `keyLabels` | `"quiet"`, `"chips"`, `"alt"` | `"quiet"` | How panels show their keys: a letter lit in the word or at the end of the row, a chip before every row, or nothing until alt is held. The keys always work. |
| `textScale` | 0.8 to 1.4 | `1` | Scales every text size of the shell. |
| `fontSans` | text | `"Recursive"` | The font for words, titles and typed text. Recursive comes with the shell; the settings below shape it for each use. Another font takes what it has of them. |
| `fontMono` | text | `"Recursive"` | The font for keys and code. |
| `fontWordsWeight` | 300 to 1000 | `420` | How bold words are, from 300 to 1000. |
| `fontWordsRound` | 0 to 1 | `0` | How round and casual the letters of words are. |
| `fontWordsSlant` | 0 to 15 | `0` | How far words lean, in degrees. |
| `fontWordsMono` | 0 to 1 | `0.3` | How close words come to letters of one width. 0: each letter its own width, 1: all the same. |
| `fontTitleWeight` | 300 to 1000 | `720` | How bold titles and what is chosen are, from 300 to 1000. |
| `fontTitleRound` | 0 to 1 | `0` | How round and casual the letters of titles and what is chosen are. |
| `fontTitleSlant` | 0 to 15 | `0` | How far titles and what is chosen lean, in degrees. |
| `fontTitleMono` | 0 to 1 | `0.2` | How close titles and what is chosen come to letters of one width. 0: each letter its own width, 1: all the same. |
| `fontTypedWeight` | 300 to 1000 | `560` | How bold what you type is, from 300 to 1000. |
| `fontTypedRound` | 0 to 1 | `0` | How round and casual the letters of what you type are. |
| `fontTypedSlant` | 0 to 15 | `0` | How far what you type leans, in degrees. |
| `fontTypedMono` | 0 to 1 | `0.3` | How close what you type comes to letters of one width. 0: each letter its own width, 1: all the same. |
| `fontKeyWeight` | 300 to 1000 | `640` | How bold keys are, from 300 to 1000. |
| `fontKeyRound` | 0 to 1 | `0` | How round and casual the letters of keys are. |
| `fontKeySlant` | 0 to 15 | `0` | How far keys lean, in degrees. |
| `fontKeyMono` | 0 to 1 | `0.3` | How close keys come to letters of one width. 0: each letter its own width, 1: all the same. |
| `fontCodeWeight` | 300 to 1000 | `400` | How bold code and one-time codes are, from 300 to 1000. |
| `fontCodeRound` | 0 to 1 | `0` | How round and casual the letters of code and one-time codes are. |
| `fontCodeSlant` | 0 to 15 | `0` | How far code and one-time codes lean, in degrees. |
| `fontCodeMono` | 0 to 1 | `1` | How close code and one-time codes come to letters of one width. 0: each letter its own width, 1: all the same. |
| `fontClockRound` | 0 to 1 | `0` | How round and casual the letters of the big clock are. |
| `fontClockSlant` | 0 to 15 | `0` | How far the big clock leans, in degrees. |
| `fontClockMono` | 0 to 1 | `1` | How close the big clock comes to letters of one width. 0: each letter its own width, 1: all the same. |
| `wallpaperDirectory` | path | `"~/Pictures"` | The folder the wallpaper picker shows. |
| `panelOpacity` | 0.3 to 1 | `0.82` | Fill of the panels. 30 % is the least that stays readable over a busy wallpaper. |
| `barOpacity` | 0 to 1 | `0.82` | Fill of the floating bar groups and the island; 0 leaves only the blur. |
| `barStyle` | `"auto"`, `"float"`, `"band"` | `"auto"` | float: separate groups; band: one full-width bar; auto: band while Shale's gapless monocle layout is on. |
| `barSolid` | 0 to 1 | `1` | How solid the bar from side to side is, in monocle and where it hides. 1: nothing shows through. |
| `barHide` | `"monocle"`, `"side"` | `[]` | Where the bar takes no room: it comes over the window while the pointer is at the top edge, and goes again after hideDelay. |
| `reduceMotion` | bool | `false` | Shorten or skip animations. |
| `sideWallpaper` | `"place"`, `"horizon"`, `"facets"`, `"mist"`, `"same"` | `"place"` | What the other screens show. horizon: the wallpaper's edge stretched outwards in low poly; facets: the photo mirrored and breaking into low poly; mist: the edge melting into soft, darker light; same: the whole wallpaper; place: horizon beside the primary, the whole wallpaper above or below it. |
| `wallpaperCrossing` | `"match"`, `"stretch"`, `"shards"`, `"wave"`, `"fade"`, `"together"`, `"separate"` | `"match"` | How a new wallpaper crosses from the primary to the other screens. stretch: its edge pulled outwards; shards: triangles turning over; wave: the front of the primary's transition carries on; fade: a soft fade; together: every screen plays the primary's transition at once; separate: each screen plays its own when its picture is ready; match: the one that suits sideWallpaper. |
| `desktopWidgets` | `"always"`, `"desktop"`, `"off"` | `"always"` | When the desktop widgets show. |
| `dock` | bool | `false` | Auto-hiding dock on the bottom edge: rest the pointer on the edge to show it. |
| `dockApps` | 3 to 16 | `8` | How many of the most launched apps the dock shows. |
| `lyrics` | bool | `false` | The current lyric line in the island. Sends the playing track's name to lrclib.net. |
| `accentLift` | 0.35 to 0.85 | `0.55` | How far a dark wallpaper colour is lifted for the accent: its least lightness. Higher is paler. In light mode the same number lowers a light colour. |
| `accentStrength` | 0.4 to 2 | `1.1` | How strong the accent is against the wallpaper's own colour. 100 % leaves it as it is. |
| `deepClock` | bool | `true` | A big clock behind the subject of the wallpaper, for each picture that has a clear one. Needs the subject maps (scripts/wallmap). |
| `clockSize` | 0.08 to 0.5 | `0.24` | The height of the big clock's digits against the screen. Smaller when a picture leaves less room. |
| `clockCover` | 0.05 to 0.6 | `0.35` | How much of the digits may go behind the subject where the shell looks for a place. |
| `clockWeight` | 100 to 900 | `700` | How bold the big clock is, as far as its font has weights. |
| `clockSpacing` | -0.2 to 0.2 | `-0.05` | Space between the digits of the big clock, against the font size. Below 0 they stand closer. |
| `fontClock` | text | `""` | The font of the big clock. Empty: the font for words. |
| `clockAccent` | bool | `true` | The colon of the big clock in the accent colour. |
| `clockOpacity` | 0.1 to 1 | `1` | How solid the big clock is. |
| `clockShadow` | 0 to 1 | `0.35` | The soft shadow under the big clock. 0 turns it off. |
| `widgetOpacity` | 0 to 1 | `0` | A ground of glass behind the desktop widgets. 0: words straight on the picture. |
| `clockDate` | `"clock"`, `"place"` | `"clock"` | Where the date stands when the big clock is on: below its digits, or where the clock widget is. |
| `widgetGrid` | 1 to 48 | `12` | The steps in which widgets move. |
| `loadLayer` | `"off"`, `"behind"`, `"front"` | `"off"` | How busy the machine was in the last 80 seconds, as a line across the wallpaper on the primary. behind: the area is behind the picture's subject and the line in front of it. |
| `loadSource` | `"busiest"`, `"processor"` | `"busiest"` | What the load graph follows: the busiest of the processor and the graphics cards at each moment, or the processor alone. |
| `loadHeight` | 0.05 to 1 | `0.35` | How far 100 % is above 0 % in the load graph, against the screen. |
| `loadBase` | 0 to 0.9 | `0.3` | Where 0 % of the load graph is, from the bottom of the screen. |
| `loadOpacity` | 0 to 1 | `0.5` | How solid the area of the load graph is. 0 leaves the line. |
| `loadStroke` | 0 to 8 | `2` | The thickness of the load graph's line. 0 leaves the area. |
| `rowHeight` | 24 to 52 | `30` | The height of a row in every panel: lower is denser. |
| `panelScale` | 0.8 to 1.5 | `1` | How wide the panels are against their usual width. |
| `focusWidth` | 1 to 4 | `2` | The thickness of the ring around what has the focus. |
| `pickerSlant` | 0 to 15 | `10` | How steep the cuts between the folded pictures of the wallpaper ribbon are. 0 is straight. |
| `chosenSlant` | 0 to 15 | `5` | How slanted the chosen picture and every piece of the launcher are. 0 is straight. |
| `pieceGap` | 0 to 40 | `8` | The space between the pictures of the wallpaper ribbon and between the pieces of the launcher. The desktop shows in it. |
| `pieceRadius` | 0 to 40 | `14` | How round the corners of those pieces are. 0 is sharp. |
| `motionSpeed` | 0.25 to 4 | `1` | How fast everything moves. 200 % takes half the time. |
| `colourTint` | 0 to 2.5 | `1` | How much of the wallpaper's tone is in the grounds of bar and panels. 0 is grey. |
| `groundLight` | -0.08 to 0.15 | `0` | Makes the grounds lighter (dark mode) or darker (light mode) than usual; below 0 the other way. |
| `colourRed` | text | `""` | The colour for danger and recording, as #rrggbb. Empty: the usual one for the mode. |
| `colourYellow` | text | `""` | The colour for take note, as #rrggbb. Empty: the usual one for the mode. |
| `colourGreen` | text | `""` | The colour for good, as #rrggbb. Empty: the usual one for the mode. |
| `pickerSize` | 0.7 to 2 | `1` | How wide the wallpaper ribbon is. |
| `pickerReach` | 1.5 to 7 | `4` | How many pictures fill the ribbon above and below the open one. |
| `pickerGap` | 0 to 400 | `48` | The space between the wallpaper ribbon and the right edge of the screen. |
| `wallpaperGlide` | 0 to 4000 | `900` | How long the wallpaper takes to move and zoom to the part you saved in the picker. 0: at once. |
| `pickerLean` | bool | `true` | The words below the open picture lean with their piece. Off, they stand level. |
| `glassShows` | `"windows"`, `"wallpaper"` | `"windows"` | What the blur below the bar, the panels, the launcher and the dock shows. The windows are what is really below; the wallpaper shows through them, as below a tiled terminal. |
| `glassBlur` | 0 to 10 | `3` | How soft the windows are below the bar, the panels, the launcher and the dock. It is never more than Shale's own blur.strength, which the terminals have: 10 is as they are. Needs a Shale with the rule blur_strength; an older one uses its own strength. |

## Bar

| Key | Values | Default | What it does |
|---|---|---|---|
| `showStats` | bool | `false` | The stats module: CPU and memory readout. |
| `showBusy` | bool | `true` | The stats module also shows a processor or graphics card over 80% busy, and a drive over 85% full, only while that lasts. |
| `barSize` | 20 to 48 | `26` | The height of the groups in the bar. |
| `barGap` | 0 to 24 | `4` | The space between the bar, the edge of the screen and its groups. |
| `barCut` | 0 to 14 | `2` | How round the corners are where two slices of the bar meet. Small ones keep the gap even; the ends of a row have the roundness of the pieces. |
| `barText` | 10 to 24 | `15` | The one size of all words in the bar. The island has its own (islandText). |
| `barPad` | 4 to 24 | `8` | The space at both sides of a status icon with its figure in the bar. |
| `windowGap` | 0 to 24 | `4` | The outer window gap of Shale (window_gap in its config), so the bar without gaps covers it. |
| `barTitle` | 0.05 to 0.5 | `0.25` | The most of the screen's width the window title takes in the bar. |
| `islandClock` | 10 to 28 | `16` | The time in the island, and the number of a level. |
| `islandText` | 10 to 24 | `15` | The date and all other words in the island. |
| `islandDate` | text | `"ddd d MMM"` | How the date is written, as Qt.formatDate takes it: ddd Wed, d 23, MMM Dec, MM 12, yyyy 2026. Empty: no date. |
| `islandCover` | 0 to 160 | `50` | The slice of the cover beside the clock while there is a song. 0: none; then only latticectl island opens the song. |
| `islandHeight` | 32 to 96 | `48` | How tall a message gets under the pointer. |
| `islandSong` | 80 to 240 | `128` | How tall the open song is, with its cover and controls. |
| `islandArt` | `"always"`, `"playing"`, `"change"` | `"playing"` | When the cover stands beside the clock. The pointer on the island always brings it. |
| `islandNews` | `"network"`, `"bluetooth"`, `"power"`, `"output"`, `"recording"`, `"switches"` | `["network","bluetooth","power","output","recording","switches"]` | What the island tells for a moment when it changes. |
| `newsTime` | 0.5 to 10 | `2.5` | How long the island tells it. |
| `islandGlass` | bool | `true` | Off: at rest the words of the island stand on the wallpaper, with nothing behind them. |
| `islandSide` | `"messages"`, `"weather"`, `"battery"` | `["messages","weather","battery"]` | The first one that has something to say stands there. None: nothing does. |
| `levelTime` | 0.5 to 10 | `1.6` | How long a changed level stays in the island. |
| `trackTime` | 0 to 30 | `4` | How long a new song stays in the island. 0: not at all. |
| `toastTime` | 1 to 30 | `4.5` | How long a notification stays in the island. It stays in the list. |
| `hideDelay` | 0.1 to 5 | `0.6` | How long the dock and the levels at the edge wait after the pointer leaves. |
| `batteryLow` | 5 to 50 | `15` | The charge under which the battery turns red. |
| `diskNote` | 50 to 99 | `85` | From here a drive is yellow and shows in the bar. |
| `diskFull` | 50 to 100 | `95` | From here a drive is red. |
| `heatNote` | 40 to 110 | `80` | From here a temperature is yellow. |
| `heatHigh` | 40 to 115 | `90` | From here a temperature is red. |
| `busyLoad` | 30 to 100 | `80` | A part this busy for 10 seconds shows in the bar. |

## Lock

| Key | Values | Default | What it does |
|---|---|---|---|
| `idleLock` | bool | `true` | Lock the session after a time without input. |
| `lockTimeout` | `60`, `120`, `300`, `600`, `900`, `1800` | `300` | Seconds without input before the session locks. |
| `lockBackdrop` | `"session"`, `"wallpaper"` | `"session"` | What the lock screen shows: session is what was on the screen, out of focus; wallpaper is the sharp picture with the big clock behind its subject. |
| `lockPrompt` | `"ring"`, `"dashes"` | `"ring"` | How the lock screen shows typing, beside the clock: a ring in which each letter lights an arc (with ~/.face in it when there is one), which does not show the length, or dashes that rise. |
| `lockRingSize` | 0.5 to 1.6 | `1` | How large the ring of the login is. |
| `lockFollow` | bool | `true` | The clock of the lock screen stands where it is on the desktop, with the login beside it. Off, they stay in the middle. |
| `lockParts` | `"date"`, `"weather"`, `"media"`, `"notifications"`, `"battery"`, `"power"` | `["date","weather","media","notifications","battery","power"]` | What the lock screen shows besides the clock and the password. Notifications are only counted, never read out. |
| `lockDim` | 0 to 0.9 | `0.4` | How much the lock screen covers its background. |
| `lockBlur` | 0.3 to 1 | `0.5` | How far the session behind the lock is out of focus. Not below 30 %, where text could be read. |
| `suspendCommand` | text | `"loginctl suspend"` | The command that suspends the machine. |

## Only in the file

| Key | Values | Default | What it does |
|---|---|---|---|
| `wallpaper` | path | `""` | The current wallpaper. Set by the wallpaper picker. |
| `wallpaperTransition` | object | `{"shader":"outline","duration":2000,"fallback":"colonies","fallbackDuration":1800}` | The transition to a new wallpaper: shader and duration in ms. Outline needs a subject map (scripts/wallmap); fallback is used without one. |
| `wallpaperTransitions` | object | `{}` | A transition per wallpaper file name, for example { "city.jpg": { "shader": "liquid" } }. |
| `wallpaperFrames` | object | `{}` | Where each wallpaper sits on screen, by file name: { x, y, zoom }. Set in the wallpaper picker. |
| `widgets` | list | `[{"item":"clock","screen":"primary","x":60,"y":-48},{"item":"media","screen":"primary","x":60,"y":-228},{"item":"system","screen":"primary","x":-24,"y":-24},{"item":"storage","screen":"primary","x":-408,"y":-24},{"item":"weather","screen":"primary","x":-24,"y":60}]` | The desktop widgets: { item, screen, x, y }. item: clock, system, storage, media, weather, date or calendar. screen: primary or an output name such as DP-2. x and y are pixels from the left and top edge, or from the right and bottom edge when negative. Arrange them with the desktop menu or `latticectl open widgets`. |
| `clockPlaces` | object | `{}` | The big clock for each wallpaper, by file name: { x, y, size, layer }. x and y are its middle and size the height of its digits, from 0 to 1 of the screen. layer: auto (behind the subject), front or off. Set with the desktop menu, Edit widgets. |
| `workRepos` | list | `[]` | Repos whose bd ready list the work piece of the dashboard shows. |
| `bar` | object | `{"left":["mark","workspaces","window"],"center":["island"],"right":["privacy","stats","recording","tray","authix","status","notifications","power"]}` | Bar modules per group, in order. Unknown names are skipped; plugin:<name> loads plugins/<name>/Bar.qml. The bar of the main display. Edit in settings › bar. |
| `barScreens` | object | `{"side":{"left":["mark","workspaces"],"center":["clock"],"right":[]}}` | The bar of the other displays: left, center and right as in bar, for one display by the name of its output (DP-2, HDMI-A-1), or as side for all that have none of their own. A piece that a display does not have still opens there, out of the right edge. |
