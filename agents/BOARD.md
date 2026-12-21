# Nullmere Online · development board

[Daily checklist](../AGENTS.md) · [Quality targets and proof](README.md) · [Source](roadmap.json)

Generated from the roadmap and handoffs. See [how to update this page](README.md#handoff).

21 ready · 1 progress · 7 waiting · 0 blocked · 0 done

Ready means prerequisites are met. Each card lists the tools and people it still needs.

| Order | Work | State | Needs |
| --- | --- | --- | --- |
| P0 | [FIELD-01](#field-01) Choose a detachment and keep a reserve | ready | swift |
| P0 | [FIRST-01](#first-01) Prove a new city can clear its first barrow | ready | rust |
| P0 | [SYNC-01](#sync-01) Recover an interrupted order exactly once | ready | swift, realm |
| P0 | [TIME-01](#time-01) Reconcile time across the season boundary | ready | rust |
| P0 | [TRUST-01](#trust-01) Keep private information private through membership changes | ready | rust, realm |
| P0 | [SAVE-01](#save-01) Prove an update preserves a lived-in world | ready | rust, realm |
| P0 | [FIELD-02](#field-02) Make permanent transfers unmistakable | waiting | swift, mac, realm |
| P0 | [FIRST-02](#first-02) Watch a newcomer make a first decision | waiting | players, mac, realm |
| P0 | [ACCESS-01](#access-01) Complete a march without relying on sight | ready | mac, device, realm |
| P1 | [FIELD-03](#field-03) Carry the same choices through every army order | waiting | swift, mac, realm |
| P1 | [HOME-01](#home-01) Show what changed while the player was away | ready | rust, swift |
| P1 | [HOME-02](#home-02) Let returning players act from the map | waiting | mac, swift, realm |
| P1 | [PASS-01](#pass-01) Make a contested pass readable at three zoom levels | progress | swift, mac |
| P1 | [ALLIES-01](#allies-01) Turn a map mark into a shared plan | ready | rust, swift, realm |
| P1 | [TRADE-01](#trade-01) Let allies send the resources a project actually needs | ready | rust, swift, realm |
| P1 | [MERE-01](#mere-01) Give scouts an original mystery on the black lake | ready | rust, swift |
| P1 | [BALANCE-01](#balance-01) Find out whether victory can change hands | ready | rust |
| P1 | [BUILD-01](#build-01) Keep progression interesting past the first task chain | ready | rust |
| P1 | [REPORT-01](#report-01) Explain a defeat and offer a recovery path | ready | rust, swift |
| P1 | [SAFETY-01](#safety-01) Keep the alliance welcoming during a conflict | ready | rust, swift, realm |
| P1 | [LOAD-01](#load-01) Measure a busy gate rather than an empty map | ready | rust, swift, realm |
| P1 | [ART-01](#art-01) Give armies distinct silhouettes and purposeful motion | ready | mac, swift, realm, blender |
| P1 | [SOUND-01](#sound-01) Hear a threat without losing the lake | ready | swift, mac, device, realm |
| P1 | [PHONE-01](#phone-01) Continue the same city on a physical iPhone | ready | swift, mac, phone, realm |
| P1 | [COUNSEL-01](#counsel-01) Prove commanders give grounded advice on a real Mac | ready | mac, model |
| P1 | [FRAME-01](#frame-01) Keep the map responsive on a real Mac | ready | mac, device |
| P2 | [MERE-02](#mere-02) Test whether players remember the lake | waiting | players, realm, mac |
| P2 | [LIFE-01](#life-01) Measure whether people choose to return | waiting | players, realm |
| P2 | [SEASON-01](#season-01) Play a full contested season with human alliances | waiting | players, realm |

## FIELD-01

**Choose a detachment and keep a reserve**

The realm accepts counts by kind and tier. Several client orders take everyone ready and automatically assign the highest available commander.

**First change**

Write a failing LiveSession test that picks 40 of 120 ready troops for a barrow and selects a different eligible leader. Introduce one shared march draft before changing any screen.

- The stand-in records exactly the chosen kind, tier, count and leader. The preview shows 80 left at home without mutating the server snapshot.
- Cancel, zero, oversubscription, changed availability and a missing leader send nothing. Require a fresh review for a stale choice. A double confirmation emits one order.

**Evidence** · test

[LiveSession.swift](../Sources/NullmereLiveStage/LiveSession.swift) · [LiveCard.swift](../Sources/NullmereLiveStage/LiveCard.swift) · [LiveSessionTests.swift](../Tests/NullmereLiveStageTests/LiveSessionTests.swift) · [march.rs](../realm/src/rules/march.rs)

## FIRST-01

**Prove a new city can clear its first barrow**

The first four tasks teach a player how to act. A fixture with victory already recorded cannot tell us whether the early economy works.

**First change**

Drive a fresh join through Keep 2, Barracks, training and a level-one barrow using normal rules and the test clock. Print a failing seed and the last affordable action.

- Replay 20 recorded map seeds with no injected goods, troops or quest flags. Report realm minutes, marching distance, idle stretches and unclaimed rewards at normal pace.
- Record the outcome at 20 soldiers and with a larger affordable force. Demonstrate a path after defeat or a contested barrow. Repeated claims never grant a second reward.

**Evidence** · test, measurement

[tasks.rs](../realm/tests/tasks.rs) · [catalog.rs](../realm/src/catalog.rs) · [tasks.rs](../realm/src/rules/tasks.rs) · [march.rs](../realm/src/rules/march.rs)

## SYNC-01

**Recover an interrupted order exactly once**

A dropped confirmation leaves the player unsure whether a cart, march or upgrade took effect.

**First change**

Turn the two-client disconnect experiment into a repeatable integration test using a controlled transport. Interrupt a successful order before its acknowledgement and subscribe again.

- Record the last complete world, reconnection delay and the fresh authoritative state. An interrupted cart produces one debit and at most one delivery, even after a retry.
- A second player changing the world during the gap appears on reconnect. Reject partial replacements, cross-player private data and callbacks from a closed session. Include a failed first connection.

**Evidence** · test, live

[RealmWatch.swift](../Sources/NullmereRealm/RealmWatch.swift) · [SubscriptionMirror.swift](../Sources/NullmereRealm/SubscriptionMirror.swift) · [LiveSession.swift](../Sources/NullmereLiveStage/LiveSession.swift) · [LiveRealmTests.swift](../Tests/NullmereLiveTests/LiveRealmTests.swift)

## TIME-01

**Reconcile time across the season boundary**

Daily rewards, gates and season deadlines need to agree when a local test realm accelerates or restarts.

**First change**

Write a table of expected boundaries from the rules. Test the second before, at and after each one with pace 1, pace 60 and one pace change.

- Document which deadlines are fixed when scheduled and which respond to pace changes. Reopen with pending timers and check the same outcomes.
- No double gifts, skipped season results or premature gates. Cover two seasons, both an empty and a populated realm, and an offline winner.

**Evidence** · test

[entry.rs](../realm/src/rules/entry.rs) · [daily.rs](../realm/src/rules/daily.rs) · [shrines.rs](../realm/src/rules/shrines.rs) · [gates.rs](../realm/src/rules/gates.rs) · [spire.rs](../realm/src/rules/spire.rs) · [spire.rs](../realm/tests/spire.rs)

## TRUST-01

**Keep private information private through membership changes**

Former allies and linked devices must stop seeing restricted data when access changes.

**First change**

Map private tables and views to the accounts that can read them. Test revocation while a subscription is active, with synthetic identities on a disposable server.

- Compare owner, current ally, departed ally and stranger for letters, scouting details, map marks and pending link codes. Check direct reads and subsequent pushed rows.
- Expired and consumed pairing codes cannot be reused. Expired authorization clears visible protected state on refresh or reconnect. Save only sanitized results.

**Evidence** · test, live

[module.rs](../realm/src/module.rs) · [links.rs](../realm/src/rules/links.rs) · [marks.rs](../realm/src/rules/marks.rs) · [links.rs](../realm/tests/links.rs) · [check.sh](../realm/check.sh)

## SAVE-01

**Prove an update preserves a lived-in world**

A safe-looking startup script alone cannot prove a server upgrade protects player history.

**First change**

Create a repeatable upgrade rehearsal in an isolated disposable database with two cities, an alliance, mail, goods in transit and a pending timer. Exercise an old build and the candidate.

- Compare the same identities, ownership, balances, rights and deadlines after reconnecting. Let the timer complete once. Incompatible changes must fail without clearing any data.
- Rehearse recovery on an isolated copy. Document what is recoverable, elapsed time and any migration needed. Keep credentials, real player data and public servers out of the exercise.

**Evidence** · test, live

[serve-realm.sh](../scripts/serve-realm.sh) · [local-realm.sh](../scripts/local-realm.sh) · [rows.rs](../realm/src/rows.rs) · [module.rs](../realm/src/module.rs) · [REALM.md](../docs/REALM.md)

## FIELD-02

**Make permanent transfers unmistakable**

An ally receiving reinforcements keeps the troops. A mistaken click can empty a city.

After [FIELD-01](#field-01).

**First change**

Use the shared draft for Reinforce. Show destination, troops remaining and the permanent transfer before dispatch. Trace the map and command palette entry points.

- Two players confirm 40 departing from 120, 80 left and exactly 40 credited on arrival. Cover an alliance change before arrival under the current rules.
- Mouse, keyboard, larger text and accessibility actions support review and cancellation. No shortcut silently bypasses the review. Capture both the confirmation and arrival.

**Evidence** · test, live, capture

[LiveCard.swift](../Sources/NullmereLiveStage/LiveCard.swift) · [LivePalette.swift](../Sources/NullmereLiveStage/LivePalette.swift) · [LiveGameView.swift](../Sources/NullmereKit/Live/LiveGameView.swift) · [LiveGameTests.swift](../Tests/NullmereKitTests/LiveGameTests.swift) · [siege.rs](../realm/tests/siege.rs)

## FIRST-02

**Watch a newcomer make a first decision**

The right first task should be recognizable from the map, including when the intended route is blocked.

After [FIRST-01](#first-01).

**First change**

Run an uncoached session with fresh cities. Ask where a player would go next after the Keep upgrade and what happens if someone takes the nearest target.

- In a consented five-person formative test, aim for four to start the Keep upgrade within two minutes of city creation, then explain the next goal without help.
- Report counts and actual times, including failures, pace and moderator intervention. Fix the first repeated obstacle and retest on fresh players. Keep identifying details out of the repo.

**Evidence** · playtest, capture

[PLAYING.md](../docs/PLAYING.md) · [LiveGameView.swift](../Sources/NullmereKit/Live/LiveGameView.swift) · [LivePalette.swift](../Sources/NullmereLiveStage/LivePalette.swift) · [NullmereUITests.swift](../UITests/NullmereUITests/NullmereUITests.swift)

## ACCESS-01

**Complete a march without relying on sight**

An audit can identify controls and still miss an unusable sequence.

**First change**

On a physical Mac, follow Play, founding, finding grain, dispatch, recall and return with VoiceOver, then with the keyboard alone. Capture the first dead end.

- Verify focus, announced costs, army counts, unavailable reasons, cancellation and recovery with larger text and reduced motion. No action should require pointer precision.
- Record device, OS, input path and exact failed step. Fix a reproducible barrier and add a UI regression test, or record a complete successful run including the hardest transition.

**Evidence** · test, hardware

[GO-LIVE.md](../docs/GO-LIVE.md) · [NullmereUITests.swift](../UITests/NullmereUITests/NullmereUITests.swift) · [LiveMapView.swift](../Sources/NullmereKit/Live/LiveMapView.swift) · [AccessiblePlayTests.swift](../Tests/NullmereKitTests/AccessiblePlayTests.swift)

## FIELD-03

**Carry the same choices through every army order**

A second march slot matters when troops can stay behind for another purpose.

After [FIELD-02](#field-02).

**First change**

Connect the draft to gather, hunt, attack, raid, rally creation and joining. Show troop counts, loss of peace and a realistic arrival before sending.

- Split a force across two valid marches. Leader and troop totals reconcile after recall, losses, a late truce and a rally that has already departed.
- Explain why a blocked order cannot proceed. Scouting keeps its small party and carts take no soldiers. Review companion equivalents for accidental all-in orders.

**Evidence** · test, live, capture

[LiveSession.swift](../Sources/NullmereLiveStage/LiveSession.swift) · [LivePalette.swift](../Sources/NullmereLiveStage/LivePalette.swift) · [LiveCard.swift](../Sources/NullmereLiveStage/LiveCard.swift) · [rally.rs](../realm/tests/rally.rs)

## HOME-01

**Show what changed while the player was away**

A reconnect can compare two snapshots. A cold return after a day also needs a concise, trustworthy account.

**First change**

Define a return summary from durable realm events and reports. Start with a completed job, a returned army and a threat. Specify how a read cursor survives relaunch.

- Replay a 24-hour absence with duplicate and reordered observations. Separate resolved events from actions still available. A fresh city never inherits another player's history.
- Show exact outcomes rather than guessing from net resource changes. Test a missing older report, a linked identity and the boundary between two realms.

**Evidence** · test

[LiveNews.swift](../Sources/NullmereLive/LiveNews.swift) · [LiveIdle.swift](../Sources/NullmereLive/LiveIdle.swift) · [rows.rs](../realm/src/rows.rs) · [module.rs](../realm/src/module.rs) · [LiveWorldTests.swift](../Tests/NullmereLiveTests/LiveWorldTests.swift)

## HOME-02

**Let returning players act from the map**

A list of old events is useful only when it takes a player to the decision that matters now.

After [HOME-01](#home-01).

**First change**

Present the most urgent unresolved event with one route to its subject. Test a completed job, a recent attack and a delivery in the same absence.

- After a quit and reopen, at most three items lead the summary. Open the correct location or report, handle vanished targets, then reopen without repeating dismissed items.
- Check larger text and the accessibility order. Compare with authoritative mail and pending actions for both players.

**Evidence** · live, capture

[LivePanels.swift](../Sources/NullmereKit/Live/LivePanels.swift) · [LiveSession.swift](../Sources/NullmereLiveStage/LiveSession.swift) · [LiveGameTests.swift](../Tests/NullmereKitTests/LiveGameTests.swift)

## PASS-01

**Make a contested pass readable at three zoom levels**

An approaching army should change how an alliance defends a ridge. Its position, ownership and timing must survive camera changes.

**First change**

Stage two alliances, a neutral gate and crossing armies in daylight and moonlight. Capture identical camera paths and mark every ambiguous selection.

- At near, field and continent scales, the visible gate and march resolve to the correct hit targets. Allegiance and direction remain understandable without color or motion.
- Compare like-for-like p50 and p95 frame and staging times to the existing limits. Include a dense encounter, occluded markers and a reduced-motion capture.

**Evidence** · test, capture, measurement

[LiveWindow.swift](../Sources/NullmereLiveStage/LiveWindow.swift) · [LiveMapItems.swift](../Sources/NullmereLiveStage/LiveMapItems.swift) · [WorldRenderer.swift](../Sources/NullmereKit/World/WorldRenderer.swift) · [WorldPerformanceTests.swift](../Tests/NullmereKitTests/WorldPerformanceTests.swift) · [baseline.json](../perf/baseline.json)

[Latest handoff](results/PASS-01.json) · progress

## ALLIES-01

**Turn a map mark into a shared plan**

A newcomer should be useful to the alliance before they can lead an army.

**First change**

Connect one private alliance mark to a timed rally or supply request. Give a member one small action such as pledging a cart and an explicit way to decline.

- Run an officer, member and outsider. Only current members receive the destination and pledge state. A departing member loses visibility on the next update.
- Fulfil, cancel and expire the request. Duplicate messages never spend goods twice. A late truce or missed muster explains the new options to both allies.

**Evidence** · test, live

[marks.rs](../realm/src/rules/marks.rs) · [carts.rs](../realm/src/rules/carts.rs) · [rally.rs](../realm/src/rules/rally.rs) · [LiveDepthPanels.swift](../Sources/NullmereKit/Live/LiveDepthPanels.swift) · [marks.rs](../realm/tests/marks.rs)

## TRADE-01

**Let allies send the resources a project actually needs**

Automatic cart loading can send three different goods when one ally is short of stone.

**First change**

Preview a stone-only convoy against current stores, capacity and toll. Compare the result at sender and receiver.

- Test exact capacity, one over, unaffordable quantities and rounding at small values. Account for all goods and tolls from departure through arrival.
- The player sees what will arrive before committing. A replay, expired alliance or reconnect cannot duplicate a cart. Verify no unrelated resource changed.

**Evidence** · test, live

[LiveSession.swift](../Sources/NullmereLiveStage/LiveSession.swift) · [LiveBook.swift](../Sources/NullmereLive/LiveBook.swift) · [carts.rs](../realm/src/rules/carts.rs) · [carts.rs](../realm/tests/carts.rs)

## MERE-01

**Give scouts an original mystery on the black lake**

A cairn could reveal a choice that only makes sense in Nullmere. The experiment should earn its place alongside the existing rewards.

**First change**

Prototype one clue that points to a second shore location. Let the scout decide whether to share a route with allies. Keep reward authority and visibility in Rust.

- Across 20 fixed seeds, show a reachable early route and a distinct route after a gate opens. Report unreachable cases and detour cost. A late arrival still has a useful choice.
- Prove identical reward descriptions across clients, one claim per eligible player and no private clue leak. Document the cheaper option if the prototype adds no real decision.

**Evidence** · test, measurement

[cairns.rs](../realm/src/rules/cairns.rs) · [cairns.rs](../realm/tests/cairns.rs) · [LiveCairns.swift](../Sources/NullmereLive/LiveCairns.swift) · [LiveCard.swift](../Sources/NullmereLiveStage/LiveCard.swift)

## BALANCE-01

**Find out whether victory can change hands**

Moonspires reset while some strategic holdings persist. A new alliance needs a plausible route to contest the next season.

**First change**

Run a deterministic two-season experiment with incumbents, challengers and day-14 entrants. Vary spawn location and coalition size without adding automated players to the shipped game.

- Publish seeds, starting resources, decision policies and failed routes. Compare time to first contested gate, first contribution and winner distribution across at least 20 seeds.
- Demonstrate a viable counterplay path or quantify a lockout and test one reversible rules change. Never wipe cities or research to reset the experiment in a player realm.

**Evidence** · test, measurement

[spire.rs](../realm/src/rules/spire.rs) · [spire.rs](../realm/tests/spire.rs) · [gates.rs](../realm/tests/gates.rs) · [shrines.rs](../realm/tests/shrines.rs) · [scale.rs](../realm/tests/scale.rs)

## BUILD-01

**Keep progression interesting past the first task chain**

Later Keep levels need decisions beyond repeating the same upgrade.

**First change**

Trace the end of the initial task list. Compare a logistics route and a commander route to the next march slot, including the opportunity cost of each.

- Show at least two feasible paths from ordinary inventories, with one meaningful trade-off each. Compare costs, idle time and alliance contributions through Keep 11, 17 and 22.
- Run a late starter and a player recovering after a loss. Propose one improvement to a measured dead end and preserve tutorial rewards and saved progress.

**Evidence** · test, measurement

[catalog.rs](../realm/src/catalog.rs) · [tasks.rs](../realm/src/rules/tasks.rs) · [study.rs](../realm/src/rules/study.rs) · [command.rs](../realm/src/rules/command.rs) · [tasks.rs](../realm/tests/tasks.rs)

## REPORT-01

**Explain a defeat and offer a recovery path**

Players need to know what they could change before committing another army.

**First change**

Trace one close battle from server outcome to mail. Explain wounded, losses and the next available recovery action using facts the recipient may see.

- Reconcile the battle record, hospital capacity and returning survivors for both sides. Cover full hospital, retreat, prisoner and missing-target cases.
- A player can distinguish wounded from permanent losses and reach the relevant action. Never invent a counterfactual explanation or reveal an opponent's private roster.

**Evidence** · test

[battle.rs](../realm/src/rules/battle.rs) · [siege.rs](../realm/src/rules/siege.rs) · [battle.rs](../realm/tests/battle.rs) · [LiveBook.swift](../Sources/NullmereLive/LiveBook.swift) · [LivePanels.swift](../Sources/NullmereKit/Live/LivePanels.swift)

## SAFETY-01

**Keep the alliance welcoming during a conflict**

A player who mutes someone should know what changes, what remains public and how to get help.

**First change**

Trace one unwanted message through letters, alliance communication and notifications. Test the existing shut-out rule and document gaps in reporting and recovery.

- Demonstrate block, reopen, unblock and membership changes with three synthetic players. Ordinary members cannot access moderator-only actions or unrelated conversations.
- A blocked contact cannot reach the recipient through an alternate message surface. Legitimate gameplay notices remain intelligible. Document escalation and data retention boundaries.

**Evidence** · test, live

[shun.rs](../realm/src/rules/shun.rs) · [letters.rs](../realm/src/rules/letters.rs) · [letters.rs](../realm/tests/letters.rs) · [REALM.md](../docs/REALM.md) · [LiveDepthPanels.swift](../Sources/NullmereKit/Live/LiveDepthPanels.swift)

## LOAD-01

**Measure a busy gate rather than an empty map**

A hundred independent requests cannot predict how a contested gate feels with many subscribed clients.

**First change**

Extend a disposable load scenario with synchronized arrivals and interested observers. Keep the current 100-player run as a control and bound the run time.

- Separate accepted orders, rule refusals, unexpected failures and timeouts. Record concurrency, offered load, update fan-out, delivery p50/p95/p99 and convergence after reconnect.
- Repeat on identical seeds and compare with the control. Require zero duplicate rewards or divergent final ownership. Distinguish simulated players from network clients and a local run from production.

**Evidence** · test, live, measurement

[load.py](../realm/load.py) · [load.sh](../realm/load.sh) · [scale.rs](../realm/tests/scale.rs) · [LiveRealmTests.swift](../Tests/NullmereLiveTests/LiveRealmTests.swift)

## ART-01

**Give armies distinct silhouettes and purposeful motion**

Players should be able to recognize a unit and read what it is doing before they open a panel.

**First change**

Choose two often-confused troop types. Compare source rigs, pose timing and contact with the terrain. Improve one original Blender model and its motion through the existing pipeline.

- Show matched stills and a moving sequence for idle, travel and arrival at two distances in sun and moonlight. Check foot placement, silhouettes, riding posture where relevant and reduced motion.
- Record export steps, source provenance, draw and memory cost, plus frame-time changes. Rebuild from the scripts and inspect the result in the live game.

**Evidence** · test, capture, measurement

[archer.py](../Art/blender/archer.py) · [canonical.py](../Art/blender/canonical.py) · [build-models.sh](../scripts/build-models.sh) · [ClipTests.swift](../Tests/NullmereModelsTests/ClipTests.swift) · [LiveWindow.swift](../Sources/NullmereLiveStage/LiveWindow.swift)

## SOUND-01

**Hear a threat without losing the lake**

An incoming raid and a friendly return should suggest different actions, including when the map is busy.

**First change**

Trace real game events through the soundscape. Compare an incoming raid, a returning army and a rally call in the same ten seconds.

- Check event order, repeated messages, foreground changes and mute. Provide equivalent visual and accessibility signals with sound off.
- Listen on speakers and headphones. Report intelligibility with music playing, clipping, voice crowding and what changed. Preserve the world's distinctive quiet moments.

**Evidence** · test, hardware

[LiveSoundscape.swift](../Sources/NullmereLiveStage/LiveSoundscape.swift) · [LiveSounds.swift](../Sources/NullmereKit/Live/LiveSounds.swift) · [LiveSoundsTests.swift](../Tests/NullmereKitTests/LiveSoundsTests.swift) · [ScoreTests.swift](../Tests/NullmereSoundTests/ScoreTests.swift)

## PHONE-01

**Continue the same city on a physical iPhone**

A simulator pairing test leaves network changes and device lifecycle unverified.

**First change**

Link two synthetic clients to the same test city on an authorized private test realm. Compare an order made on Mac with the view after waking the phone.

- Verify successful pairing, expired and reused codes, background wake, loss and restoration of network, relaunch and unpairing. Both clients converge without a duplicate order.
- Use the smallest supported screen available and larger text. Record OS, network and build. Exclude real account keys, pairing codes, player names and message bodies.

**Evidence** · live, hardware

[CompanionApp.swift](../Sources/NullmereCompanion/CompanionApp.swift) · [CompanionView.swift](../Sources/NullmereCompanion/CompanionView.swift) · [CompanionKeychain.swift](../Sources/NullmereCompanion/CompanionKeychain.swift) · [smoke-test-companion.sh](../scripts/smoke-test-companion.sh)

## COUNSEL-01

**Prove commanders give grounded advice on a real Mac**

A player needs a useful answer grounded in current city facts. Only the player can issue orders.

**First change**

Run the opt-in alliance question with the on-device model ready. Then change alliance or available stock between questions and try an unavailable action.

- Record model availability, first response time, tool use, evidence for stated costs and how often the answer stays grounded across repeated prompts.
- Unsupported claims are corrected or clearly withheld. A failed response never carries an action into the next turn. No order occurs without explicit player confirmation.

**Evidence** · test, hardware

[COUNSEL.md](../docs/COUNSEL.md) · [check-counsel.sh](../scripts/check-counsel.sh) · [LiveCounselSession.swift](../Sources/NullmereKit/Live/LiveCounselSession.swift) · [LiveCounsel.swift](../Sources/NullmereLiveStage/LiveCounsel.swift) · [LiveGameTests.swift](../Tests/NullmereKitTests/LiveGameTests.swift)

## FRAME-01

**Keep the map responsive on a real Mac**

A virtual GPU and a physical laptop under sustained load give different evidence.

**First change**

Run the documented physical Mac measurements. Compare a crowded gateway with the same scene after 20 minutes of panning, selecting and reopening the city.

- Record chip, RAM, OS, build mode, resolution, refresh target, detail level, input latency, p50/p95 frame times and memory growth. Note skipped GPU metrics.
- Compare like-for-like with an earlier build. Investigate any sustained missed frame budget or memory climb and report a retest. Preserve existing CI floors.

**Evidence** · measurement, hardware

[measure-mac.sh](../scripts/measure-mac.sh) · [perf-check.py](../scripts/perf-check.py) · [baseline.json](../perf/baseline.json) · [WorldPerformanceTests.swift](../Tests/NullmereKitTests/WorldPerformanceTests.swift)

## MERE-02

**Test whether players remember the lake**

An original mechanic should create a story an ally can retell.

After [MERE-01](#mere-01).

**First change**

Compare the clue route to the ordinary cairn on comparable seeds with consenting pairs. Alternate which route each pair sees first.

- Ask pairs independently what changed their route, what they chose to disclose and why. Record choices before offering any explanation.
- Report raw counts of completed routes, voluntary cooperation and unaided recall the next day. Keep, redesign or remove the experiment using those observations.

**Evidence** · playtest

[cairns.rs](../realm/src/rules/cairns.rs) · [LiveMapItems.swift](../Sources/NullmereLiveStage/LiveMapItems.swift) · [LiveGameView.swift](../Sources/NullmereKit/Live/LiveGameView.swift)

## LIFE-01

**Measure whether people choose to return**

Finishing a tutorial quickly says little about a player's reasons to return on day seven.

After [FIRST-02](#first-02), [HOME-02](#home-02).

**First change**

Define a small consented study on an approved test realm. Compare newcomers who find an ally with those who never make contact. Record volunteered reasons to return or leave.

- Before starting, define the cohort, pace, day windows, meaningful action and follow-up. Report eligible and observed counts for day 1, day 7 and shared actions. Distinguish withdrawals and missing observations.
- Use aggregate outcomes and volunteered feedback. Identify a reversible improvement and repeat with a fresh cohort. Report uncertainty and selection effects. Do not infer causality or use pressure mechanics.

**Evidence** · playtest, measurement

[PLAYING.md](../docs/PLAYING.md) · [help.rs](../realm/src/rules/help.rs) · [marks.rs](../realm/src/rules/marks.rs) · [LiveNews.swift](../Sources/NullmereLive/LiveNews.swift)

## SEASON-01

**Play a full contested season with human alliances**

A strategy game earns lasting trust when losing teams can recover and winning teams face new decisions.

After [BALANCE-01](#balance-01), [LOAD-01](#load-01), [SAVE-01](#save-01), [TRUST-01](#trust-01), [SAFETY-01](#safety-01), [TIME-01](#time-01).

**First change**

Plan an opt-in season on an authorized test realm. Agree on alliance sizes, pace, entry times, moderation coverage, stopping criteria and preservation of player progress.

- Observe at least two rival alliances, a late entrant, a negotiated truce, a contested route and the transition into another season. Compare the scoreboard with the realm result.
- Collect what each side could have done differently, attendance by time zone, repeat participation and unresolved incidents. Use the evidence to reprioritize the next season without claiming market parity.

**Evidence** · live, playtest, measurement

[REALM.md](../docs/REALM.md) · [GO-LIVE.md](../docs/GO-LIVE.md) · [spire.rs](../realm/src/rules/spire.rs) · [gates.rs](../realm/src/rules/gates.rs) · [pacts.rs](../realm/src/rules/pacts.rs)
