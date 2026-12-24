// The realm supplies both the prices and the outcomes. Jillclimb sees
// only the next stage and its four costs. It never sees a game account.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { comparePolicy } from './engine.mjs'

const output = execFileSync(
  'cargo',
  ['run', '--offline', '--quiet', '--locked', '--example', 'jillclimb_spire'],
  { cwd: new URL('../../realm/', import.meta.url), timeout: 180000, encoding: 'utf8' },
)
const matrix = output
  .trim()
  .split('\n')
  .map((line) => JSON.parse(line))
const actions = ['full', 'split', 'bulk', 'short']
assert.equal(matrix.length, 5 * actions.length)
const stages = matrix.filter((row) => row.action === 'full')
const observations = stages.map(({ stage, cost }) => ({ stage, cost }))
for (const [i, { stage, cost }] of observations.entries()) {
  assert.equal(stage, i + 1)
  const rows = matrix.filter((r) => r.stage === stage)
  assert.deepEqual(
    rows.map((r) => r.action),
    actions,
  )
  for (const row of rows) {
    assert.deepEqual(row.cost, cost)
    const enough = row.action === 'full' || row.action === 'split' || cost[3] === 0
    assert.equal(row.raised, enough, row.stage + ' ' + row.action)
    assert.equal(row.allyBoost, row.builderBoost)
    assert.equal(row.outsiderBoost, 0)
    assert.equal(row.victory, stage === stages.length && enough)
    assert.equal(row.timers, enough ? 1 : 0)
    assert.deepEqual(
      row.debited,
      cost.map((v, i) => (i !== 3 || enough ? v : row.action === 'short' ? v - 1 : 0)),
    )
  }
}
function baseline({ cost }) {
  return cost[3] > 0 ? 'split' : 'full'
}
const policy = comparePolicy(observations, actions, baseline)
function path(picks) {
  let elapsed = 0
  for (const [i, action] of picks.entries()) {
    const result = matrix.find((r) => r.stage === i + 1 && r.action === action)
    if (!result.raised) return { stalledAt: i + 1, elapsed }
    elapsed += result.seconds
  }
  return { stalledAt: null, elapsed }
}
const noSalt = path(stages.map(() => 'bulk'))
const oneShort = path(stages.map(() => 'short'))
const complete = path(stages.map(() => 'full'))
assert.equal(noSalt.stalledAt, 3)
assert.equal(oneShort.stalledAt, 3)
assert.equal(complete.elapsed, 60 * 3600)
const outcome = path(policy.actions)
if (!policy.candidate) assert.deepEqual(outcome, complete)
console.log(
  JSON.stringify(
    {
      project: 'Moonspire',
      oracle: 'realm::store::Mem',
      cases: matrix.length,
      oracleHash: createHash('sha256').update(output).digest('hex'),
      noSalt,
      oneShort,
      complete,
      policy,
      outcome,
      units: 'realm seconds',
    },
    null,
    2,
  ),
)
