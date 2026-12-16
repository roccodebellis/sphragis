# Configuration

One JSON file: `~/.config/sphragis/config.json`. Everything in it is optional. `sphragis init` writes
a starter file, `sphragis check` validates it, and `make restart` applies it. File names inside it are
relative to the file itself.

## `mark`

Use letters:

```json
{ "mark": { "text": "AB", "font": "Futura-Bold" } }
```

| Key | Meaning | Default |
|---|---|---|
| `text` | Letters, digits or plain symbols such as `&` or `★`. Colour emoji have no outline and are refused | the initials of your account |
| `font` | The PostScript name of an installed font, as Font Book shows it, or a `.ttf`, `.otf`, `.ttc` or `.woff2` file | the system font, heavy |

Or use a drawing:

```json
{ "mark": { "svg": "logo.svg" } }
```

The SVG may contain only filled `<path>` elements, in groups or not. When you export it, convert text,
shapes and strokes to paths and flatten transforms. Its colours are ignored: the mark has one colour.
The limits are 1 MB, 200 paths and 200 separate outlines.

A mark about as wide as it is tall looks best. In the menu bar a wider one is made smaller, to fit in
20 points.

## `colors`

| Key | Meaning | Default |
|---|---|---|
| `mark` | The mark, everywhere | `#ffffff` |
| `background` | The lock picture, and the login animation | `#000000` |
| `desktop` | The desktop, and the patch over the Apple logo | `#000000` |

After changing `mark`, `background` or `lock`, make the lock picture again with `sphragis wallpaper`
and choose it in System Settings.

## `lock` and `menuBar`

| Key | Meaning | Default |
|---|---|---|
| `lock.height` | Height of the mark on the lock screen, in points, from 10 to 600 | `120` |
| `lock.x`, `lock.y` | Its centre, from the top left corner, from 0 to 1 | `0.5`, `0.565` |
| `menuBar.height` | Height of the mark in the menu bar, in points, from 6 to 20 | `13` |

The default position is between the large clock and your account picture.

## `login` and `unlock`

Either the name of a preset or an animation of your own.

| Preset | What happens |
|---|---|
| `draw` | The outline is traced, the mark fills up and moves to the menu bar. Default for `login` |
| `fill` | The mark fills up and moves to the menu bar |
| `fly` | The mark moves to the menu bar. Default for `unlock` |
| `fade` | The mark appears, then disappears |
| `none` | No animation |

An animation of your own is a duration and a list of phases. Each phase is `[start, end]`, in seconds.
Phases can overlap, and a phase you leave out does not happen.

| Key | Meaning |
|---|---|
| `seconds` | The duration, from 0.1 to 5, or to 2 for `unlock`. Required |
| `draw` | The outline is traced |
| `fill` | The mark fills up. Without it the mark is full from the start, or as soon as the outline is complete |
| `fillFrom` | The edge the filling starts from: `bottom` (default), `top`, `left` or `right` |
| `appear` | The mark fades in |
| `travel` | The mark moves from its place on the lock screen to the menu bar |
| `vanish` | The mark fades out |
| `reveal` | Only for `login`: the background fades and shows the desktop. Without it the desktop is never covered |
| `easing` | `smooth` (default) or `linear` |

`reveal` is refused for `unlock` on purpose: right after an unlock people click at once, and a click
must land on what they see. Only the mark passes over the windows, so keep it small.

With **Reduce Motion** on in the accessibility settings of macOS, no animation plays.

## Trying things out

`make install` puts the program in your Library, outside the command path. For short:

```sh
alias sphragis="$HOME/Library/Application\ Support/Sphragis/sphragis"
```

```sh
sphragis preview login --config my-idea.json     # plays it once on the screen
sphragis frames login my-frames                  # writes it as PNG files, 60 per second
```
