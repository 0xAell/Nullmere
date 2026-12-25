# Contributing to Nullmere Online

Thanks for taking an interest in Nullmere Online. This guide covers the
day-to-day workflow for contributors; [AGENTS.md](AGENTS.md) holds the fuller
checklist shared by humans and coding agents.

## Finding something to work on

- Browse the [development board](agents/BOARD.md) or run `make today` from
  the repository root to see an eligible task along with its code locations
  and acceptance checks.
- Read [agents/README.md](agents/README.md) for how task selection, evidence
  and quality targets work.
- For bug reports, use the repository's bug report issue form and include the
  revision, platform and reproduction steps.

## Local setup

An Apple silicon Mac running macOS 26+ with Xcode 26+, Rust (via `rustup`
with the `wasm32-unknown-unknown` target) and the SpacetimeDB CLI is needed
to build and play the Mac client. You can still run the Rust rules and script
checks on Linux without Xcode or a local server.

```sh
make doctor   # check installed tools without starting a server
make dev      # publish or resume a local realm and launch the Mac client
make help     # list every make target with a short description
```

See [docs/DEVELOPING.md](docs/DEVELOPING.md) for Xcode scheme settings,
iPhone companion builds and debug overrides, and [docs/REALM.md](docs/REALM.md)
for SpacetimeDB setup and troubleshooting.

## Checks before opening a pull request

Run the checks that match the files you touched:

- `make check` — validates the development board, scripts, links
  between the docs and locked native Rust tests (no server or Xcode required).
- `swift test` — runs the Swift package unit tests (and compiles Metal
  shaders on a Mac).
- `realm/check.sh` — runs a full playthrough against a disposable local
  SpacetimeDB realm.
- `git diff --check` — confirms there are no whitespace or conflict-marker
  issues.

Additional smoke and UI tests are listed in
[docs/DEVELOPING.md](docs/DEVELOPING.md#tests-and-checks).

## Conventions and pull requests

- Match the whitespace rules in [`.editorconfig`](.editorconfig).
- Keep game rules in `realm/src/rules/` and pair row or reducer changes with
  client updates in `Sources/NullmereLive/` and schema tests.
- Keep pull requests focused on one change, update player documentation in
  [docs/PLAYING.md](docs/PLAYING.md) when player-visible behaviour changes,
  and never commit private logs, signing keys, tokens or pairing codes.
- All contributions are licensed under the
  [GNU Affero General Public License, version 3 only](LICENSE)
  (`AGPL-3.0-only`).
