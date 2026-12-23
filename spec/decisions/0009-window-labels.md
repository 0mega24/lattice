# 0009: The shell draws the window labels

Date: 2026-12-23. Status: accepted.

## Context
The EasyMotion of Shale puts a letter on each window and runs a command on the one that is typed. Its labels lie
under some windows, the windows of a monocle section get theirs on one spot, and while it waits it holds
the keyboard, so the change to another TTY does not work.

## Decision
- `latticectl labels [ACTION]` replaces `shalec easymotion [ACTION]`. ACTION is the same: a command of Shale
  without `shalec`, with `{}` for the window. No action: `node {} -f`. A bind needs only its first word changed.
- The IPC function is `labels(action)`, one string that is split at spaces. A second call closes the labels.
- The labels are a layer-shell surface on the overlay layer of every screen. The windows, and which of them is in
  front, come from the event stream (`stack` of a screen).
- The action goes to Shale as arguments over the stream. No shell reads it.

## Consequences
- A command with a space inside an argument does not work. No command of Shale that takes a window needs one.
- `easymotion` can leave Shale when no bind uses it.
