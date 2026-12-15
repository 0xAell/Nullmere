# Going live

The realm workflow runs HTTP and Swift playthroughs against a disposable
SpacetimeDB server. The Mac workflow builds and launches the app, rehearses
release signing with a temporary identity and runs Xcode's accessibility
audit. Check the workflow results for the revision you intend to ship.
Publishing, signing with Developer ID, testing on real hardware and
listening with VoiceOver still need a maintainer.

Each step is a checklist. Paste each block into Terminal as it stands, from
the repository's folder (the one block to fill in first is marked **Fill
in**); the line after **Worked when** is what it prints when it did. Steps 1 to 4 stand alone and can be done in any order; step 5
follows 1 and 2. Within a step, the checks come first and change nothing;
the commands marked **Changes things** do: publishing the realm, setting the
release's secrets, pushing a version tag, committing the figures.

Where every step stands, at any time, and the command for each one not yet
done:

```sh
scripts/go-live-status.sh
```

## 1. Publish the realm on maincloud

Needs a GitHub account (SpacetimeDB signs in with it). The rules and timers
run in one SpacetimeDB module (`realm/`). Publishing to a new database opens
the realm. The workflow uses `--delete-data=never` for updates so a schema
change that requires deleting data stops the publish.

- [ ] Install the SpacetimeDB CLI, once (it says if already there), and put
  it on this Terminal's path (new Terminals find it by themselves):

  ```sh
  command -v spacetime || curl -sSf https://install.spacetimedb.com | sh
  export PATH="$HOME/.local/bin:$PATH"
  spacetime --version
  ```

  **Worked when** it prints its version.

- [ ] Sign in to SpacetimeDB (it opens a GitHub sign-in in the browser), and
  put the token it keeps in the repository's `SPACETIME_TOKEN` secret:

  ```sh
  spacetime login
  spacetime login show --token | awk '{print $NF}' | tail -n 1 | gh secret set SPACETIME_TOKEN
  ```

  **Worked when** `gh secret list` shows `SPACETIME_TOKEN`.

- [ ] **Changes things.** Publish it: run **Publish the realm** from the
  repository's Actions tab with the database named `nullmere`, or here:

  ```sh
  gh workflow run realm.yml -f database=nullmere
  ```

  **Worked when** the run's last line reads `Published https://maincloud.spacetimedb.com/nullmere`.

- [ ] Ask it how it stands, as any client may:

  ```sh
  scripts/go-live-status.sh --expect-realm
  ```

  **Worked when** its line for the realm reads `1. The realm … UP at https://maincloud.spacetimedb.com/nullmere: the realm proper, …`.

Release builds already point at `https://maincloud.spacetimedb.com/nullmere`;
nothing in the app changes. If the name is taken, publish under another and
build the app for it with
`REALM_ADDRESS=https://maincloud.spacetimedb.com/<name> scripts/build-app.sh`.

Keeping the peace: a player reports a line of chat from the Mac's chat,
and the report waits for you with the line and the three said before and
after it. As the identity that published the realm (the
`SPACETIME_TOKEN`'s, signed in with `spacetime login`):

```sh
spacetime sql --server maincloud nullmere "SELECT * FROM complaint"   # the reports waiting
spacetime call --server maincloud nullmere take_away 42 false         # line 42 of the realm's chat (true: an alliance's)
spacetime call --server maincloud nullmere bar_player 7 24            # player 7 says nothing for 24 hours (0 lifts it)
spacetime call --server maincloud nullmere dismiss_report 3           # report 3 let go
spacetime call --server maincloud nullmere forget_player 7            # player 7 forgotten, on their asking
```

A line taken away stands where it was, its words gone, and its reports
go with it. A player forgotten keeps their city under the name
`Forgotten #7`, their name leaves the roll, the chat, their letters and
what alliances hold of them, and their identity is let go, so they join
anew if they come back; words others wrote of them stay.

## 2. Sign and notarize the release

Needs an Apple Developer account, and the GitHub CLI signed in to this
repository.

- [ ] From Apple, once:
  - the **Developer ID Application** certificate with its private key:
    Keychain Access > My Certificates, the certificate, Export… as
    `DeveloperID.p12`, with a password of your choosing;
  - an **App Store Connect API key**: App Store Connect > Users and Access >
    Integrations > App Store Connect API, Generate API Key (role Developer),
    then Download API Key, `AuthKey_XXXXXXXXXX.p8` (Apple gives it once),
    and the **Issuer ID** shown above the keys.

- [ ] Sign the GitHub CLI in:

  ```sh
  command -v gh || brew install gh
  gh auth login
  ```

- [ ] **Fill in**, then paste: where the two files are, the Issuer ID, and
  the version to release, for the blocks below in this same Terminal:

  ```sh
  P12=~/Downloads/DeveloperID.p12
  KEY=~/Downloads/AuthKey_XXXXXXXXXX.p8
  ISSUER=00000000-0000-0000-0000-000000000000
  VERSION=1.0.0
  ```

  The key's file keeps the name Apple gave it: its id is read from it. The
  version is three numbers, as the app's is.

- [ ] Check the three, setting nothing (it asks for the password the `.p12`
  was exported with):

  ```sh
  DRY_RUN=1 scripts/set-release-secrets.sh "$P12" "$KEY" "$ISSUER"
  ```

  **Worked when** it ends: `Checked. Would set MACOS_CERTIFICATE, MACOS_CERTIFICATE_PASSWORD, APPLE_API_KEY, APPLE_API_KEY_ID and APPLE_API_ISSUER.`

- [ ] **Changes things.** Set the five secrets the release signs and notarizes with:

  ```sh
  scripts/set-release-secrets.sh "$P12" "$KEY" "$ISSUER"
  ```

  **Worked when** it ends: `The five secrets are set. A signed, notarized release is now a tag away:`

- [ ] Check that CI passed on the commit to be released (the release
  workflow checks again, and releases nothing it hasn't):

  ```sh
  gh run list --workflow ci.yml --commit "$(git rev-parse HEAD)" --status success --limit 1
  ```

  **Worked when** it lists a run, its line beginning `completed	success`.
  (None listed: CI hasn't passed on this commit, or hasn't run on it; run
  it with `gh workflow run ci.yml --ref "$(git branch --show-current)"`.)

- [ ] **Changes things.** Tag the version, and follow the Release workflow it starts to its end:

  ```sh
  git tag "v$VERSION" && git push origin "v$VERSION"
  sleep 15 && gh run watch --exit-status "$(gh run list --workflow release.yml --branch "v$VERSION" --limit 1 --json databaseId --jq '.[0].databaseId')"
  ```

  The workflow releases nothing CI hasn't passed whole on the tagged
  commit, and runs its tests again; signs the app with the hardened
  runtime and a secure timestamp, signs, notarizes and staples the disk
  image, checks it as a keeper receives it (`scripts/verify-release.sh`),
  and attaches it with its SHA-256 to a GitHub release. **Worked when** the
  watch ends without an error (`--exit-status` makes a failed run fail it)
  and the release's notes don't say "ad-hoc signed".

- [ ] On any Mac, check the image as downloaded:

  ```sh
  gh release download "v$VERSION" --pattern 'Nullmere-Online-*'
  shasum -a 256 -c "Nullmere-Online-$VERSION.dmg.sha256"
  spctl --assess --type open --context context:primary-signature --verbose "Nullmere-Online-$VERSION.dmg"
  ```

  **Worked when** they print `Nullmere-Online-1.0.0.dmg: OK` and
  `Nullmere-Online-1.0.0.dmg: accepted` with `source=Notarized Developer ID`
  (for version 1.0.0).

## 3. Measure on a real Mac

Needs a Mac with Apple silicon, macOS 26 and Xcode 26. CI's runners are
virtual Macs, and their figures are a virtual Mac's, not Apple silicon's
own. A keeper's Mac is the one that counts.

- [ ] One command: the frame, GPU and other figures CI holds to
  `perf/baseline.json` are taken here and set beside CI's, and when they
  pass, committed to `perf/mac/`.

  ```sh
  scripts/check-on-mac.sh
  ```

  **Worked when** its summary reads

  ```
    The figures (Apple silicon)  passed
  ```

  and it says `Committed. Put it on record: git push`. It can be run
  alone: `scripts/measure-mac.sh`.

- [ ] With Apple Intelligence enabled and the model downloaded, check
  [commander counsel](COUNSEL.md) on this Mac.

  ```sh
  scripts/check-counsel.sh
  ```

  **Worked when** the command prints “On-device counsel passed.” Review
  the tool lookup and answer in the local `build/counsel.log`. This uses
  a synthetic realm. No player data or game account is needed.

- [ ] **Changes things.** Put them on record:

  ```sh
  git push
  ```

## 4. Listen to it with VoiceOver

CI checks the accessibility tree and selects the player's city on the map
(`scripts/ui-test.sh`). On a Mac with VoiceOver enabled (⌘F5), use a
[local test realm](REALM.md#raising-the-realm) to check what you hear.

- [ ] Walk through **Nullmere Online**, **Play**, **News**, **Settings**,
      **Repository**, **Credits** and **Quit**. Check the labels and hints.
- [ ] In **Settings**, listen for the current value of each option.
      Open a menu with VO-Space and change a setting.
- [ ] Choose **Play** with a new identity. Find **Your name in the realm**,
      try a name that's too short and hear why it fails. Enter a valid
      name and activate **Found your city**.
- [ ] On **The realm's map**, check that **Your city** comes first in the
      opening view. Select it with VO-Space, hear the available actions
      and dismiss the card with **Put away**.
- [ ] With matching objects in view, use the rotor (VO-U) to find
      **Your armies**, **Cities**, **Barrows** and **Cairns**. Check that
      activating each entry selects the right object on the map.
- [ ] Try **Play** with the test server unavailable. Listen for the
      connection message and find **Try again** when offered.

## 5. The first keepers

Once the realm and release are live, check the first visit and the return
on a supported Mac with a new player identity.

- [ ] Download the release disk image, open **Nullmere Online** and choose
      **Play**. Check that it reaches the intended realm.
- [ ] Pick an available public name of 3–16 characters and choose
      **Found your city**. Confirm that the city appears on the map.
- [ ] Start the Keep upgrade in **House → Buildings**. Quit and reopen the
      app on the same Mac account and realm. Verify that **Play** returns
      to the same city with the upgrade still running or complete.
- [ ] Claim the reward once and check the next task against
      [Your first four tasks](PLAYING.md#your-first-four-tasks).
