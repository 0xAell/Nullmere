# The realm

Each database is one persistent world. The Mac and iPhone talk directly
to the same [SpacetimeDB](https://spacetimedb.com/) module. It runs the
game rules and owns the clock. A local server is enough to play, test
new rules or run a multiplayer playthrough.

[Setup](#raising-the-realm) · [Architecture](#how-it-works) ·
[Checks](#testing-a-change) · [Troubleshooting](#troubleshooting) ·
[Moderation](#keeping-the-peace)

## Raising the realm

Install [Rust using rustup](https://rustup.rs/) and the
[SpacetimeDB CLI](https://spacetimedb.com/install) with its standalone
server. The locked Rust crate and the local integration test use
SpacetimeDB 2.15.0. Use a CLI supporting `--delete-data=never`;
`make doctor` checks for it, and `spacetime version upgrade` updates an
older one.
Use a current stable Rust toolchain, curl and Python 3. The native
launcher also needs [a Mac with full Xcode](../README.md#build-and-run).

From the repository root, run

```sh
rustup target add wasm32-unknown-unknown
make doctor
make dev
```

`make dev` checks the tools, starts SpacetimeDB on `127.0.0.1:3000` if
needed and opens a debug launcher. The first run builds the Rust module
to WebAssembly, publishes it as `nullmere` and sets its pace. The CLI
uses the existing sign-in or requests a local identity from this server.
Keep that identity for future updates. The launcher stores your *player*
identity separately in Keychain.

| Goal | Command |
| --- | --- |
| Start just the server | `scripts/serve-realm.sh` |
| Create or resume the default world, without opening the Mac app | `scripts/serve-realm.sh nullmere` |
| Start a second world at normal speed | `DATABASE=stillwater PACE=1 make dev` |
| Open the existing second world | `DATABASE=stillwater make play` |
| Update the default world's rules without clearing rows | `scripts/serve-realm.sh --update nullmere` |
| Verify that the world responds | `REALM_ADDRESS=http://127.0.0.1:3000/nullmere scripts/go-live-status.sh --expect-realm` |

**Saving progress.** Running setup again reuses the world. Use `--update`
to publish changed Rust code. A schema change that requires deleting data
fails. Back up valuable worlds before a migration. To try a breaking change,
choose a new database name and keep the old world. `--new NAME` refuses a
name already in use. The scripts start the server in the background and
leave it running when you quit the app. Its data lives in SpacetimeDB's
data directory, outside the build products. To control the process in a
terminal, start `spacetime start --listen-addr 127.0.0.1:3000` yourself
first and use Ctrl-C there when finished.

**Clock.** Local setup defaults to 60× for a new world. The pace changes
the duration of future work. A timer already scheduled keeps its deadline,
including the first season created during initialization. Resuming or
updating an existing database leaves its pace intact. To change it as the
owner, run `spacetime call --server http://127.0.0.1:3000 nullmere set_pace 1`.

## How it works

Follow one order through the system.

1. The player issues a command in a [Mac panel](../Sources/NullmereKit/Live/)
   or on the [phone](../Sources/NullmereCompanion/). Both use
   [LiveSession](../Sources/NullmereLiveStage/LiveSession.swift).
2. [LiveClient](../Sources/NullmereLive/LiveClient.swift) calls a reducer.
   The [module](../realm/src/module.rs) resolves the sender's player
   identity. The [rules](../realm/src/rules/) validate the request,
   update rows and schedule work. A building can finish while the client
   is disconnected.
3. Public rows and player-specific views arrive over a WebSocket.
   [The subscription mirror](../Sources/NullmereRealm/SubscriptionMirror.swift)
   applies a transaction as a unit. A malformed update or lost connection
   triggers a fresh snapshot. The last complete world stays on screen.
   A lost reply can mean an order succeeded. Check the result before
   repeating it.
4. [LiveWindow](../Sources/NullmereLiveStage/LiveWindow.swift) stages the
   visible land for the [Metal renderer](../Sources/NullmereKit/World/).
   Staging and command logic can be tested without a GPU.

For a concrete example, read [gathering and recall](../realm/src/rules/march.rs)
beside [the tests](../realm/tests/march.rs). The clock and tables in
[Mem](../realm/src/store.rs) let tests advance time without sleeping.
For changes to the wire format, compare [Rust rows](../realm/src/rows.rs)
with [the client schema](../Sources/NullmereLive/LiveSchema.swift) and
run [the schema checks](../Tests/NullmereLiveTests/LiveSchemaTests.swift).

## Testing a change

Run these from the root. The latter two commands use separate, disposable
database names. They leave the worlds available for inspection.

```sh
make check         # board validation, script tests and locked native Rust tests
realm/check.sh     # 1,000 simulated players, Wasm build, HTTP playthrough
realm/load.sh      # 100 HTTP clients on a running server, 30 seconds by default
```

Run `realm/check.sh` before `realm/load.sh`: the load script expects a
running SpacetimeDB server and the compiled Wasm module at
`realm/target/wasm32-unknown-unknown/release/realm.wasm`. Override the
default load size with `LOAD_PLAYERS` (`100`), `LOAD_SECONDS` (`30`) and
`LOAD_WORKERS` (`16`).

The [simulation](../realm/tests/scale.rs) measures game logic in memory.
The [HTTP test](../realm/load.py) measures latency and throughput against
the real module. It distinguishes refusals such as a busy builder from
failed requests. See `build/realm-load.json` for the latest local report.
For live Swift tests and captures, use [the development guide](DEVELOPING.md#live-client-tests).

## Troubleshooting

- **Missing SwiftUI macros or XCTest.** Check `xcodebuild -version`.
  With Xcode installed in the usual place, try
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer make dev`.
- **Port busy.** Check `build/spacetime.log`. To use another port, start
  your own server with a separate data directory and set
  `SERVER=http://127.0.0.1:3900` when running `make dev`. The local helpers
  accept only HTTP loopback addresses with a port.
- **Missing Wasm standard library.** Check `rustup target list --installed`
  and that `cargo` and `rustc` come from the same rustup toolchain.
- **Another name prompt.** Check the server and database before founding a
  new city. The official HTTPS origin and the documented HTTP loopback
  addresses on port 3000 keep their previous accounts. Other custom builds
  now separate credentials by scheme, host, port and database. Their earlier
  keys lack that information and stay untouched. Keep your prior build
  available until you confirm access. You may need to link your phone again.
  Use a separate debug `NULLMERE_IDENTITY_FILE` for each endpoint and keep
  it out of version control.

## Keeping the peace

Players can [report a message or shut out a player](PLAYING.md#conduct-in-the-realm).
The owner can review the private `complaint` table. Only the owner can
remove a message (`take_away`), bar a player from speaking (`bar_player`)
or dismiss a report (`dismiss_report`). See [the moderation rules](../realm/src/rules/peace.rs)
for what is retained and [the tests](../realm/tests/peace.rs) for examples.

## Going live

[The launch checklist](GO-LIVE.md) covers the separate manual publishing
workflow and release signing. Local setup never publishes to maincloud.
The [old turn-based server](history/turn-based-realm.md) is archived for
reference.
