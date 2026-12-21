# Moonspire contribution policies

Two alliance members can pay together. Test whether they start exactly one timer, lose only the goods they gave, receive the same boost and finish the season. An outsider must be refused. The example rebuilds the same native Rust realm for every combination of five stages and four payment plans.

The Rust example uses the realm’s memory store, real catalog costs, reducers and clock. It checks both sides of the timer. The policy receives only the current stage and its cost. Earlier stages in each cell are fully paid. Cities start with enough stock, so the composed path measures construction time in realm seconds, excluding collection and travel. No server, UI or saved city is involved.

## Run the check

Use Node 24 from the repository root. Install Rust and fetch the locked realm dependencies once.

```sh
cargo fetch --locked --manifest-path realm/Cargo.toml
node agents/jillclimb/engine.mjs --setup
node agents/jillclimb/replay.mjs
```

Setup verifies the JavaScript wrapper and Wasm from [OpenAI’s Jillclimb demo](https://jillclimb.openai.chatgpt.site/) by SHA-256. Replays use the verified cache offline. Set `JILLCLIMB_DIR` to use a directory containing the exact pinned pair. If either hash changes, stop and review both artifacts. Never commit the binaries or session snapshots.

## Try another decision

Each observation has `stage` and `cost`, an array in grain, timber, stone and moonsalt order. Return `full` for one payer, `split` for a second salt donor, `bulk` for no salt or `short` for one unit too little. Compare the first stalled stage and elapsed construction time.

Save one JavaScript function expression in a separate file such as `../trial.js`.

```js
({stage}) => stage < 3 ? 'full' : 'short'
```

Run `node agents/jillclimb/replay.mjs --candidate ../trial.js`. Keep the policy hash and plan hash with the tested Git revision. Changed decisions are reported as differences. A bad action, a mismatched reference result or a resource failure exits nonzero.

Each decision starts from a fresh [Jillclimb](https://github.com/openai/jillclimb) checkpoint. The policy has no host callbacks. Only the trusted adapter and rule sources run in Node. The child process has a 20-second timeout per job and bounded output. The demo reports fuel on return, so the fuel check cannot interrupt a running instruction. Use reviewed local experiments only.

## Can you read an incoming army as the camera turns?

Use the same engine setup. On a Mac with Swift, run the following from the repository root.

```sh
node agents/jillclimb/march.mjs --profile --preview
open march-study.html
```

The command compiles the Swift staging module and a local subscription fixture, without connecting to a realm. Omit both flags for assertions only. The optional HTML file embeds the fixture output and runs offline. Move it aside before regenerating it. Use `--frames` for the underlying positions in hundredths of a point.

Two alliances cross beside a neutral gate at realm second 2,012. The study replays normal and dense traffic at three scales and eight headings. The Swift camera casts back through the terrain to check the gate and the selected army. A fresh guest computes the nearest of eight projected headings from dot products, then reverses the leg from a second checkpoint. One assertion covers the label count, another covers intersections and the clearance around visible targets. The HTML uses these actual positions and scripted light and dark backgrounds to inspect the overlays.

On an Apple silicon Mac with Swift 6.4.4, one debug run measured 288 pairs per scene. The dense case rose from 202 to 272 µs median and from 230 to 314 µs at p95. The quiet scene rose from 13 to 36 µs median and from 14 to 43 µs at p95. These are CPU staging costs on one machine. The grouped measurement includes the original projection plus placement. GPU frame time, the SwiftUI text renderer, physical visibility under changing light and player comprehension need a Mac playtest. Rerun locally before comparing budgets.

All 1,088 visible army instances were represented by 152 captions across the 48 views, with both targets selected correctly in each. The first version avoided label collisions yet obscured the gate in nine views. Reserving the centers of gates, keeps and armies kept them clear. Only the lead army in a group gets a caption. Zoom or inspect the army list for details. The map uses the existing hex selection rules.
