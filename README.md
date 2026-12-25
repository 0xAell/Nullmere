<h1 align="center">
  <a href="https://github.com/0xAell/Nullmere/releases/tag/trailer"><picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/images/eaten-moon.jpg">
    <img src="docs/images/nullmere.gif" width="800" alt="Nullmere Online — the eclipse over the black lake">
  </picture></a>
</h1>

<p align="center">
  <b>Nullmere Online</b> is a persistent strategy game for Mac set on the shores of a dead lake.
</p>
<p align="center">
  <a href="https://github.com/0xAell/Nullmere/releases/download/trailer/nullmere-the-last-stone.mp4"><b>The Last Stone</b> · 0:34 · 33 MB</a> &nbsp;·&nbsp;
  <a href="https://github.com/0xAell/Nullmere/releases/download/trailer/nullmere-trailer.mp4">Full trailer · 1:59 · 293 MB</a> &nbsp;·&nbsp;
  <a href="https://github.com/0xAell/Nullmere/releases/tag/trailer">Films and stills</a>
</p>

Your alliance needs stone to start the next stage of its Moonspire.
A rival army is on the road. Do you contribute to the spire or strengthen
your city walls?

Found a city beyond the ridge. To reach the lake, negotiate passage through
one of six gates or rally your allies to take it. The first alliance to
finish all five stages of its Moonspire wins the [season](docs/PLAYING.md#alliances-and-the-season).
When the season ends, the spires fall. Your city stays.

<p align="center">
  <a href="https://github.com/0xAell/Nullmere/releases/tag/trailer"><picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/images/seat-at-night.jpg">
    <img src="docs/images/town.gif" width="48%" alt="A walled keep by the lake at night">
  </picture></a>
  <a href="https://github.com/0xAell/Nullmere/releases/tag/trailer"><picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/images/battle.jpg">
    <img src="docs/images/battle.gif" width="48%" alt="Riders converge on a moonlit field">
  </picture></a>
  <br>
  <em>Scenes from the in-engine trailer. Both films are MP4 downloads with an original score.</em>
</p>

<p align="center">
  <a href="#build-and-run"><b>Run a local world</b></a> ·
  <a href="docs/PLAYING.md">Player guide</a> ·
  <a href="docs/REALM.md">Inside the realm</a> ·
  <a href="agents/BOARD.md">Development board</a>
</p>

## From the running game

**Playable locally.** The Mac client connects to a SpacetimeDB realm you run.
While the realm runs, builders finish their work and armies march even
after you close the app. A public server and a signed Mac release are
still on the
[launch checklist](docs/GO-LIVE.md).

<p align="center">
  <a href="https://github.com/0xAell/Nullmere/blob/fe993eea6ea19548fcf953002bf8c610b05968f3/1239/rebuilt-city.png"><img src="https://raw.githubusercontent.com/0xAell/Nullmere/fe993eea6ea19548fcf953002bf8c610b05968f3/1239/rebuilt-city.png" width="48%" alt="House panel showing the cost and time to upgrade the Keep"></a>
  <a href="https://github.com/0xAell/Nullmere/blob/fe993eea6ea19548fcf953002bf8c610b05968f3/1239/rebuilt-barrow.png"><img src="https://raw.githubusercontent.com/0xAell/Nullmere/fe993eea6ea19548fcf953002bf8c610b05968f3/1239/rebuilt-barrow.png" width="48%" alt="Level 14 barrow showing the attack cost and the need to clear level 13 first"></a>
</p>

[Mac run 1239](https://github.com/0xAell/Nullmere/actions/runs/49614120373) captured the
[map](https://github.com/0xAell/Nullmere/blob/fe993eea6ea19548fcf953002bf8c610b05968f3/1239/rebuilt-world.png), the two views above and the
[rankings](https://github.com/0xAell/Nullmere/blob/fe993eea6ea19548fcf953002bf8c610b05968f3/1239/rebuilt-rankings.png) with twelve scripted neighbors.
The [iPhone companion](https://github.com/0xAell/Nullmere/blob/fe993eea6ea19548fcf953002bf8c610b05968f3/1239/companion-home.png) ran in the iOS Simulator.
[Pair your phone](docs/PLAYING.md#your-phone) to check on the same city.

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

## How it works

| Follow a question | Start here |
| --- | --- |
| What happens if two alliances make peace while an army is on the road? | [Rust rules](realm/src/rules/) and [arrival tests](realm/tests/pacts.rs) |
| How does a city come back after the network drops? | [WebSocket watch](Sources/NullmereRealm/RealmWatch.swift), [subscription tests](Tests/NullmereRealmTests/SubscriptionMirrorTests.swift) and [live session](Sources/NullmereLiveStage/LiveSession.swift) |
| How does the game draw a whole continent? | [The visible map](Sources/NullmereLiveStage/LiveWindow.swift), [Metal renderer](Sources/NullmereKit/World/WorldRenderer.swift) and [frame budgets](perf/baseline.json) |
| How do commanders know what happened? | [On-device counsel](docs/COUNSEL.md) and [the tools it can use](Sources/NullmereKit/Live/LiveCounselSession.swift) |
| Where do the music and cinematics come from? | [Orchestral synthesis](Sources/NullmereSound/), [shot staging](Sources/NullmereTrailer/) and the [trailer edits](docs/DEVELOPING.md#the-last-stone) |

## Contributing

See the [contributing guide](CONTRIBUTING.md) for local setup, pre-PR checks
and conventions, or open the [development board](agents/BOARD.md) for the
next playable change. The [daily checklist](AGENTS.md) works with any coding
agent or a human contributor. Run `make today` to pick a task for your
tools and see its acceptance tests. The [quality targets](agents/README.md)
explain what still needs a real device, a live realm or a group of players.

`make check` validates the development board, scripts, links between the
docs and locked native Rust tests without a server or Xcode. `swift test` covers the Swift
packages. For a full playthrough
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
