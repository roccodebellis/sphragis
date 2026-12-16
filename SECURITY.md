# Security

## Reporting a vulnerability

Please report it privately with a
[security advisory](https://github.com/roccodebellis/sphragis/security/advisories/new), not in a
public issue. Only the latest version on `main` is supported.

## What the program can and cannot do

- It asks for no permission. It does not read the keyboard, the screen, the clipboard or the network,
  and it opens only its configuration and the font or SVG named there.
- It reads the position of the windows on the screen, which macOS allows to every program, to know
  whether the menu bar is visible and whether the Apple menu is open. It never sees their contents.
- It does not replace or change the lock screen. macOS draws that above every other window.
- It runs as your user, without administrator rights, from
  `~/Library/Application Support/Sphragis`, started by a file in `~/Library/LaunchAgents`.

## Known limits

- The program is signed on your Mac, not with an Apple certificate. It is built from this source at
  install time, with the hardened runtime on.
- Software already running as your user could replace the program. Such software could also add its own
  login item, so this gives it nothing new.
- Any local program can send the message that starts the unlock animation. That animation has no
  background, lasts two seconds at most and lets every click through. While it lasts, the mark itself
  hides what is under it: keep it small.
- The configuration, the font and the SVG are trusted to be yours. Size limits catch mistakes, not a
  hostile font: those are read by macOS itself, as when you open them in any other program.
