# CLAUDE.md — instructions for coding agents

**sphragis** puts the user's own mark on a Mac: lock picture, menu bar, and an animation between the
two. It is a public, general tool. The author's RD mark is one example in `examples/rd`, never a
default in the code.

## Conventions

- English everywhere in the repository: code, commits, issues, documents.
- Merge commits only. No AI attribution in commits or pull requests.
- A decision gets an ADR in `decisions/`. It stays `proposed` until the owner accepts it.
- The repository stands on its own: do not mention the owner's other projects. Links to
  the author's site are fine.
- No dependency, no network, no permission request, no private API.

## Where things are

| Path | Contents |
|---|---|
| `Sources/sphragis/Config.swift` | The configuration file: every key, range and error message |
| `Sources/sphragis/Mark.swift`, `SVG.swift` | Letters and SVG files to outlines |
| `Sources/sphragis/Motion.swift` | Animations as data, and what they look like at a given time |
| `Sources/sphragis/Geometry.swift` | Every measured position |
| `Sources/sphragis/App.swift`, `MenuBar.swift` | Windows, macOS events, menu bar state |
| `docs/configuration.md` | The user's reference: change it with `Config.swift` |
| `runbooks/` | What to check after a macOS update |

## Before saying it works

`make test` covers parsing, geometry and timing. It cannot see the menu bar, the lock screen or other
displays: look at the screen, or say that you did not.
