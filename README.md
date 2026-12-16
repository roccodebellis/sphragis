# sphragis

[![CI](https://github.com/roccodebellis/sphragis/actions/workflows/ci.yml/badge.svg)](https://github.com/roccodebellis/sphragis/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![Platform: macOS 14+](https://img.shields.io/badge/platform-macOS%2014%2B-lightgrey)
[![Decisions](https://img.shields.io/badge/decisions-ADR-6366f1)](./decisions/README.md)

Put your own mark on your Mac: on the lock screen, in the menu bar where the Apple logo is, and
in a short animation that links the two when you log in or unlock.

![A mark is traced, fills up like a loading bar and moves to the corner of the menu bar](assets/rd-login.gif)

*Sphragis* (σφραγίς) is the Greek word for a personal seal and for the print it leaves.

- **Your mark.** Letters or symbols in any font, a font file, or an SVG.
- **Your animation.** Every phase has its own start and end. Or pick a preset.
- **Nothing is patched.** It draws small windows on top of macOS. System Integrity Protection,
  FileVault and the lock screen stay as they are, and the real Apple menu still opens.
- **No permissions, no network, no dependencies.** One small Swift program.

The same program with another configuration, [`examples/initials`](./examples/initials/config.json):

![The letters M&K in gold on blue fill up and move to the menu bar](assets/initials-login.gif)

## Install

You need macOS 14 or later and Xcode 16 or later, or its Command Line Tools
(`xcode-select --install`).

```sh
git clone https://github.com/roccodebellis/sphragis.git
cd sphragis
make install
```

It installs for your user only, without `sudo`, and starts at every login. Without any
configuration the mark is your initials.

The lock screen shows your wallpaper, so the last step is yours. Make the picture, then choose it
in **System Settings > Wallpaper**:

```sh
"$HOME/Library/Application Support/Sphragis/sphragis" wallpaper ~/Pictures/sphragis.png
```

`make uninstall` stops it and moves its files to the Trash.

## Make it yours

Edit `~/.config/sphragis/config.json`, then run `make restart`:

```json
{
  "mark": { "text": "M&K", "font": "Didot-Bold" },
  "colors": { "mark": "#f2c14e", "background": "#14213d", "desktop": "#14213d" },
  "login": {
    "seconds": 1.9,
    "draw": [0, 0.7],
    "fill": [0.55, 1.15],
    "fillFrom": "left",
    "travel": [1.3, 1.9],
    "reveal": [1.45, 1.85]
  },
  "unlock": "fly"
}
```

[docs/configuration.md](./docs/configuration.md) explains every setting. A mistake in the file is
reported by name:

```console
$ sphragis check
sphragis: login: "spin" is not one of draw, fade, fill, fly, none
```

`sphragis preview login` plays an animation without logging out
([how to call it by that name](./docs/configuration.md#trying-things-out)). The author's own setup is in
[`examples/rd`](./examples/rd/config.json).

## How it works

macOS has no setting for any of this, so three kinds of window do it:

1. **The desktop.** The lock screen always shows the desktop wallpaper. So the wallpaper is the
   lock picture, and a plain window hides it on the desktop, under your icons.
2. **The menu bar.** A patch 19 points wide sits one level above the menu bar and below its menus.
   It ignores the mouse, so a click opens the real Apple menu.
3. **The animation.** It starts where the lock picture shows the mark. At login it covers the
   desktop until it ends, and a click skips it. After an unlock there is no background: only the
   mark crosses the screen, and clicks go through.

## What it cannot do

- **The Apple logo and the progress bar at power-on stay.** They are drawn before macOS starts, by
  software whose signature the Mac checks. See
  [Apple's description of the boot process](https://support.apple.com/guide/security/secac71d5623/web).
- **It has to keep running.** Changing the logo in the system files would mean turning off macOS
  protections, and every update would undo it. The reasons are in
  [ADR 0001](./decisions/0001-draw-over-macos.md). While nothing happens it uses no CPU; on the
  author's Mac it takes about 10 MB of memory.
- **It relies on measures and signals that Apple does not document**, such as the position of the
  logo and the message macOS sends on unlock. A macOS update can move or remove them. If a signal
  disappears, the animation does not play and nothing else breaks.
- **Dark colours work best.** macOS picks the colour of the menu titles from the wallpaper, so keep
  `background` and `desktop` close in brightness.
- **Where the menu bar hides by itself, the Apple logo stays.** The mark is drawn only where the
  menu bar is always visible.

Tested on one MacBook Pro with macOS 27.2. External displays, fast user switching and other macOS
versions are handled in the code and have not been tried yet:
[reports are welcome](https://github.com/roccodebellis/sphragis/issues).

## How it started

With a wallpaper. A Mac set to plain black still showed the sea on its lock screen. The colour
"Black" in System Settings is not a picture, so macOS fell back to its default one.

A black picture fixed it. Then came a picture made only for the lock screen, with a whole
composition on it, and then the same picture with everything removed except two letters. They
sat in the middle of a black screen, where the Apple logo sits when a Mac starts. From there it
was a short step to wanting them in the menu bar too, and to make them travel from one place to
the other.

## Author

Made by [Rocco Debellis](https://roccodebellis.com).

## License

The code is under the [MIT License](LICENSE). The RD mark in `examples/rd` and `assets/` is the
author's personal mark and is not covered by it: please use your own. Its letters are drawn from
[Big Shoulders Display](https://github.com/xotypeco/big_shoulders), under the SIL Open Font
License.

This project is not affiliated with Apple. Apple, Mac and macOS are trademarks of Apple Inc.
