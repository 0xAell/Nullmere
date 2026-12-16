<!--
Thanks for contributing to Nullmere Online. AGENTS.md has the full daily
checklist; this template covers the parts a reviewer needs to see.
-->

## What changes for the player

<!-- The player, the situation, and the choice this change makes easier or fixes.
     Link the board card (agents/BOARD.md) or issue if there is one. -->

## How it was checked

<!-- Tick what you ran on this revision and note anything skipped and why. -->

- [ ] `make check` (script tests and locked native Rust tests, no server needed)
- [ ] `swift test` (Swift unit tests; on a Mac with Metal the shader is also compiled on the GPU)
- [ ] `realm/check.sh` (full playthrough on a disposable realm, see docs/REALM.md)
- [ ] Other smoke or device checks from docs/DEVELOPING.md#tests-and-checks:
- [ ] `git diff --check` is clean and no private logs, keys or pairing codes are committed

## Handoff

<!-- Tested revision, observed result, remaining risk and one next action
     (agents/README.md#handoff). Update player docs if behaviour changed. -->
