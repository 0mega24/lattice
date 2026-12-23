# Progress

- 2026-12-06: v1 from scratch. Theme, config, services, bar, island, container-transform panel host,
  controls, wifi, bluetooth, audio, notifications, session, polkit, launcher (apps, @ > = : ? #),
  keys sheet, edge levels, latticectl. Old config archived (tag `archive-2026-12-06` in ~/.config/quickshell).
- 2026-12-06: HyprQuickFrame capture (capture/, on Shale), wallpaper coverflow (super+alt+w),
  displays panel (super+alt+p, controls → e), launcher alt+digit picks, Artix mark joined to the
  workspaces, status spacing, Shale card fit, lock restyle. Next: authix, settings and overview restyle.
- 2026-12-06: settings window with sections (displays is one), concentric corners and no accent
  edges, lock lattice grid, colonies transition and `make shaders`; outline + colonies are the
  default wallpaper transitions (both 60 fps on an idle machine).
- 2026-12-06: controls toggles as flat key chips; wallpaper shaders crop like the map (outline
  lines up, no squashed wallpapers); dashboard in the panel anatomy with bar gauges; desktop
  widgets under floating windows, outlined text; session keys o r p; notifications by app.
- 2026-12-07: flake + home-manager module, settings schema (data/settings.json), latticectl doctor/setup, panel lists and theme tokens as settings.
- 2026-12-10: two-tone app and tray icons (duotone shader, AppIcon, iconDuotone setting).
- 2026-12-13: spanned wallpaper (wallforge, random style) across all screens in the saved wallpaper's colours; desktop widgets on every screen (a `screen` redeclaration put them all on one).
- 2026-12-20: lock PAM service picked from the system (`lattice`, then system-auth, then `login`), so the lock unlocks on NixOS too.
- 2026-12-21: capture tool: the selection stays until it is taken, cursor option, one selector for region and window; the shell's old region picker removed; latticectl finds the running shell in any store path; satty in the package. Next: a larger design pass with desktop-only parts, after the shell is in a good state.
- 2026-12-22: shell memory is mostly GPU buffers and grows with the pixels of each surface: desktop widgets sit in small surfaces, the extra click catcher is gone, the old wallpaper is let go after a change (three 4K screens: 1225 to 657 MB). No growth over time seen on the laptop; not measured on the workstation. Next: design prototypes, typed Nix options.
- 2026-12-22: every setting is a typed home-manager option (decision 0004); `mutableSettings = false` fixes them. A home-manager switch now reloads the running shell, and the lock reads the same layers. Design board with a clickable prototype made; next: the redesign in the real shell, after the user picks.
- 2026-12-22: the redesign from the design board is in: events and one clock (PR 21), system readout by real parts (22, 24), slanted wallpaper picker and quiet key labels (23), wallpaper changes that cross all screens (25). Checked headless, with a replay of the workstation's parts and its three-screen layout; not on the workstation itself (NVIDIA readings, real monitors) and not across a real sleep. Shale's `monitor_geometry` event needs a new Shale build and login. Next: the user's look at it on both machines, then the question of a compiled helper.
- 2026-12-22: after the first look at the redesign: the broken wallpaper and launcher came from a reload in the middle of a pull; a clone now reloads once per checkout. A panel that opens while another closes stays (all launcher actions that open a panel had failed). The bar keeps every item in place between float and band (measured).
- 2026-12-22: the desktop readout has no ground behind it (a blur rule turned it into a dark shape) and shows one horizontal bar per physical drive. Next: widgets on any screen, wallpaper layers, picker at the right, lock and session from the board, a leaner capture tool, the Rust helper (bd).
- 2026-12-22: the second redesign round is in (PRs 26-39): widgets on any screen, the clock and load graph behind the wallpaper's subject, upright picker, lock and session menu from the board, capture bar with card, pins, sound and GIF, 107 settings, and `helper/`: latticectl and all helpers in one Rust program (decision 0007). Checked headless with stand-ins for NetworkManager, logind and PAM. Not checked: the workstation (NVIDIA readings through the Rust helper, three real screens), a real sleep, a real microphone. `scripts/lock-session` can go after every machine had a new login (lattice-cm8). Next: the user's look at it; open questions: text from a capture (tesseract), IBM Plex Sans in the package.
- 2026-12-23: `sleep-lock` ends with its session, and each session has its own (shale-abk6.13): the one of the first login stayed after a logout and kept that session open. Tests run the real program with a bus and a logind of their own.
- 2026-12-23: programs that run as long as the shell end with it (`services/Child.qml`), and before sleep the lock is in its final look before the machine goes down: it slept while the desktop could still be read.
