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
