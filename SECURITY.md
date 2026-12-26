# Security policy

This page explains which security problems in Lattice this policy covers, and how to report one privately.

## Supported versions

Lattice has no release yet, so only the current `main` branch receives security fixes. After the first release, only
the latest release will.

## Report a vulnerability

Do not open a public issue for a security problem. Report it privately with GitHub private vulnerability reporting:
open the **Security** tab of the repository and click **Report a vulnerability**.

Include:

- The commit of Lattice, and the output of `shale --version` and `qs --version`.
- Your distribution.
- The steps to reproduce the problem.
- The impact.
- A log, if you have one (`qs -p <folder of Lattice> log`). Remove private content from it first.

The maintainer replies after reading the report.

## Scope

In scope:

- Getting past the lock screen or the login screen, including when the lock crashes or a display is plugged in.
- The lock screen or the login screen showing private content. Notification text is never meant to show there, only
  the number of notifications.
- Passwords or one-time codes that leak to logs, to files or to other users.
- Files or sockets that another user can read or write.
- Text from outside, such as notifications, window titles, song names, calendars, weather, the clipboard or file names,
  that runs a command or reads a file.

Out of scope:

- Problems in Quickshell, Qt, PAM, greetd or Shale. Report them to that project, and tell us too if Lattice is
  affected. Shale has its own [security policy](https://github.com/0mega24/shale/blob/main/SECURITY.md).
- Plugins. They run as shell code, so install only plugins you trust.
- An attacker who already runs code as the same user as Lattice.
