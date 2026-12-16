# 0001 — Draw over macOS instead of changing it

- **Status**: accepted <!-- proposed | accepted | superseded by NNNN -->
- **Date**: 2026-12-16
- **Author**: Rocco Debellis

## Context

The goal is a personal mark in three places: the lock screen, the menu bar where the Apple logo is,
and an animation at login and unlock. macOS offers no setting for any of them. The lock screen always
shows the desktop wallpaper, and the logo in the menu bar is part of the system.

## Decision

A small program draws its own windows over the desktop and the menu bar and keeps running. It changes
no system file, asks for no permission and uses no private API. Where macOS sends an undocumented
message, for example on unlock, the program treats it as a hint: a missing message only
costs an animation, and a false one only plays the short unlock animation, which has no background.

## Options considered

- **Change the logo in the system files.** No program to keep running. It needs System Integrity
  Protection and the sealed system volume turned off, which also rules out FileVault, and every macOS
  update undoes it. Rejected: it trades the security of the whole Mac for a logo.
- **Change the logo and the progress bar at power-on.** They are drawn before macOS starts, by
  software whose signature the Mac checks. No supported way was found.
- **Swap the wallpaper when the Mac locks.** No window over the desktop. It would show the wrong
  picture for a moment at each lock and unlock, and macOS copies the wallpaper for the password screen
  at power-on at a time of its own. Rejected.
- **Cover the screen while it is locked, then uncover it.** The animation would have no gap. A missed
  unlock message would leave a black screen over a working Mac, and the first click would land on
  something hidden. Built first, then dropped after a review.

## Consequences

- The program must run all the time. It waits for events and does not poll, except while a menu is
  open and for one second after the menu bar may have changed.
- Positions are measured, not asked for. After a macOS update they may need to be measured again: see
  [the runbook](../runbooks/after-a-macos-update.md).
- The animation after an unlock starts when macOS sends its message, so a short gap is possible.
