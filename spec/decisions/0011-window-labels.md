# 0011: The shell draws the keys on the windows

Date: 2026-12-23. Status: accepted.

## Context
The EasyMotion of Shale put a letter on each window and ran a command on the one that was typed. Its labels lay
under some windows, the windows of a monocle workspace got theirs on one spot, and while it waited it held the
keyboard, so the change to another TTY did not work. The new Shale has none, and draws no letters for a window that
the keys move either: it tells their places in its event stream.

## Decision
- `latticectl labels [ACTION]` replaces `shalec easymotion [ACTION]`. ACTION is a command of Shale without
  `shalec`, with `{}` for the window. No action: `node {} -f`.
- The IPC function is `labels(action)`, one string that is split at spaces. A second call closes the labels.
- The labels are a layer-shell surface on the overlay layer of every display. The windows, and which of them is in
  front, come from the event stream (`stack` of a monitor).
- The action goes to Shale as arguments over the stream. No shell reads it.
- The keys of a move (`shalec node --chord`) come from the record `move`. Shale keeps the keyboard and the preview;
  ours only draws, so nothing of it is in the IPC.

## Consequences
- A command with a space inside an argument does not work. No command of Shale that takes a window needs one.
- Without the shell a move with the keys still works, but shows no letters.
