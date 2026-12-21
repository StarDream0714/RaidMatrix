const assert = require('node:assert/strict');
require('../web/fight.js');
const unit = (id, lv = 1) => ({ id, lv });
const cells = rows => Array.from({ length: 6 }, (_, i) => [rows[i]?.[0] ?? null, rows[i]?.[1] ?? null]);
const run = (rows, rd = 0, opt = {}) => Raid.fight(cells(rows), rd, opt);
const r = (rows, id, rd = 0, opt = {}) => run(rows, rd, { relics: [id], ...opt });
const acts = f => f.events.filter(e => e.i === 0);
const ev = (f, i, t) => f.events.find(e => e.i === i && e.t === t);
const KEYS = ['hit', 'fire', 'poison', 'bolt', 'heal', 'guard', 'absorb', 'hurt', 'reflect', 'cost'];
function partsOK(f) {
  assert.ok(f.events.length > 0);
  for (const e of f.events) {
    assert.deepEqual(Object.keys(e.parts), KEYS);
    for (const k of KEYS) assert.ok(Number.isFinite(e.parts[k]) && e.parts[k] >= 0, `${k}@${e.i}:${e.t}`);
  }
}
function fastSame(rows, rd, opt) {
  const real = run(rows, rd, opt), quick = Raid.fight(cells(rows), rd, { ...opt, fast: true });
  assert.deepEqual(quick.events, []);
  assert.equal(quick.win, real.win);
  assert.equal(quick.time, real.time);
  assert.equal(quick.maxHp, real.maxHp);
  assert.deepEqual(quick.stats, real.stats);
  partsOK(real);
  return real;
}

// 接口：旧16件与旧编号不变；9件新规则遗物由经济遗物后接续为20..28
assert.equal(Raid.relics.length, 16);
assert.equal(Raid.relics[0][1], '无支援主战直接伤害+35%');
assert.equal(Raid.relics[15][0], '不灭之心');
assert.equal(Raid.extras.length, 9);
assert.deepEqual(Raid.extras.map(x => x[0]), ['孤王之冠', '双子星', '双生契约', '镜像棱镜', '永燃火种', '熔盾炉', '鲜血圣杯', '逆转沙漏', '黄金诅咒']);
assert.ok(Raid.extras.every(x => Array.isArray(x) && x.length === 2 && x[0] && x[1]));
assert.ok(Raid.extras[0][1].includes('+80') && Raid.extras[4][1].includes('额外叠加 1 层') && Raid.extras[5][1].includes('180%'));
assert.ok(Raid.extras[6][1].includes('250%') && Raid.extras[7][1].includes('-30%') && Raid.extras[8][1].includes('10%'));
assert.ok(Raid.heroes[2].sub.includes('@fire') && Raid.heroes[10].sub.includes('充能') && Raid.heroes[17].sub.includes('基础@hit'));

// parts：每个原事件带固定分类；联动计入，fast 不产生事件与 parts
const base = run([[unit(2, 1)]]);
partsOK(base);
assert.deepEqual(ev(base, 0, 2.8).parts, { hit: 12, fire: 0, poison: 0, bolt: 0, heal: 0, guard: 0, absorb: 0, hurt: 0, reflect: 0, cost: 0 });
assert.equal(ev(base, -2, 3.8).parts.fire, 1);
const pd = run([[unit(8, 1)]]);
assert.equal(ev(pd, -2, 3.4).parts.poison, 1);
const gd = run([[unit(1), unit(0)]]);
assert.deepEqual([ev(gd, 0, 1.4).parts.hit, ev(gd, 0, 1.4).parts.guard, ev(gd, 0, 1.4).shield], [4, 5, 5]);
assert.equal(ev(run([[unit(3)]]), 0, 6).parts.heal, 18);
const healLink = run([[unit(14)], [unit(8)]]);
assert.equal(ev(healLink, 1, 4.8).parts.heal, 4);
assert.deepEqual(ev(healLink, 1, 4.8).links, [{ to: 0, tag: '调和', amount: 4 }]);
const cap0 = run([[unit(1)]], 0, { captain: 0 }), plain = run([[unit(1)]]);
assert.deepEqual([ev(cap0, -1, 3).parts.absorb, ev(cap0, -1, 3).parts.hurt], [18, 0]);
assert.deepEqual([ev(plain, -1, 3).parts.absorb, ev(plain, -1, 3).parts.hurt], [0, 18]);
const thorns = run([[unit(0)]], 0, { captain: 0, relics: [14] });
assert.deepEqual([ev(thorns, -1, 3).parts.absorb, ev(thorns, -1, 3).parts.reflect, ev(thorns, -1, 3).parts.hurt], [18, 17, 0]);
const spark = run([[unit(12)], [unit(2)]]);
assert.deepEqual([ev(spark, 1, 2.8).dmg, ev(spark, 1, 2.8).parts.hit, ev(spark, 1, 2.8).parts.fire], [12, 12, 6]);
assert.deepEqual(ev(spark, 1, 2.8).links, [{ to: 0, tag: '火花', amount: 6 }]);
const detPlain = run([[unit(2, 1)], [unit(12, 1)]]);
assert.deepEqual([ev(detPlain, 1, 2.8).dmg, ev(detPlain, 1, 2.8).parts.hit, ev(detPlain, 1, 2.8).parts.fire], [8, 6, 2]);

// 20 孤王之冠：仅1主战时攻速+100%、生命上限+80，开战回满，结果返回maxHp
const lone = r([[unit(1)]], 20);
assert.equal(lone.maxHp, 230);
assert.equal(ev(lone, 0, 0.7).hp, 230);
assert.equal(acts(lone)[0].t, 0.7);
assert.equal(r([[unit(1), unit(0)]], 20).maxHp, 230);
const duo20 = r([[unit(1)], [unit(1)]], 20);
assert.equal(duo20.maxHp, 150);
assert.equal(acts(duo20)[0].t, 1.4);
const custom20 = r([[unit(1)]], 20, 0, { maxHp: 200 });
assert.deepEqual([custom20.maxHp, acts(custom20)[0].hp], [280, 280]);
assert.equal(run([[unit(1)]]).maxHp, 150);

// 21 双子星：恰好2主战共享支援；同一来源只生效一次；不递归
const two = [[unit(1), unit(0, 2)], [unit(2)]];
assert.equal(ev(r(two, 21), 1, 2.8).parts.guard, 7);
assert.equal(ev(r(two, 21), 1, 2.8).totals[1].shield, 7);
assert.equal(ev(run(two), 1, 2.8).parts.guard, 0);
const same21 = [[unit(1), unit(0, 1)], [unit(2), unit(0, 2)]];
assert.equal(ev(r(same21, 21), 1, 2.8).parts.guard, 12);
assert.equal(ev(r(same21, 21), 1, 2.8).totals[1].shield, 12);
assert.equal(ev(r(same21, 21), 1, 2.8).parts.hit, 24)
const share6 = [[unit(1), unit(6, 1)], [unit(2)]];
assert.equal(ev(r(share6, 21), 1, 2.8).dmg, 14);
assert.equal(ev(run(share6), 1, 2.8).dmg, 12);
const three21 = [[unit(1), unit(0, 2)], [unit(2)], [unit(3)]];
assert.equal(ev(r(three21, 21), 1, 2.8).parts.guard, 0);

// 22 双生契约：相邻同名按最高相邻原始等级的一半向上取整，不用加成后的等级
const adj22 = r([[unit(2, 1)], [unit(2, 3)]], 22);
assert.deepEqual([ev(adj22, 0, 2.8).dmg, ev(adj22, 1, 2.8).dmg], [24, 30]);
assert.deepEqual([ev(run([[unit(2, 1)], [unit(2, 3)]]), 0, 2.8).dmg, ev(run([[unit(2, 1)], [unit(2, 3)]]), 1, 2.8).dmg], [12, 24]);
assert.equal(ev(r([[unit(2, 1)], null, [unit(2, 3)]], 22), 0, 2.8).dmg, 12);
const best22 = r([[unit(2, 2)], [unit(2, 1)], [unit(2, 5)]], 22);
assert.deepEqual([0, 1, 2].map(i => ev(best22, i, 2.8).dmg), [24, 30, 42]);
const chain22 = r([[unit(2, 10)], [unit(2, 1)], [unit(2, 1)]], 22);
assert.deepEqual([0, 1, 2].map(i => ev(chain22, i, 2.8).dmg), [72, 42, 18]);
assert.equal(ev(r([[unit(2, 1)], [unit(3, 3)]], 22), 0, 2.8).dmg, 12);

// 23 镜像棱镜：只传右侧，半级向上取整，与21去重，不递归
const right23 = [[unit(1), unit(0, 3)], [unit(2)]];
assert.deepEqual([ev(r(right23, 23), 1, 2.8).parts.guard, ev(run(right23), 1, 2.8).parts.guard], [7, 0]);
const both23 = [[unit(1), unit(0, 2)], [unit(2)]];
assert.equal(ev(r(both23, 23), 1, 2.8).parts.guard, 5);
assert.equal(ev(run(both23, 0, { relics: [21, 23] }), 1, 2.8).parts.guard, 7);
const below23 = [[unit(1), unit(0, 1)], null, null, [unit(2)]];
assert.equal(ev(r(below23, 23), 3, 2.8).parts.guard, 0);
const left23 = [[unit(2)], [unit(1), unit(0, 1)]];
assert.equal(ev(r(left23, 23), 0, 2.8).parts.guard, 0);
const chain23 = [[unit(1), unit(0, 1)], [unit(2)], [unit(1)]];
assert.equal(ev(r(chain23, 23), 2, 1.4).parts.guard, 0);
assert.equal(ev(r(chain23, 23), 1, 2.8).parts.guard, 5);

// 火毒跨越旧持续窗口，引爆不清层，永燃火种每次多一层
assert.equal(ev(base,-2,6.8).parts.fire,2)
assert.equal(ev(pd,-2,9.4).parts.poison,3)
const burn24=r([[unit(2)]],24)
assert.equal(ev(burn24,-2,6.8).parts.fire,4)
const det24=r([[unit(2)],[unit(12)]],24)
assert.deepEqual([ev(det24,1,2.8).parts.fire,ev(det24,-2,3.8).parts.fire],[3,2])
assert.equal(ev(det24,1,5.6).fire,4)

// 25 熔盾炉：每5秒消耗全部护盾造成180%伤害，新事件 i=-3
const furnace = r([[unit(0, 1)]], 25, 0, { captain: 0 });
const fe = ev(furnace, -3, 5);
assert.deepEqual([fe.dmg, fe.shield, fe.enemy, fe.parts.hit, fe.parts.cost, fe.totals[0].dmg], [22, 0, 190, 22, 12, 30]);
assert.ok(furnace.events.filter(e => e.i === -3).every(e => e.t % 5 === 0));
assert.ok(!r([[unit(1)]], 25).events.some(e => e.i === -3));

// 26 鲜血圣杯：按实际自损生命的250%反击；护盾消耗不触发
const blood = r([[unit(16, 1)]], 26);
const be = acts(blood)[0];
assert.deepEqual([be.dmg, be.hp, be.parts.hit, be.parts.reflect, be.parts.cost], [43, 140, 18, 25, 10]);
assert.equal(acts(run([[unit(16, 1)]]))[0].dmg, 18);
const lowBlood = r([[unit(16, 1)]], 26, 0, { maxHp: 5 });
assert.deepEqual([acts(lowBlood)[0].dmg, acts(lowBlood)[0].parts.cost, acts(lowBlood)[0].parts.reflect], [28, 4, 10]);
const pal = r([[unit(13, 1)]], 26, 0, { captain: 0 });
assert.deepEqual([acts(pal)[0].dmg, acts(pal)[0].parts.cost, acts(pal)[0].parts.reflect], [14, 5, 0]);

// 27 逆转沙漏：全队初始攻速-30%，每次自身行动累计+8%
assert.deepEqual(acts(r([[unit(1)]], 27)).slice(0, 5).map(e => e.t), [2, 3.8, 5.4, 6.9, 8.3]);
assert.deepEqual(acts(run([[unit(1)]])).slice(0, 5).map(e => e.t), [1.4, 2.8, 4.2, 5.6, 7]);

// 28 黄金诅咒：每持有1金直接伤害+10%，不作用于持续伤害
const g10 = run([[unit(2, 1)]], 0, { relics: [28], gold: 10 });
assert.deepEqual([ev(g10, 0, 2.8).dmg, ev(g10, 0, 2.8).parts.hit, ev(g10, -2, 3.8).parts.fire], [24, 24, 1]);
assert.equal(run([[unit(2, 1)]], 0, { relics: [28] }).events[0].dmg, 12);
assert.equal(run([[unit(2, 1)]], 0, { relics: [28], gold: 100 }).events[0].dmg, 132);
assert.equal(run([[unit(2, 1)]], 0, { gold: 100 }).events[0].dmg, 12);

// 支援改版：火法师每动点燃2秒，雷术师每3动给相邻雷术师充能，机械师每4动成长
const fireSup = run([[unit(1), unit(2, 1)]]);
assert.equal(ev(fireSup, 0, 1.4).dmg, 4);
assert.equal(ev(fireSup, -2, 2.4).parts.fire, 1);
assert.equal(ev(fireSup, 0, 2.8).dmg, 5);
assert.ok(!run([[unit(1)]]).events.some(e => e.i === -2));
const thunder = run([[unit(1), unit(10, 1)], [unit(10, 1)]]);
const t42 = ev(thunder, 0, 4.2);
assert.deepEqual([t42.dmg, t42.parts.hit, t42.parts.bolt], [16, 16, 12]);
assert.deepEqual(t42.links, [{ to: 1, tag: '闪电', amount: 12 }]);
assert.deepEqual([ev(thunder, 0, 7).parts.bolt, ev(thunder, 0, 8.4).parts.bolt, ev(thunder, 0, 8.4).dmg, ev(thunder, 0, 9.8).parts.bolt], [12, 0, 16, 12]);
assert.deepEqual(acts(run([[unit(1), unit(17, 1)]])).slice(0, 9).map(e => e.dmg), [4, 4, 4, 12, 8, 8, 8, 16, 12]);

// fast一致性与新遗物组合冒烟
const allNew = [20, 21, 22, 23, 24, 25, 26, 27, 28], captains = [0, 1, 2, 3, 4, 6];
const smoke = [
  [[unit(1), unit(0, 1)]],
  [[unit(1, 2), unit(6, 1)], [unit(2, 1), unit(12, 1)]],
  [[unit(16, 2), unit(12, 1)], [unit(2, 2), unit(3, 1)], [unit(15, 1)], [unit(13, 1), unit(0, 1)], [unit(17, 1), unit(14, 1)], [unit(9, 1)]]
];
for (const board of smoke) for (let rd = 0; rd < 9; rd++) {
  fastSame(board, rd, { relics: allNew, gold: 7, captain: captains[rd % 6], maxHp: 165, elite: rd % 3 === 1, difficulty: rd % 6 });
}
fastSame(smoke[2], 4, { relics: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, ...allNew], gold: 7, captain: 3, maxHp: 180, elite: true, difficulty: 2 });
console.log('PASS rules11: extras 20..28, parts, support changes, fast parity; 27 all-new relic smoke + heavy run');
