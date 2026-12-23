# 0006: What the lock screen shows, and how it learns it

Date: 2026-12-22. Status: accepted.

## Context
The lock is its own process with its own config root. It read three JSON files without the schema,
so a setting that nobody had set had no value there. The new look needs more: the clock's place
behind the subject of the wallpaper, the weather, and how many notifications wait.

## Decision
- The lock reads `data/settings.json` and puts the layers together with `config/layers.js`, as the
  shell does. `lock/layers.js`, `lock/frame.js` and `lock/depth.frag.qsb` are links, as
  `lock/icons.js` is.
- The shell writes what the lock shows of the desktop to `desktop` in `state.json`: picture, subject
  map, clock place, weather, notification count. The lock only reads it, and works without it.
- Notifications are a number. Their text never reaches the lock.
- The background is the session out of focus (`lockBackdrop`: `session`). `wallpaper` shows the
  sharp picture with the clock behind its subject, and then nothing of the session is captured.
- After the right password the session comes into focus before the lock ends. A timer ends the lock,
  not the animation. Before sleep the lock starts in its final look, so no sharp frame is left on
  the screen. `sleep-lock` starts it so (`QS_LOCK_INSTANT`), without a snapshot: the plain surface comes
  first, the wallpaper out of focus after it. It calls `lock sleep` until the answer is `locked`: a lock on
  its way in jumps to its final look, and `locked` means that each screen has shown a frame without the
  desktop. It takes nine tenths of the time that logind gives (`InhibitDelayMaxSec`, 5 s) (2026-12-23).
- `lock-session` passes the screen's underscan in `QS_LOCK_INSETS`.

- 2026-12-23: the clock is in front of the blurred session, with the login card beside it, and the rest is placed by
  rules from the wallpaper's clock place (`lock/LockSurface.qml`). The desktop's own clock is taken out of the picture
  (`unclock.frag`), so it is not there twice.
- 2026-12-23: the power menu runs nothing by itself. A chosen act waits in `LockContext.action`, and the next right
  password does it instead of unlocking; the session stays locked. Escape or 30 s without a key drops it. The login
  screen has no such menu.

## Consequences
- Unlocking takes 0.3 s longer (nothing with `reduceMotion`), sleep after locking 0.2 s longer.
- The login screen has no session and no state file: it shows the wallpaper as before.
