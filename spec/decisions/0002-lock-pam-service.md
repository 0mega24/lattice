# 0002: The lock picks its PAM service from the system

Date: 2026-12-20. Status: proposed.

## Context
The lock (`lock/`, a separate Quickshell process) checked passwords with its own PAM file,
`lock/pam/quickshell`, which includes `/etc/pam.d/system-auth`. Arch has that file. NixOS generates
`/etc/pam.d` and has no `system-auth`, so on NixOS PAM refused every password and a locked session
could not be unlocked. A home-manager module cannot write `/etc/pam.d`; only the system config can.

## Decision
`scripts/lock-session` picks the service (`pam_service`) and passes it to the lock in
`QS_LOCK_PAM_SERVICE` and `QS_LOCK_PAM_DIR`. The first that applies:

1. `/etc/pam.d/lattice`, a service of the system. On NixOS: `security.pam.services.lattice = {};`.
2. `lock/pam/quickshell` when `/etc/pam.d/system-auth` exists (Arch: the same file as before).
3. The system `login` service in `/etc/pam.d` (NixOS without the line above, other distros without
   `system-auth`). This is also Quickshell's own default.

When the variables are not set (the lock started without `lock-session`), the lock uses
`lock/pam/quickshell` as before. `latticectl doctor` prints the service the lock will use.

## Consequences
- Arch: no change unless someone adds `/etc/pam.d/lattice`.
- NixOS: the lock works with no system change (through `login`). The `lattice` service is the clean
  setup: its own stack, which the system config can change (fingerprint, U2F) without touching `login`.
