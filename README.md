<p align="center">
  <img src="Packaging/AppIcon.png" width="96" height="96" alt="A full moon reflected in a black lake">
</p>

<h1 align="center">Nullmere Online</h1>

<p align="center">
  <b>A persistent strategy game for Mac, set on the shores of a dead lake.</b><br>
  <a href="https://github.com/0xAell/Nullmere/releases/tag/trailer">Watch the trailer</a> ·
  <a href="#build-and-run">Run a local world</a> ·
  <a href="docs/PLAYING.md">Player guide</a> ·
  <a href="docs/REALM.md">Inside the realm</a>
</p>

<p align="center">
  <a href="https://github.com/0xAell/Nullmere/releases/tag/trailer"><img src="docs/images/seat-at-night.jpg" width="900" alt="A walled keep with lit windows, its town and fields by moonlight"></a>
</p>

Found a city on the outer shore. Six passes cross the ridge into the rich
country near the lake. A convoy can bring your allies the last stone they
need for a Moonspire, but sending it leaves less for your own walls. The
same world keeps moving after you close the lid.

**In development.** Play today by running a local SpacetimeDB realm.
The public server and signed Mac release are still on the
[launch checklist](docs/GO-LIVE.md). The [iPhone companion](docs/DEVELOPING.md#the-phone)
connects to the same world with a code from your Mac.

## Build and run

Use an Apple silicon Mac with macOS 26+, full Xcode 26+ selected, and
Apple Intelligence enabled with its model downloaded. Install
[Rust via rustup](https://rustup.rs/) and the
[SpacetimeDB CLI](https://spacetimedb.com/install). See [realm setup](docs/REALM.md#raising-the-realm)
for tool versions and troubleshooting.

```sh
git clone --depth 1 https://github.com/0xAell/Nullmere.git
cd Nullmere
rustup target add wasm32-unknown-unknown
make dev
```

Choose **Play**, enter a name and select **Found your city**. Start with
**House → Buildings → Keep**. Press **⌘K** to find an action, or follow
[the first four tasks](docs/PLAYING.md#your-first-four-tasks).

Run `make dev` again to resume the same world. New local worlds run at
60× speed for testing. Use `PACE=1 make dev` on the first launch for normal
time. `make doctor` checks the tools without starting a server.

## From the running game

<p align="center">
  <a href="https://github.com/0xAell/Nullmere/blob/f128016acbd86a5c47d026a5fe80dd1865b4942e/1235/rebuilt-world.png"><img src="https://raw.githubusercontent.com/0xAell/Nullmere/f128016acbd86a5c47d026a5fe80dd1865b4942e/1235/rebuilt-world.png" width="900" alt="Mac gameplay with the map, a new city, nearby players and the current task"></a>
</p>

[Mac run 1235](https://github.com/0xAell/Nullmere/actions/runs/49414955656)
opened the launcher, joined a local realm with twelve other players and
captured the [city](https://github.com/0xAell/Nullmere/blob/f128016acbd86a5c47d026a5fe80dd1865b4942e/1235/rebuilt-city.png),
[a barrow](https://github.com/0xAell/Nullmere/blob/f128016acbd86a5c47d026a5fe80dd1865b4942e/1235/rebuilt-barrow.png)
and [rankings](https://github.com/0xAell/Nullmere/blob/f128016acbd86a5c47d026a5fe80dd1865b4942e/1235/rebuilt-rankings.png).
The [companion](https://github.com/0xAell/Nullmere/blob/f128016acbd86a5c47d026a5fe80dd1865b4942e/1235/companion-home.png)
ran in the iOS Simulator. These are test captures from a specific build.

## How it works

| Follow a question | Start here |
| --- | --- |
| What happens if two alliances make peace while an army is on the road? | [Rust rules](realm/src/rules/) and [arrival tests](realm/tests/pacts.rs) |
| How does a city come back after the network drops? | [WebSocket watch](Sources/NullmereRealm/RealmWatch.swift), [subscription tests](Tests/NullmereRealmTests/SubscriptionMirrorTests.swift) and [live session](Sources/NullmereLiveStage/LiveSession.swift) |
| How does the game draw a whole continent? | [The visible map](Sources/NullmereLiveStage/LiveWindow.swift), [Metal renderer](Sources/NullmereKit/World/WorldRenderer.swift) and [frame budgets](perf/baseline.json) |
| How do commanders know what happened? | [On-device counsel](docs/COUNSEL.md) and [the tools it can use](Sources/NullmereKit/Live/LiveCounselSession.swift) |
| Where do the music and cinematics come from? | [Orchestral synthesis](Sources/NullmereSound/), [shot staging](Sources/NullmereTrailer/) and the [trailer build](docs/DEVELOPING.md#the-trailer) |

<p align="center">
  <img src="docs/images/battle.jpg" width="49%" alt="Riders charge between spears and bows at night">
  <img src="docs/images/eaten-moon.jpg" width="49%" alt="An eclipsed moon reflected whole in the still lake">
</p>

## Contributing

For the next playable change, open the [development board](agents/BOARD.md).
The [daily checklist](AGENTS.md) works with any coding agent or a human
contributor. Run `make today` to pick a task for your tools and see its
acceptance tests. The [quality targets](agents/README.md) explain what
still needs a real device, a live realm or a group of players.

`make check` runs the Rust rules and script tests without a server or
Xcode. `swift test` covers the Swift packages. For a full playthrough
against a disposable database, run `realm/check.sh` after
[setting up the realm](docs/REALM.md). The
[1,000-player simulation](realm/tests/scale.rs) and the
[100-player HTTP load test](realm/load.py) exercise different limits.

[Development guide](docs/DEVELOPING.md) · [Design notes](docs/DESIGN.md) ·
[Realm CI](https://github.com/0xAell/Nullmere/actions/workflows/realm-check.yml) ·
[Mac CI](https://github.com/0xAell/Nullmere/actions/workflows/ci.yml) ·
[Project site](https://nullmere.online)

The [Stillwater Chrome extension](extensions/chrome-adblocker/) is a
separate project in this repository. It has its own installation guide.

## License

- Nullmere Online, its code, art, sound and documentation alike, is licensed
  under the [GNU Affero General Public License, version 3 only](LICENSE)
  (AGPL-3.0-only). Whoever runs a modified realm or client for others over a
  network must offer them its source.
- The score's instruments, and the horn, the clarinet, the bells, the harp,
  the drums, the anvil, the wood, the gong, the tambourine, the cabasa, the
  steel, the slapstick, the brick, the rubbed drum, the bowed cymbal and the
  plucked double bass many cues are sounded on, are notes and sounds of the
  [VS Chamber Orchestra: Community Edition](https://github.com/sgossner/VSCO-2-CE),
  recorded by Sam Gossner and Simon Dalzell and given to the public domain
  (CC0 1.0); as `Art/sound/make.py` makes them into the game they are under
  the AGPL with the rest of it.
- The names Nullmere Online and Nullmere identify the official project.
  Neither licence grants rights to them.
