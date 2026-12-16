# Contributing

Bug reports from other Macs, displays and macOS versions are the most useful contribution: this was
built and tried on one machine.

## Flow

1. Start from an **issue**.
2. Branch from `main` (`feat/…`, `fix/…`, `docs/…`, `chore/…`).
3. Write [conventional commits](https://www.conventionalcommits.org/) in English.
4. Open a pull request with the template filled. CI must be green.
5. Merge commits only: no squash, no rebase merge.

## Working on it

`make setup` installs the tools and enables the git hooks. `make test` runs the tests, `make lint` runs
the repository checks, and `sphragis preview login --config FILE` shows an animation.

What is drawn is a pure function of time (`Motion.swift`), so most changes can be tested without a
screen. What depends on macOS itself is listed in
[the runbook for macOS updates](./runbooks/after-a-macos-update.md).

## Rules

- No dependency, no network, no permission request and no private API without an ADR.
- A window that covers the desktop must go away by itself, and a click must dismiss it.
- A decision is not merged without its ADR in [`decisions/`](./decisions/README.md).
