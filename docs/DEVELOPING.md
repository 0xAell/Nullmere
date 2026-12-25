# Developing Nullmere Online

Building, testing, releasing and previewing the game, and where its code lives.

- [Building](#building)
- [Releasing](#releasing)
- [Tests and checks](#tests-and-checks)
- [Debug builds](#debug-builds)
- [News](#news)
- [Previews](#previews)
- [The trailer](#the-trailer)
- [Models made in Blender](#models-made-in-blender)
- [The score's instruments](#the-scores-instruments)
- [Live client tests](#live-client-tests) · [The realm](REALM.md)
- [Layout](#layout)

## Building

The [README](../README.md#build-and-run) has the quick start. In more detail:

- **From Xcode:** open the package with `open Package.swift`, choose the
  **NullmereLauncher** scheme and **My Mac**, then press ⌘R.
- **Local game.** Run `make doctor` to check the tools, then `make dev`
  to start or resume a [local world](REALM.md) and open the launcher.
  In Xcode, set `NULLMERE_REALM=http://127.0.0.1:3000/nullmere` in the
  Run scheme to use the same server. [Debug builds](#debug-builds)
  accept additional overrides.
- **As a double-clickable app:**

  ```sh
  REALM_ADDRESS=http://127.0.0.1:3000/nullmere make app
  open "build/Nullmere Online.app"
  ```

`scripts/build-app.sh` makes an arm64 release build and assembles
`Nullmere Online.app` with its icon and Info.plist. The icon is a Liquid
Glass document, `Packaging/AppIcon.icon` (night, reflection and a glass
moon), compiled with `actool` into the app's asset catalog; the classic
`AppIcon.png` is the fallback where `actool` isn't available. Both are drawn
by `Tools/icon/make-icon.py`: the launcher's own still lake, framed square
around the moon. The script signs the app ad hoc, which is enough to run it
on the Mac that built it. To sign with a Developer ID instead, set
`CODESIGN_IDENTITY`: the app is then signed with the hardened runtime and a
secure timestamp, ready to notarize. `VERSION` sets the marketing version
(default `0.3.0`).

### The phone

Nullmere Companion uses the same Swift realm client as the Mac. In
**House → Today → Link a phone**, request a one-time code, then enter
it on the phone within ten minutes. Each device keeps its own key.
For a local loopback server use the iOS Simulator on the same Mac.
A physical phone needs a server it can reach independently.

    scripts/build-companion.sh            # for the iOS Simulator: build/companion/Nullmere Companion.app
    scripts/build-companion.sh --device   # for an iPhone, unsigned: a developer team signs it in Xcode

A debug build goes to the realm `NULLMERE_REALM` names, as the Mac's
does; in the Simulator, launch it with `SIMCTL_CHILD_NULLMERE_REALM` set.
CI builds it for the Simulator in the accessibility job, then plays it
there on the realm that job serves (`scripts/smoke-test-companion.sh`):
a player asks for a code, the phone is launched with it
(`SIMCTL_CHILD_NULLMERE_LINK_CODE`, which a debug build takes as typed)
and comes in as them.

## Releasing

**A release is one command.** `scripts/release.sh` builds the app and
packs it into `build/Nullmere-Online-<version>.dmg`, with a link to
Applications; CI makes this disk image on every run and keeps it. For a
public release, with an Apple Developer ID:

```sh
xcrun notarytool store-credentials nullmere --apple-id … --team-id …   # once
CODESIGN_IDENTITY="Developer ID Application: …" NOTARY_PROFILE=nullmere \
    VERSION=1.0.0 scripts/release.sh   # signs, notarizes and staples
```

Or from GitHub: with the Developer ID certificate and an App Store
Connect API key in the repository's secrets (`MACOS_CERTIFICATE`,
`MACOS_CERTIFICATE_PASSWORD`, `APPLE_API_KEY`, `APPLE_API_KEY_ID`,
`APPLE_API_ISSUER`), pushing a tag such as `v1.0.0` runs
`.github/workflows/release.yml`: it signs, notarizes and staples the disk
image and attaches it to a GitHub release.

CI rehearses that path on every run (`scripts/rehearse-release.sh`): a
throwaway self-signed identity takes the Developer ID's place through the
same steps, the app is signed with the hardened runtime and a secure
timestamp, the disk image is signed and checked, and the notarizing and
stapling, which no throwaway identity can have done, are printed rather
than sent; the first tagged release does those for real. The release
workflow ships nothing CI hasn't passed whole on the tagged commit. Adding
the secrets is all that's left, in one command that checks each file
first ([GO-LIVE.md](GO-LIVE.md), step 2):

```sh
scripts/set-release-secrets.sh DeveloperID.p12 AuthKey_XXXXXXXXXX.p8 <issuer id>
```

## Tests and checks

```sh
make check                 # board validation, script tests and locked native Rust tests, no server required
realm/check.sh             # Rust, WebAssembly and HTTP playthrough on a disposable world
scripts/check-counsel.sh   # opt in to an on-device Apple Intelligence check, see COUNSEL.md
swift test                 # unit tests; on a Mac with Metal, the shader is also compiled on the GPU
make check-shader          # compile the lake's and the map's shaders with the offline Metal compiler
make smoke                 # build the app, open the launcher, check it starts and renders with Metal, take a screenshot
make smoke-menu            # open a debug build of the launcher with the model ready, Apple Intelligence off and the model downloading; type into it, photograph every screen
make smoke-realm           # publish realm/ to the SpacetimeDB server on this Mac, play a dozen players in, press Play, take pictures
scripts/ui-test.sh         # through Xcode's UI testing: every screen put to its accessibility audit, the map walked as VoiceOver walks it
```

For a pull request, look for the `screenshots` artifact in the macOS 26
workflow run. On pushes, CI also saves captures and test timings under the
run number on the `ci-shots` branch. Match the run to the commit you are
reviewing.

The [Mac workflow](../.github/workflows/ci.yml) sets the Swift modules'
line coverage thresholds. `scripts/coverage.py` reports the files and lines
the tests missed. The [Linux workflow](../.github/workflows/realm-check.yml)
tests the Rust rules and selected Swift suites, including a live realm
playthrough. For checks that need real hardware, follow the
[counsel guide](COUNSEL.md) and the [VoiceOver checklist](GO-LIVE.md#4-listen-to-it-with-voiceover).

`scripts/perf-check.py` compares frame times and the CPU cost of staging
the live world with [the performance baseline](../perf/baseline.json).
The baseline lists the limits for each metric. Check the log for skipped
GPU measurements. For results on a physical Mac, run `scripts/measure-mac.sh`
and record the hardware and build alongside the figures.

## Debug builds

The launcher and the game ask the Foundation Models framework through one
`ModelAvailabilityProvider`; tests stand in a fake one and walk every state
(ready, not eligible, Apple Intelligence off, downloading, and a reason
macOS hasn't named), including the launcher and the realm's front door
opening by themselves when the model arrives and closing again when it goes. Debug
builds also take:

| Variable | Effect |
| --- | --- |
| `NULLMERE_MODEL_STATE` | `ready`, `notEligible`, `notEnabled`, `downloading` or `unavailable` instead of asking the framework (`NULLMERE_SKIP_MODEL_CHECK=1` means `ready`) |
| `NULLMERE_LAUNCHER_KEYS` | Keys the launcher receives once its opening is over, such as `right,return` |
| `NULLMERE_NEWS_URL` | Another `https` news feed, such as a branch's copy |
| `NULLMERE_REALM` | The `http(s)://server/database` address of the realm Play enters, such as `http://127.0.0.1:3000/nullmere`, in place of the one the app was built to go to |
| `NULLMERE_REBUILT_REALM` | Such an address, entered at once without the launcher |
| `NULLMERE_REBUILT_NAME` | The name a player new to the realm takes, given at once |
| `NULLMERE_REBUILT_SHOW` | Once in: `city` or `troops` (the city chosen, its buildings or troops open), `reports`, `rankings`, or `barrow` or `site` (the nearest chosen) |
| `NULLMERE_IDENTITY_FILE` | Keep the player's identity in this file instead of the keychain |
| `NULLMERE_TEXT` | `larger`: show the larger type without remembering it |
| `NULLMERE_HOUR` | Fix the world's time of day to an hour from `0` to `24` instead of following the clock |
| `NULLMERE_DEBUG_PASSES` | Comma-separated render passes (`land`, `furniture`, `models`, `sky`, `water`, `motes`, `shadows`) or shader stages (`haze`, `fog`, `light`, `grain`, `wash`) to omit |
| `NULLMERE_LINK_CODE` | One-time device pairing code applied automatically by the iPhone companion on launch (`SIMCTL_CHILD_NULLMERE_LINK_CODE` in the Simulator) |

Release builds ignore them all and always require the model. For smoke tests, release builds do honour `NULLMERE_SAY_READY=1` to mirror readiness lines to standard error (debug builds always do).

## News

The news lives in this repository, in [`news/news.json`](../news/news.json):

```json
{
  "items": [
    {
      "id": "full-moon",
      "date": "2026-10-24",
      "title": "A full moon over Nullmere",
      "body": "A few sentences, up to 280 characters.",
      "link": "https://github.com/0xAell/Nullmere"
    }
  ]
}
```

When you open News, the launcher downloads that file from the `main` branch
on `raw.githubusercontent.com`, at most once every ten minutes while it is
open, and saves the copy for the next launch. Offline, or while the
repository is private, it shows the saved copy, or the news it was built
with. Stories are listed newest first. Entries without a title, body or
valid date are skipped, and only `https` links are followed. The download
carries no cookies or identifiers, though GitHub sees your IP address as it
would for any web request. A test keeps the built-in news identical to the
file, so publishing news means editing `news/news.json` and the built-in copy
in [`News.swift`](../Sources/LauncherCore/News.swift) together.

## Previews

The scene section of the shader is written in the subset shared by Metal and
GLSL, so it can be previewed without rebuilding the app:

```sh
python3 -m http.server
# open http://localhost:8000/Tools/scene-preview/
```

Query parameters: `horizon`, `activity` (1 for full motion, 0.4 reduced,
0 still) and `time`, which freezes a moment. Try `?time=7.2` to catch the
first falling star.

The world's shaders are written the same way: the sections between their
SCENE and SHADING markers are shared by Metal and GLSL, and every fragment
is lit there and nowhere else (the Metal fragment functions and the
preview's only hand their inputs to it; `SceneTests` holds both to that),
so a browser draws the land, the sky, the models and the still water with
the game's own lighting, over a world the NullmereWorld tests write out
(Playwright's Chromium draws it headless):

```sh
NULLMERE_WORLD_PREVIEW=build/world3d swift test --filter WorldPreviewTests
node Tools/world3d-preview/shoot.js build/world3d/world.json world.png seat   # or lake, whole, turned, moon, close, company, folk, fishers, vigils
node Tools/world3d-preview/shoot.js build/world3d/world.json noon.png close day   # the hour: night (as left out), day, dusk, dawn, morning, evening, nightfall
```

Without Swift, the world the Mac's CI wrote is on the ci-shots branch, by
run, beside its screenshots; the preview draws it with the shaders as they
stand in this checkout:

```sh
git fetch --depth=1 --filter=blob:none origin ci-shots
mkdir -p build/world3d && git show FETCH_HEAD:<run>/world.json.gz | gunzip > build/world3d/world.json
```

The world keeps a day of its own (`Daylight` in `Sources/NullmereWorld/Sky.swift`):
each hour's key light, sky, haze and cloud go to the shaders with the frame.
The app follows the clock; a debug build draws the hour `NULLMERE_HOUR`
names (0 to 24), as the smoke test's pictures do, and a view made on its
own, as the tests make them, is drawn at midnight.

The models are previewed the same way: `NULLMERE_MODEL_PREVIEW=build/models
swift test --filter PreviewTests`, then `node Tools/model-preview/shoot.js
build/models/samples.json models.png "light=night"`. Away from a Mac,
`Tools/msl-check/check.sh <shader.metal>` parses Metal source with clang
for its syntax, names and types.

The tests can also keep what they draw and play, to be looked at and listened
to after a change to the renderer, the cards or the synthesiser. Name a
folder in `NULLMERE_KEEP_RENDERS`; it is made if it isn't there:

```sh
NULLMERE_KEEP_RENDERS=build/renders swift test --filter WorldRenderTests   # the world's frames, as PNG sheets
NULLMERE_KEEP_RENDERS=build/renders swift test --filter LiveGameTests      # the cards and panels, as PNGs
NULLMERE_KEEP_RENDERS=build/renders swift test --filter KeptSoundsTests    # the score, cues, fire and unquiet dead, as WAVs in sounds/
```

The frames and the cards need a Mac, and the frames a Metal device: without
one, their tests are skipped. The `.thumb.b64` file beside
each sheet of frames is a small JPEG in base64, which CI prints in its log.
Without the variable, none of these files are written.

## The trailer

The trailer is a minute and fifty-nine seconds of the game's own world at
night, with no interface and nothing of the rules, every camera low and
slow near the water and the holds: the lake of the title screen under the
moon; low over the black water in to a hold on the shore; close by a
seat's Moonspire as its last stage rises in its scaffold and it is
crowned, and about the seat, the Moonspire whole; past a great hold, low
over its roofs; another House's Moonspire rising, its crane at work;
alongside a host on the march; a hold of another House besieged at its
gate, from behind the Mangonels hurling their stones at its walls in to
the spears striking at them, volleys loosed over the walls and back from
within, the hold burning behind them; rain off the lake; in among the
lines of a battle in the dark; the
moon eaten over the still water, and the field after under it; out over
the water to the moon's image on it; and the title. Nothing the game lays
over its world for its keepers is drawn: no lanes, no skill's ring, no
fireflies or dust hanging over the troops. Every frame is drawn by the game's own
renderers (the world's, and the launcher's lake), and its score is the
game's own synthesiser, the drums of war under the march and every blow
of the battle heard as the picture throws it. On a Mac:

```sh
scripts/render-trailer.sh                                  # build/trailer/nullmere-trailer.mp4
NULLMERE_TRAILER_MODE=stills scripts/render-trailer.sh     # a still from each shot
```

It is H.264 and AAC, 1920 by 1080 at sixty frames a second. The shots,
what moves in them and the score are `Sources/NullmereTrailer` (tested on
Linux too); the drawing and the writing, `Tests/TrailerRenderTests`. The
Trailer workflow renders it whenever they change and publishes it, with a
sheet of stills from it, as the assets of the `trailer` pre-release:
https://github.com/0xAell/Nullmere/releases/download/trailer/nullmere-trailer.mp4
(the stills: `nullmere-trailer-stills.jpg` beside it).

### The Last Stone

[The Last Stone](https://github.com/0xAell/Nullmere/releases/download/trailer/nullmere-the-last-stone.mp4)
is a 34-second edit of the full trailer. It follows the last stage of a
Moonspire, a march and a battle into the eclipse. The three README loops
are cut directly from the full trailer. The gameplay screenshots on the front page
come from the Mac app running against a test realm.

To reproduce the edit, use the 119-second master above and FFmpeg with
libx264. Run the command from the repository root with an empty output
directory. The script writes local files and leaves the release untouched.

```sh
bash docs/trailer-cut.sh build/trailer/nullmere-trailer.mp4 build/cut
```

The [edit script](trailer-cut.sh) records the source checksum and cut times.
If the master changes, check the transition into the eclipse, the sound
at each cut and the return to the first frame of each loop. Review the
MP4 before adding it to the trailer release. Keep the MP4 out of Git and
copy only the three reviewed GIFs into `docs/images/`.

## Models made in Blender

The models made in Blender are made by scripts in `Art/blender`, run by
Blender's own Python module (`bpy` 5.2, for Python 3.13), with no
Blender window and nothing drawn by hand outside the script:

```sh
python3.13 -m venv .blender && .blender/bin/pip install bpy==5.2.3
.blender/bin/python Art/blender/spearman.py Art/models/spearman.glb
python3 Art/embed.py Art/models/spearman.glb Sources/NullmereModels/Art/Spearman.swift Art spearman Art/blender/spearman.py
```

The first line is needed once; `archer.py`, `lantern.py`, `rider.py`,
`commanders.py`, `mangonel.py`, `founder.py`, `hollow.py`, `thornwight.py`,
`colossus.py`, `folk.py` and `carters.py` make the archer, the lantern-bearer,
the rider, the commanders, the Mangonel, the founder, the three wilds, the
townsfolk and the carters the same way (the rider into `Art/models/rider.glb`, embedded
as `Art.horseman` in `Sources/NullmereModels/Art/Horseman.swift`; the
commanders into `Art/models/commanders.glb`, embedded as `Art.heroes` in
`Heroes.swift`; the Mangonel as `Art.engine` in `Engine.swift`; the founder
as `Art.settler` in `Settler.swift`; each wild in its own, `Hollow.swift`,
`Thornwight.swift` and `Colossus.swift`; the townsfolk as `Art.townsfolk` in
`Townsfolk.swift` and the carters as `Art.carters` in `Carters.swift`).
`keep.py` makes a hold's keep (`Art/models/keep.glb`, `Art.holdKeep` in
`Keep.swift`) and, given `seat` after the file, a seat's (`seat.glb`,
`Art.seatKeep` in `SeatKeep.swift`); like every building, it is made with
the shapes `Art/blender/building.py` lays out in the world's own axes and
measures, at ten times the world's size, with no skeleton, and each
people's look is a variant: its roof's pitch and its crown its own pieces,
its colours and grain given by the game for the materials it is made of.
`walls.py` makes the walls (`walls.glb`, `Art.wallsFile` in `Walls.swift`),
each of their five levels a tier of the file; `town.py` the town's pieces
(`town.glb`, `Art.townFile` in `TownFile.swift`), each a variant named as
the game names it. So are the holy sites (`shrines.py`: `shrines.glb`,
`Art.shrinesFile` in `ShrinesFile.swift`), the gathering sites (`sites.py`),
the lairs with the gatehold (`lairs.py`), an alliance's storehouse with its
yards (`stores.py`), the rigs a rising work is raised beside (`raising.py`),
the props (`props.py`), the land's furniture (`furnishings.py`), its
foliage swaying by its height above the ground, and the tokens set over
the land with the scaffold round a rising work (`tokens.py`), and the
land's marks (`marks.py`: a standard, a war camp, a host's banner, the
Drowned Crown, a listening stone, the pedlar's skiff), each kind a
variant by the name the game gives it, a talent's sigil and a crest's
charge by their numbers (`talentSigil0`, `crestCharge7`): a piece's tag
names its variants in letters and then any digits. What the world places
them and lights them by (a fire's smoke, a footing's height, where a
crest's shield hangs) stays in Swift beside them. A work's family is one script and one file, each level a
tier (`granary.py`: `granary.glb`, `Art.granaryFile` in `GranaryFile.swift`;
`beacon.py`: `beacon.glb`, `Art.beaconFile` in `BeaconFile.swift`; and so
the Sawpit, the Quarry, the Saltworks, the Muster Hall, the Infirmary, the
Archive, the Forge, the Wayhouse, the Masons' Lodge and the Moonspire; all on
`Art/blender/works.py`), its moving parts bones tagged for the levels they
stand at (`sack hoist@3`, which the importer keeps for that level under its
plain name) and its motion one action, `idle`: a part turned about its axis
or, like a fire, stretched. A block's `turn` in `building.py` runs from +x
toward +z, the other way round to the game's `.rotationY`; tests find a
moving part by its name, never by its place in the rig. The riders' and commanders' horse is
`Art/blender/horse.py`'s; the Mangonel's and the handcarts' wheels and the
handcart itself are `Art/blender/carts.py`'s. A figure's rig is held to 23
bones (24 parts with the game's root): a script folds the bones it does not
move away (`fold` in `Art/blender/common.py`: the rider's legs into his
seat), and `person.py` refuses to write more.
A script prints each tier's triangles far and near (and, with
`NULLMERE_PIECES` set to a tier or a variant, each piece's), and writes its file in one fixed order
(`Art/blender/canonical.py`), so running it again without a change gives
the same bytes. `Art/embed.py` writes the file into the package as Swift,
where the importer reads it; a test fails if the two differ. Pieces are
tagged by their names: `@2-5` for the tiers they are worn at, `@saltborn`
for a heritage's own, `!fine` for work drawn only near, and the actions
are named for the clips they play (`idle`, `march`, `attack`, `hit`,
`death`, `gather`); an action tagged as a piece is (`attack@warden`) is that
variant's in place of the one for all. The importer's own test arm is made the same way, by
`Art/blender/fixture_arm.py`.

## The score's instruments

The score plays notes of the
[VS Chamber Orchestra: Community Edition](https://github.com/sgossner/VSCO-2-CE)
(CC0 1.0), made into the package by `Art/sound/make.py` from a checkout of
just the files it names (the library is large; fetch those alone):

```sh
python3 -m pip install numpy scipy
python3 -I Art/sound/make.py <VSCO-2-CE checkout> Sources/NullmereSound/Recorded
```

Each note is made mono at 24 kHz, begun where it sounds, measured for the
pitch it truly sounds (a held note's through its players' vibrato), made as
loud to the ear as its fellows, its tail let go once it has died away, and
a held note looped over a stretch of its sustain that joins without a seam.
They are written as eight-bit blocks of differences in base64 Swift, read
back exactly by `Recordings.decode` in `Sources/NullmereSound/Recordings.swift`.
The files in `Recorded/` are generated: run the script again to change them.

## Live client tests

[The realm guide](REALM.md) covers the local server, data preservation,
the rules and their tests. For a Swift integration test, use a disposable
name. This test joins players and changes the world.

```sh
trial="nullmere-client-$(date +%s)"
scripts/serve-realm.sh --new "$trial"
NULLMERE_REALM_CHECK="http://127.0.0.1:3000/$trial" swift test --filter NullmereLiveTests
```

To see a populated world from the launcher, start a server with
`scripts/serve-realm.sh` and run `make smoke-realm`. This creates an
unused database, plays twelve identities into it, launches the debug
app with a test identity and captures `build/rebuilt-*.png`. Give
`DATABASE` an unused name to return to it later with `make play`.

## Layout

```
Package.swift
Makefile              Shortcuts for building, running, checking and smoke-testing (make doctor, dev, check, test, smoke)
CONTRIBUTING.md       Local setup, pre-PR checks and pull request conventions for human contributors
AGENTS.md             Where a contributor's session starts; agents/ holds the roadmap it reads
Sources/
  LauncherCore/       Platform-independent logic: settings, navigation, news, model readiness, composition
  LauncherKit/        SwiftUI interface, Metal backdrop, services (on-device model, news)
  NullmereLauncher/   The Nullmere Online app's entry point
  NullmereCompanion/  The iPhone app, device linking and its SwiftUI screens
  NullmereLand/       The land the world is drawn on, apart from the rules: hexes and their layout, the map and its terrain, cities, their works and stores, the kinds of company. Pure Swift
  NullmereModels/     The world's shapes: the land's relief and mesh, the models made in Blender read from their glTF files, and every other model built from solids in code, with the rigs that move them. Pure Swift
  NullmereWorld/      The world as the GPU draws it, apart from the GPU: the camera, the shaders' source, the frame's data. Pure Swift
  NullmereRealm/      The line to a realm on a SpacetimeDB server: its HTTP API, subscriptions pushed over a WebSocket, the player's identity, trouble in plain words. Foundation only
  NullmereLive/       The rebuilt realm's client: its rows, pushed as they change, the reducers a player calls, and the typed world over them. Foundation only
  NullmereLiveStage/  The rebuilt realm as the screens and the renderer take it: the session, its cards, palette, lists, map window and counsel. Pure Swift
  NullmereSound/      The game's sound apart from the Mac's audio engine: the synthesiser, its instruments and their recorded notes (Recorded/, made by Art/sound/make.py), its hall and the score. Pure Swift
  NullmereTrailer/    The trailer apart from the GPU: its world, its shots and what moves in them, and its score. Pure Swift
  NullmereKit/        The window's realm: its screens over the rebuilt realm (Live/), the Metal world, the audio engine
Tests/                LauncherCoreTests, LauncherKitTests, NullmereLandTests, NullmereModelsTests, NullmereWorldTests, NullmereSoundTests, NullmereRealmTests, NullmereLiveTests, NullmereLiveStageTests, NullmereKitTests, NullmereTrailerTests, TrailerRenderTests (the trailer drawn and written to a film, run by scripts/render-trailer.sh), and NullmereTestSupport (a stand-in line and sample realm, a test world made by the land's generator, a stub HTTP server and WebSocket server)
UITests/              The Xcode UI tests (NullmereUITests), run by scripts/ui-test.sh
realm/                The rebuilt realm: its rules (Rust) inside one SpacetimeDB module, tested by realm/check.sh
agents/               The contributor roadmap (roadmap.json), its board (BOARD.md) and daily.py, behind make today and make agent-check
extensions/chrome-adblocker/ Stillwater, the Chrome ad blocker (its own README and docs/stillwater-design.md)
news/                 news.json, the launcher's news feed
perf/                 CI's performance baseline; scripts/measure-mac.sh adds figures from real Macs in perf/mac/
Packaging/            The Info.plist template, the Liquid Glass icon (AppIcon.icon) and the classic 1024 px icon
scripts/              Building, packing and checking a release; smoke tests; serving a realm on this machine; going live
Art/                  The models made in Blender: their scripts (blender/), the files they make (models/), and embed.py, which writes a file into the package; and sound/make.py, which makes the score's recorded notes
Tools/icon/           Draws the icon, its Liquid Glass layers and the classic one (make-icon.py)
Tools/scene-preview/  Browser preview of the lake shader
Tools/world3d-preview/ Browser preview of the world's land, sky, water and staged models, lit by the shaders' shared sections
Tools/model-preview/  Browser preview of the models, on a sheet
Tools/blender-dry-run/ Runs an Art/blender model script against stand-ins for Blender's modules and counts its triangles, without Blender
Tools/msl-check/      Checks Metal source with clang away from a Mac
docs/                 Playing, the realm, developing, design, the gap list and going live; the audit of October 2026 (audit/); what carried over from Warpkeep; the README's stills (images/)
```
