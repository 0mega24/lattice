# 0003: The lock screen is also the login screen

Date: 2026-12-22. Status: proposed.

## Context
A second login theme would be a second thing to keep in step with the wallpaper colours.

## Decision
`greeter.qml` (until 2026-12-24 `lock/greeter.qml`, decision 0009) is the entry. It shows `LockSurface` as layer
surfaces (no session lock) and checks the password through `Quickshell.Services.Greetd`
(`GreeterContext.qml`). The host's compositor, user, session command and fallback are the host's
job; the contract is in the header of `greeter.qml`.

It reads `$XDG_CONFIG_HOME/lattice/config.toml`, `$XDG_STATE_HOME/lattice/state.json` and
`$HOME/.face`, as the lock does. The host points these at copies the greeter user can read.

## Consequences
- `LockSurface` has two more properties (`greeter`, `prompt`). The lock does not set them.
- A host must not use the greeter without a fallback: a QML load error leaves no prompt.
