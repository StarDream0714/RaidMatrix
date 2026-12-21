const assert = require('node:assert/strict');
require('../web/fight.js');
const unit = (id, lv = 1) => ({ id, lv });
const cells = rows => Array.from({ length: 6 }, (_, i) => [rows[i]?.[0] ?? null, rows[i]?.[1] ?? null]);
function run(rows, rd = 0, opt = {}) {
  const board = cells(rows), before = JSON.stringify(board);
  const f = Raid.fight(board, rd, opt);
  assert.equal(JSON.stringify(board), before);
  assert.ok(f.events.length > 0);
  assert.ok(f.events.every((e, i) => e.t >= (f.events[i - 1]?.t || 0) && e.enemy >= 0 && e.hp >= 0 && e.hp <= (opt.maxHp ?? 150) && e.shield >= 0));
  assert.ok(f.events.every(e => !e.links || e.links.every(l => l.to >= 0 && l.to < 6 && l.amount >= 0 && ['闪电', '火花', '调和'].includes(l.tag))));
  assert.equal(f.win, f.events.at(-1).enemy === 0 && f.events.at(-1).hp > 0);
  assert.deepEqual(f.stats, f.events.at(-1).totals);
  assert.ok(f.time <= 45);
  return f;
}
const acts = f => f.events.filter(e => e.i === 0);
const hits = f => f.events.filter(e => e.i === -1);
const a0 = f => f.events.find(e => e.i === 0);
const boss = f => f.events.find(e => e.i === -1);
const dot = f => f.events.find(e => e.i === -2);
const start = [[unit(0)], [unit(1)], [unit(2)]];
const r = (rows, id, rd = 0) => run(rows, rd, { relics: [id] });

// 旧12人语义、确定性、原返回结构与不修改入参
assert.ok(run(start).win);
assert.deepEqual(run(start), run(start));
assert.ok(!run(start, 8).win);
assert.ok(!run([[unit(3)]]).win);
const arrow = [[unit(1)]];
assert.ok(run([[unit(1), unit(4)]]).events[0].t < run(arrow).events[0].t);
assert.ok(run([...arrow, [unit(4)]]).events[0].t < run([...arrow, null, [unit(4)]]).events[0].t);
assert.ok(run([[unit(1, 2)]]).events[0].dmg > run(arrow).events[0].dmg);
assert.ok(run([[unit(1), unit(0)]]).events[0].shield > 0);
assert.ok(run([[unit(1), unit(1)]]).events.some(e => e.i === -2));

// 冰巫：每名主/辅只常驻叠加1次，不再随行动无限叠
const ice = run([[unit(7), unit(7)], null, null, [null, unit(7)]]);
assert.ok(hits(ice).length > 2);
assert.ok(hits(ice).every((e, i) => e.t === (i + 1) * 4 && e.tag === '黏液撞击'));

// 遗物0..15
assert.equal(a0(run([[unit(2, 1)]])).dmg, 12);
assert.equal(a0(r([[unit(2, 1)]], 0)).dmg, 16);
assert.deepEqual(acts(run([[unit(1), unit(0)]])).slice(0, 2).map(e => e.t), [1.4, 2.8]);
assert.deepEqual(acts(r([[unit(1), unit(0)]], 1)).slice(0, 2).map(e => e.t), [1.2, 2.4]);
assert.equal(a0(r([[unit(2, 1)], null, null, [null, unit(0, 1)]], 2)).dmg, 13);
assert.equal(a0(r([[unit(2, 1)]], 3)).dmg, 27);
assert.equal(a0(run([[unit(1), unit(0)], null, null, [null, unit(3)]])).shield, 5);
assert.equal(a0(r([[unit(1), unit(0)], null, null, [null, unit(3)]], 4)).shield, 29);
assert.equal(a0(run([[unit(0, 1)]])).dmg, 6);
assert.equal(a0(r([[unit(0, 1)]], 5)).dmg, 10);
const h6 = r([[unit(1), unit(3)]], 6);
assert.equal(a0(run([[unit(1), unit(3)]])).dmg, 4);
assert.equal(a0(h6).dmg, 7);
assert.equal(a0(h6).totals[0].heal, 0);
assert.equal(dot(run([[unit(8, 1)]])).hp, 132);
assert.equal(dot(r([[unit(8, 1)]], 7)).hp, 133);
assert.equal(dot(run([[unit(2, 1)]])).dmg, 1);
assert.equal(dot(r([[unit(2, 1)]], 8)).dmg, 2);
assert.ok(!acts(run([[unit(1)]])).some(e => e.t === 16.4));
assert.ok(acts(r([[unit(1)]], 9)).some(e => e.t === 16.4));
assert.equal(a0(r([[unit(2, 1)]], 10)).dmg, 12);
assert.equal(a0(r([[unit(2, 1)], null, null, [null, unit(7, 1)]], 10)).dmg, 15);
const a11 = acts(r([[unit(1)]], 11));
assert.equal(acts(run([[unit(1)]])).slice(0, 8)[7].dmg, 4);
assert.equal(a11[6].dmg, 4);
assert.equal(a11[7].dmg, 8);
assert.equal(a0(run([[unit(2, 2)]])).dmg, 18);
assert.equal(a0(r([[unit(2, 2)]], 12)).dmg, 20);
assert.equal(a0(r([[unit(2, 1)]], 12)).dmg, 12);
assert.equal(a0(run([[unit(1), unit(0)]])).shield, 5);
assert.equal(a0(r([[unit(1), unit(0)]], 13)).shield, 7);
assert.equal(boss(run([[unit(1)]])).enemy, 212);
assert.equal(boss(r([[unit(1)]], 14)).enemy, 197);
const r15a = run([[unit(1)]], 8), r15b = r([[unit(1)]], 15, 8);
assert.equal(hits(r15a)[2].hp, 0);
assert.equal(hits(r15b)[2].hp, 50);
assert.ok(r15b.time > r15a.time);

// 队长天赋0..3
assert.equal(a0(run([[unit(1)]])).shield, 0);
assert.equal(a0(run([[unit(1)]], 0, { captain: 0 })).shield, 20);
const c1 = [[unit(1), unit(4)], [unit(4)], null, [unit(4)]];
assert.equal(run(c1).events[0].t, 0.9);
assert.equal(run(c1, 0, { captain: 1 }).events[0].t, 0.1);
assert.equal(dot(run([[unit(2, 1)]], 0, { captain: 2 })).dmg, 2);
assert.equal(a0(run([[unit(3)]])).shield, 0);
assert.equal(a0(run([[unit(3)]], 0, { captain: 3 })).shield, 9);

// 新英雄12..17
assert.equal(dot(run([[unit(1), unit(12)]])).dmg, 1);
const det = acts(run([[unit(12, 1)], [unit(2, 1)]]));
assert.equal(det[1].t, 5.6);
assert.equal(det[1].dmg, 8);
assert.equal(det[1].tag, '焰爆');
assert.equal(a0(run([[unit(13, 1)]])).dmg, 6);
const pal = a0(run([[unit(13, 1)]], 0, { captain: 0 }));
assert.equal(pal.dmg, 14);
assert.equal(pal.shield, 15);
assert.equal(acts(run([[unit(1), unit(13)]]))[1].shield, 12);
assert.equal(dot(run([[unit(14, 1)]])).dmg, 1);
assert.equal(acts(run([[unit(14, 1)]]))[1].hp, 136);
assert.equal(dot(run([[unit(1), unit(14)]])).dmg, 1);
assert.equal(a0(run([[unit(15, 1)]])).dmg, 28);
assert.equal(a0(run([[unit(15, 1), unit(1)]])).dmg, 14);
assert.deepEqual(acts(run([[unit(1), unit(15)]])).slice(0, 2).map(e => e.t), [1.2, 2.4]);
assert.equal(a0(run([[unit(16, 1)]])).hp, 140);
assert.equal(a0(run([[unit(16, 1)]])).dmg, 18);
assert.equal(acts(run([[unit(1), unit(16)]])).find(e => e.t === 15.4).hp, 61);
assert.equal(acts(run([[unit(1)]])).find(e => e.t === 15.4).hp, 60);
assert.equal(a0(run([[unit(17, 1)]])).dmg, 6);
assert.equal(a0(run([[unit(17, 1), unit(0)], null, null, [null, unit(3)]])).dmg, 14);
const mech = acts(run([[unit(1), unit(17)]]));
assert.equal(mech[2].dmg, 4);
assert.equal(mech[3].dmg, 12);

// 9场首领、3幕、精英、DPS/HPs与relics导出
assert.equal(Raid.bosses.length, 9);
assert.deepEqual(Raid.bosses.map(b => b.hp), [220, 390, 680, 795, 960, 1080, 1320, 1540, 1550]);
assert.deepEqual(Raid.bosses.map(b => b.dps), [6, 9, 14, 12, 13, 16, 16, 18, 18]);
assert.deepEqual([0, 1, 2, 5, 7, 8].map(i => Raid.bosses[i].name), ['苔原史莱姆', '狼王', '石像守卫', '幽影女王', '熔岩巨像', '赤焰古龙']);
assert.ok([3, 4, 6].every(i => Raid.bosses[i].name && Raid.bosses[i].hint));
const e1 = Raid.enemy(1, true), e4 = Raid.enemy(4, true), e7 = Raid.enemy(7, true);
assert.deepEqual([e1.hp, e4.hp, e7.hp], [488, 1200, 1925]);
assert.deepEqual([e1.dmg, e4.dmg, e7.dmg], [28, 33, 76]);
assert.ok([e1, e4, e7].every(e => e.hint.startsWith('精英·') && e.hint.includes(String(e.dmg))));
assert.equal(Raid.enemy(0, true).hp, 220);
assert.ok(!Raid.enemy(0, true).hint.startsWith('精英'));
assert.ok(Raid.enemy(7).hint.includes('其中21点无视护盾'));
assert.equal(hits(run([[unit(1)]], 1))[0].hp, 128);
assert.equal(hits(run([[unit(1)]], 1, { elite: true }))[0].hp, 122);
assert.equal(Raid.relics.length, 16);
assert.ok(Raid.relics.every(x => Array.isArray(x) && x.length === 2 && x[0] && x[1]));
assert.equal(Raid.relics[0][1], '无支援主战直接伤害+35%');
assert.ok(Raid.relics[13][1].includes('+1'));

// 经济遗物16..19不影响战斗；fast不生成事件但结果一致
assert.deepEqual(run([[unit(2, 1)]], 0, { relics: [16, 17, 18, 19] }), run([[unit(2, 1)]]));
const heavy = [[unit(16, 2), unit(12, 1)], [unit(2, 2), unit(3, 1)], [unit(15, 1)], [unit(13, 1), unit(0, 1)], [unit(17, 1), unit(14, 1)], [unit(9, 1)]];
const ho = { captain: 3, relics: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15], elite: true };
const full = run(heavy, 4, ho);
const quick = Raid.fight(cells(heavy), 4, { ...ho, fast: true });
assert.ok(full.events.length > 0);
assert.deepEqual(quick.events, []);
assert.equal(quick.win, full.win);
assert.equal(quick.time, full.time);
assert.deepEqual(quick.stats, full.stats);

// v0.10 位置主战、监听连锁、难度、maxHp与队长4/6
assert.deepEqual([0, 1, 2, 3, 4, 5].map(Raid.near), [[3, 1], [4, 0, 2], [5, 1], [0, 4], [1, 3, 5], [2, 4]]);
assert.ok(!Raid.heroes[3].main.includes('150') && !Raid.heroes[14].main.includes('150'));
assert.ok(Raid.heroes[7].main.includes('相邻主战@hit+4%×(Lv+1)'));
assert.equal(Raid.heroes[15].sub, '喝彩：主战@fast+10%×(Lv+1)');
assert.ok(Raid.heroes[17].main.includes('相邻主战合并时，较低者每级使本局@hit+2'));

// 7冰巫光环（含竖向相邻/非相邻/仅支援）、5刺客角落、15决斗家空位与支援改版
assert.equal(a0(run([[unit(2)], [unit(7)]])).dmg, 13);
assert.equal(run([null, [unit(2)], null, null, [unit(7)]]).events.find(e => e.i === 1).dmg, 13);
assert.equal(a0(run([[unit(2)], null, [unit(7)]])).dmg, 12);
assert.equal(a0(run([[unit(2)], null, null, [null, unit(7)]])).dmg, 12);
assert.equal(a0(run([[unit(5)]])).dmg, 16);
assert.equal(run([null, [unit(5)]]).events.find(e => e.i === 1).dmg, 12);
assert.equal(a0(run([[unit(1), unit(5)]])).dmg, 4);
assert.equal(a0(run([[unit(15)]])).dmg, 28);
assert.equal(a0(run([[unit(15), unit(1)]])).dmg, 14);
assert.equal(a0(run([[unit(15)], [unit(0)]])).dmg, 24);
assert.equal(run([[unit(1), unit(15)]], 0).events[0].t, 1.2);
assert.equal(run([[unit(1), unit(15)], [unit(4)]], 0).events[0].t, 1.0);

// 17机械师power、10雷术师监听合计3次
assert.equal(a0(run([[{ id: 17, lv: 1, power: 5 }]])).dmg, 11);
assert.equal(a0(run([[unit(10)], [unit(1)]])).dmg, 6);
const z = run([[unit(10)], [unit(1)]]);
const ze = z.events.find(e => e.i === 1 && e.t === 4.2);
assert.equal(ze.dmg, 4);
assert.equal(ze.enemy, 190);
assert.deepEqual(ze.links, [{ to: 0, tag: '闪电', amount: 12 }]);
assert.equal(ze.totals[0].dmg, 18);
const z2 = run([[unit(1)], [unit(10)], [unit(2)]]);
const z2e = z2.events.find(e => e.i === 2 && e.t === 2.8);
assert.deepEqual(z2e.links, [{ to: 1, tag: '闪电', amount: 12 }]);
assert.equal(z2e.enemy, 182);

// 12焰舞者火花、14炼金师调和、支援不独立监听、每次每邻居只一次
const sp = run([[unit(12)], [unit(2)]]);
const se = sp.events.find(e => e.i === 1 && e.t === 2.8);
assert.equal(se.dmg, 12);
assert.equal(se.enemy, 196);
assert.deepEqual(se.links, [{ to: 0, tag: '火花', amount: 6 }]);
assert.equal(se.totals[0].dmg, 12);
const si = run([[unit(12)], [unit(1), unit(12)]]);
const sie = si.events.find(e => e.i === 1 && e.t === 1.4);
assert.equal(sie.enemy, 210);
assert.deepEqual(sie.links, [{ to: 0, tag: '火花', amount: 6 }]);
const once = run([[unit(12)], [unit(2), unit(12)]]);
const oe = once.events.find(e => e.i === 1 && e.t === 2.8);
assert.equal(oe.links.length, 1);
assert.deepEqual(oe.links, [{ to: 0, tag: '火花', amount: 6 }]);
assert.equal(oe.enemy, 196);
const sn = run([[unit(12)], null, [unit(2)]]);
assert.ok(sn.events.every(e => !e.links || e.links.length === 0));
const np = run([[unit(2)], [unit(1), unit(12)]]);
assert.ok(np.events.every(e => !e.links || e.links.length === 0));
const al = run([[unit(14)], [unit(8)]]);
const ae = al.events.find(e => e.i === 1 && e.t === 4.8);
assert.equal(ae.hp, 136);
assert.deepEqual(ae.links, [{ to: 0, tag: '调和', amount: 4 }]);
assert.equal(ae.totals[0].heal, 4);
const ap = run([[unit(14)], [unit(1), unit(1)]]);
const ape = ap.events.find(e => e.i === 1 && e.t === 4.2);
assert.equal(ape.hp, 136);
assert.deepEqual(ape.links, [{ to: 0, tag: '调和', amount: 4 }]);
const ch = run([[unit(12)], [unit(2), unit(14)], [unit(10)], null, [unit(14)], null]);
const che = ch.events.find(e => e.i === 1 && e.t === 2.8);
assert.equal(che.dmg, 12);
assert.equal(che.enemy, 186);
assert.deepEqual(che.links, [{ to: 4, tag: '调和', amount: 0 }, { to: 0, tag: '火花', amount: 6 }]);
assert.equal(che.totals[0].dmg, 12);
assert.equal(che.totals[2].dmg, 6);

// 新队长4/6、难度、maxHp与fast一致
assert.equal(run([[unit(1)]], 0, { captain: 4 }).events[0].t, 1.3);
assert.equal(a0(run([[unit(2)]], 0, { captain: 6 })).dmg, 13);
const d1 = Raid.enemy(0, false, 1);
assert.equal(d1.hp, 238);
assert.equal(d1.dmg, 19);
assert.ok(d1.hint.includes('造成19伤害'));
const d2 = Raid.enemy(1, true, 2);
assert.equal(d2.hp, 566);
assert.equal(d2.dmg, 30);
assert.ok(d2.hint.startsWith('精英·') && d2.hint.includes('造成30伤害'));
const d7 = Raid.enemy(7, false, 5);
assert.equal(d7.hp, 2156);
assert.equal(d7.dmg, 76);
assert.equal(d7.pierce, 27);
assert.ok(d7.hint.includes('其中27点无视护盾'));
assert.throws(() => Raid.enemy(0, false, 6), RangeError);
assert.throws(() => Raid.enemy(0, false, -1), RangeError);
assert.throws(() => Raid.enemy(0, false, 1.5), RangeError);
const fd = run([[unit(1)]], 0, { difficulty: 1 });
assert.equal(boss(fd).enemy, 230);
assert.equal(hits(fd)[0].hp, 131);
assert.equal(a0(run([[unit(0)]], 0, { maxHp: 200 })).hp, 200);
assert.equal(acts(run([[unit(3)]], 0, { maxHp: 300 }))[1].hp, 300);
const chainBoard = [[unit(12, 2)], [unit(2, 2), unit(14, 1)], [unit(10, 1)], [unit(7, 1)], [unit(14, 1)], [unit(5, 1)]];
const chainOpt = { difficulty: 2, maxHp: 180, captain: 4, relics: [0, 2, 3, 4, 6, 8, 10, 11, 12] };
const cf = run(chainBoard, 3, chainOpt);
const cq = Raid.fight(cells(chainBoard), 3, { ...chainOpt, fast: true });
assert.deepEqual(cq.events, []);
assert.equal(cq.win, cf.win);
assert.equal(cq.time, cf.time);
assert.deepEqual(cq.stats, cf.stats);
assert.ok(cf.events.some(e => e.links && e.links.length > 0));

// 全组合冒烟：18×18英雄对×9首领（fast），以及324组带事件不变量
let smoke = 0;
for (let a = 0; a < 18; a++) for (let b = 0; b < 18; b++) {
  run([[unit(a), unit(b)], ...start], (a * 3 + b) % 9);
  for (let rd = 0; rd < 9; rd++) {
    const f = Raid.fight(cells([[unit(a), unit(b)], ...start]), rd, { fast: true });
    assert.deepEqual(f.events, []);
    assert.ok(f.time <= 45);
    smoke++;
  }
}
console.log(`PASS fight v0.11: 18 heroes, 9 bosses, 16 relics, 6 captains, links/difficulty/maxHp/fast; ${smoke} pair×boss smoke + key effect assertions`);