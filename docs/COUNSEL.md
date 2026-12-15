# Check commander counsel on a Mac

Use an Apple silicon Mac with macOS 26 or later, Xcode 26 or later and
Apple Intelligence enabled. Wait for the on-device model to finish preparing.
From the repository root, run

```sh
scripts/check-counsel.sh
```

The check asks Corwen for the name of Ada's alliance. It uses the game's
`LiveCounselSession`, Apple's default model and the usual tools. The realm
is an in-memory fixture with a fixed clock. No account, saved game or
realm connection is needed.

The name is absent from the question and opening briefing. A pass requires
the model to look at the alliance and answer with **Keepers of the Mere**.
Any warning, proposed deed, command sent to the realm or wait longer than
90 seconds for an answer fails the check. The wording can vary between runs.

See `build/counsel.log` for the latest run, including the question, tool
lookups and answer when available. The log stays local and can contain
build paths. If the model is unavailable the test fails with the reason
macOS gives. If SwiftPM skips the test or finds no match, the script fails too.

Ordinary `swift test` runs use stand-ins for generation and skip this hardware
check. Those tests cover failed replies, refreshed tool data, proposals and
warnings about unsupported numbers. Only the explicit check exercises
on-device generation.
