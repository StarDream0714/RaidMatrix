'use strict'
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const vm = require('node:vm')

const N = 240
const root = path.join(__dirname, '..')
const read = f => fs.readFileSync(path.join(root, f), 'utf8')
const fightSrc = read('web/fight.js'), teamSrc = read('web/team.js'), simSrc = read('tests/sim.cjs')
const TWIN = 'm.lv + (twins ? 2 : 0)'
assert.equal(fightSrc.split(TWIN).length, 2, '双子星目标片段应唯一')

function realm(gain) {
  const ctx = vm.createContext({ console })
  vm.runInContext(gain === 2 ? fightSrc : fightSrc.replace(TWIN, `m.lv + (twins ? ${gain} : 0)`), ctx, { filename: 'fight.js' })
  vm.runInContext(teamSrc, ctx, { filename: 'team.js' })
  ctx.require = () => {}
  ctx.module = { exports: {} }
  vm.runInContext(simSrc, ctx, { filename: 'sim.cjs' })
  return { Camp: ctx.Camp, Raid: ctx.Raid, sim: ctx.module.exports }
}
const A = realm(2), B = realm(1)

// 直接验证 A 的 +2 与 B 的 +1 只作用于“2主2援”的2名主战；1名支援不触发。
const mains = [{ id: 0, lv: 3 }, { id: 1, lv: 2 }]
const sups = [{ id: 2, lv: 1 }, { id: 8, lv: 1 }]
assert.deepEqual(A.Raid.levels(mains, sups, new Set([21])), [5, 4])
assert.deepEqual(B.Raid.levels(mains, sups, new Set([21])), [4, 3])
assert.deepEqual(B.Raid.levels(mains, sups.slice(1), new Set([21])), [3, 2])
const twinBoard = [[{ id: 2, lv: 1 }, { id: 3, lv: 1 }], [{ id: 1, lv: 1 }, { id: 0, lv: 1 }], ...Array.from({ length: 4 }, () => [null, null])]
const firstHit = R => R.Raid.fight(twinBoard, 0, { relics: [21] }).events.find(e => e.i === 0).dmg
assert.deepEqual([firstHit(A), firstHit(B)], [24, 18])
console.log('目标收益: 2主2援时 A 主战等级 +2 / B +1；同板火法首击 A 24 / B 18（1名支援时 12）')

// 复用现有 sim.cjs 的购买策略；A/B 使用相同种子与相同起点。
const groups = [
  ['双子星·盾骑', 1, 0, 21, true],
  ['双子星·火法', 7, 2, 21, true],
  ['双子星·游侠', 3, 1, 21, true],
  ['双子星·牧师', 4, 3, 21, true],
  ['黄金诅咒·游侠留钱', 5, 1, 28, false],
  ['毒速', 3, 1, null, false],
  ['火舞', 2, 2, null, false],
  ['独行', 5, 1, null, false],
  ['叠级', 7, 2, null, false]
]
const seedsFor = (c, rule) => {
  const out = []
  for (let i = 0; out.length < N; i++) {
    const seed = 1 + (i + 17) * 7919
    if (rule == null || A.Camp.start(c, seed).options[0] === rule) out.push(seed)
  }
  return out
}
const runGroup = (X, g, seeds) => {
  const tri = [0, 0, 0], opt = { captain: g[2] }
  let formed = 0, current = 0
  if (g[3] != null) opt.rule = g[3]
  if (g[4]) opt.before = s => {
    if (s.round === 8 && s.board.filter(x => x[0]).length === 2 && s.board.filter(x => x[1]).length === 2) current = 1
  }
  for (const seed of seeds) {
    current = 0
    const r = X.sim.run(g[1], seed, true, false, null, opt)
    formed += current
    for (let k = 0; k < 3; k++) if (r.wins >= 3 * (k + 1)) tri[k]++
  }
  return { tri, formed }
}

console.log(`每组 ${N} 局；A=原+2，B=+1；固定种子、A/B同起点、普通路线、2次重整；A/B为过3/6/9战累计；成型=第9战前恰好2主2援`)
console.log('策略\t购买方案\t成型A→B\tA三幕\tB三幕\t末幕差')
for (const g of groups) {
  const seeds = seedsFor(g[2], g[3])
  const a = runGroup(A, g, seeds), b = runGroup(B, g, seeds)
  const plan = A.sim.plans[g[1]][0]
  console.log(`${g[0]}\tP${g[1]}${plan}${g[3] != null ? ` 首遗物${g[3]}` : ''}\t${g[4] ? a.formed + '→' + b.formed : '—'}\t${a.tri.join('/')}\t${b.tri.join('/')}\t${b.tri[2] - a.tri[2]}`)
}

// 审计：用固定探针逐一确认 18 主战、18 支援、29 遗物不是死条目；不改规则。
const R = A.Raid
const U = (id, lv = 1) => ({ id, lv })
const B6 = rows => Array.from({ length: 6 }, (_, i) => [rows[i]?.[0] ?? null, rows[i]?.[1] ?? null])
const sig = (rows, rd, opt) => JSON.stringify(R.fight(B6(rows), rd, { fast: true, ...opt }))
const empty = [[null, null]]
const mainOpts = [{}, { maxHp: 80 }, { relics: [21] }, { maxHp: 300 }]

let mainOK = 0
for (let h = 0; h < R.heroes.length; h++) {
  let active = false, scales = false
  for (const rd of [0, 3, 7, 8]) for (const o of mainOpts) {
    const one = sig([[U(h, 1)]], rd, o), two = sig([[U(h, 2)]], rd, o)
    if (one !== sig(empty, rd, o)) active = true
    if (one !== two) scales = true
  }
  assert.ok(active && scales, `主战${h}无可观测行动或等级无影响`)
  mainOK++
}

const supportExtras = [
  [],
  [[U(2, 3), U(8, 2)]],
  [[U(16, 2), U(14, 2)], [U(10, 2), U(12, 2)]],
  [[U(3, 2), U(2, 2)], [U(8, 2), U(14, 2)]]
]
const supportOpts = [{}, { maxHp: 50 }, { maxHp: 400, difficulty: 5 }, { captain: 3, maxHp: 300, relics: [4, 7, 9, 15, 26] }, { captain: 0, relics: [20, 24, 28], gold: 10, maxHp: 200 }]
let supportOK = 0
for (let h = 0; h < R.heroes.length; h++) {
  let active = false
  scan: for (let m = 0; m < R.heroes.length; m++) for (const lv of [1, 3, 5]) for (const rd of [0, 3, 5, 8]) for (const o of supportOpts) for (const extra of supportExtras) {
    if (sig([[U(m, lv), U(h, 2)], ...extra], rd, o) !== sig([[U(m, lv), null], ...extra], rd, o)) { active = true; break scan }
  }
  assert.ok(active, `支援${h}无可观测效果`)
  supportOK++
}

const combatRelics = [...Array.from({ length: 16 }, (_, i) => i), ...Array.from({ length: 9 }, (_, i) => 20 + i)]
const relicBoards = [
  [[U(0, 3), U(3, 2)]],
  [[U(2, 3), U(0, 2)], [U(8, 3), U(14, 2)], [U(12, 3), U(2, 2)], [U(16, 3), U(7, 2)], [U(10, 2), U(10, 2)], [U(15, 2), U(17, 2)]],
  [[U(2, 3), U(0, 2)], [U(2, 3), U(3, 2)]],
  [[U(1, 2), U(0, 3)], [U(2, 3), null]],
  [[U(1, 1)]],
  [[U(8, 3), U(1, 2)], [U(14, 3), U(2, 2)], [U(2, 3), U(3, 2)], [U(0, 3), U(0, 2)], [U(12, 2), U(8, 2)], [U(17, 2), U(10, 2)]]
]
const relicOpts = [{}, { maxHp: 300 }, { maxHp: 50 }, { gold: 10, maxHp: 300 }, { captain: 4, maxHp: 300 }]
let relicOK = 0
for (const id of combatRelics) {
  let active = false
  scan: for (const b of relicBoards) for (const rd of [0, 3, 5, 7, 8]) for (const o of relicOpts) {
    if (sig(b, rd, { ...o, relics: [id] }) !== sig(b, rd, o)) { active = true; break scan }
  }
  assert.ok(active, `遗物${id}无可观测战斗效果`)
  relicOK++
}

const opener = (slot, id) => {
  for (let seed = 1; ; seed++) {
    const s = A.Camp.start(0, seed)
    if (s.options[slot] === id) return s
  }
}
for (const id of [16, 17, 18, 19]) {
  const s = opener(2, id), before = s.board[0][0].lv
  assert.ok(A.Camp.choose(s, 2))
  if (id === 16) assert.equal(A.Camp.income(s), 7)
  if (id === 17) assert.equal(A.Camp.fee(s), 0)
  if (id === 18) assert.equal(s.board[0][0].lv, before + 2)
  if (id === 19) assert.equal(A.Camp.price(s), 1)
  relicOK++
}
assert.equal(R.heroes.length, 18)
assert.equal(A.Camp.relics.length, 29)
assert.equal(relicOK, 29)
console.log(`审计: 主战 ${mainOK}/18、支援 ${supportOK}/18、遗物 ${relicOK}/29 均有可观测效果；未发现整项不可触发或明显无效。`)
