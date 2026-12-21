// The real map projects legal, synthetic rows. A restored Jillclimb guest
// checks each angle against the next waypoint and a second, reversed leg.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { existsSync, readFileSync, mkdtempSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { replay } from './engine.mjs'

const root = fileURLToPath(new URL('../../', import.meta.url))
const run = (file, args) => execFileSync(file, args, { cwd: root, timeout: 240000, encoding: 'utf8' })
function native() {
  run('swift', ['build', '-j', '4', '--target', 'NullmereLiveStage'])
  const bin = run('swift', ['build', '--show-bin-path']).trim()
  const modules = ['LiveStage', 'Live', 'Land', 'World', 'Realm', 'Models'].map((name) => 'Nullmere' + name)
  const objects = modules.flatMap((name) => {
    const object = join(bin, name + '.o')
    if (existsSync(object)) return [object]
    const dir = join(bin, name + '.build')
    return readdirSync(dir).filter((item) => item.endsWith('.swift.o')).sort().map((item) => join(dir, item))
  })
  const dir = mkdtempSync(join(tmpdir(), 'nullmere-march-'))
  try {
    const tool = join(dir, 'study')
    run('swiftc', ['-parse-as-library', '-I', bin, '-I', join(bin, 'Modules'),
      'Tests/NullmereTestSupport/LiveSample.swift', 'agents/jillclimb/MarchStudy.swift', ...objects, '-o', tool])
    return JSON.parse(run(tool, process.argv.includes('--profile') ? ['--profile'] : []))
  } finally {
    rmSync(dir, { recursive: true, force: true })
  }
}

// Compare all eight dot products, independent of Swift's angle rounding.
function direction(x, y) {
  const d = Math.SQRT1_2
  const scores = [x, (x+y)*d, y, (y-x)*d, -x, (-x-y)*d, -y, (x-y)*d]
  return '→↘↓↙←↖↑↗'[scores.indexOf(Math.max(...scores))]
}
const frames = native()
assert.equal(frames.length, 48)
const branches = frames.map(({ crowded, scale, heading, delta: [x,y] }) => ({
  name: [crowded ? 'rush' : 'quiet', scale, heading].join('/'),
  expr: 'course(' + x + ',' + y + ')',
  then: 'course(' + -x + ',' + -y + ')',
}))
const plan = { setup: [String(direction), 'let legs = 0; function course(x,y){ return [++legs,direction(x,y)] }'], branches }
const proof = replay(plan)
assert.deepEqual(proof, replay(plan))
const opposite = '←↖↑↗→↘↓↙'
for (const [index, f] of frames.entries()) {
  const { value, next } = proof.rows[index]
  assert.deepEqual(value, [1, f.direction], branches[index].name)
  assert.deepEqual(next, [2, opposite['→↘↓↙←↖↑↗'.indexOf(f.direction)]])
  assert.equal(f.counts.reduce((a,b) => a+b, 0), f.raw.length)
  assert.equal(f.ids[0], f.crowded ? 20 : 3)
  assert.equal(f.counts[0], f.crowded ? 40 : 1)
  if (f.crowded) assert.match(f.stamps[0], /^! . March \[WRD\] Bryn \+39$/)
  assert.match(f.stamps[f.ids.indexOf(3)], /^You . 0:12 · 40 troops$/)
  assert.equal(f.picked, 2)
  const centers = [f.gate, ...f.cities, ...f.raw.map(([,x,y]) => [x,y+2400])]
  for (const [i,[x,y,w,h]] of f.rects.entries()) {
    assert.ok(x>=0 && y>=0 && x+w<=f.viewport[0] && y+h<=f.viewport[1])
    for (const [a,b] of centers)
      assert.ok(a+650<x || a-650>x+w || b+650<y || b-650>y+h, 'covered target')
    for (const [a,b,c,d] of f.rects.slice(0,i))
      assert.ok(x+w<=a || a+c<=x || y+h<=b || b+d<=y, 'caption collision')
  }
}
if (process.argv.includes('--preview')) {
  const page = readFileSync(new URL('march.html', import.meta.url), 'utf8')
  const data = JSON.stringify(frames).replaceAll('<', '\\u003c')
  writeFileSync('march-study.html', page.replace('/*FRAMES*/[]', () => data), { flag: 'wx' })
}
if (process.argv.includes('--frames')) writeFileSync('march-frames.json', JSON.stringify(frames), { flag: 'wx' })
console.log(JSON.stringify({ views: frames.length, pins: frames.reduce((n,f) => n + f.rects.length,0),
  raw: frames.reduce((n,f) => n + f.raw.length,0), picks: frames.reduce((n,f) => n+f.picked,0), overlaps: 0, plan: proof.planHash, engine: proof.engineHash,
  snapshotBytes: proof.snapshotBytes, fuel: proof.totalFuel }))
