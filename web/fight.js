(function (root) {
  'use strict';

  // 1 tick = 0.1s；同一时刻顺序：主战按格0..5 → 熔盾炉(i=-3) → DOT(i=-2) → 敌人(i=-1)。
  // Lv加成：×(Lv+1)在Lv1为2份，每升1级+1份；增伤/攻速/灼烧加成按加算叠加。
  // 攻速+x%即冷却÷(1+x)；敌人冷却×(1+减速)；45秒到时判负；全程无递归。
  // 主战直伤加成只作用于直接伤害；焰舞者引爆不会消耗灼烧。
  // 遗物5/6附加伤害记给当次行动格，遗物14反伤记给首个主战格；熔盾炉记给首个主战格；开局盾不计入stats。
  // 事件dmg：主战(含附加)/DOT/熔盾炉为实际伤害，敌人攻击为原始伤害；fast=true时不生成事件与parts。
  // 事件parts：本事件实际效果总量，缺省全0。hit=直伤与附加伤害，fire=灼烧/引爆/火花，poison=中毒，bolt=闪电，
  // heal=实际治疗，guard=获得护盾，absorb=护盾吸收，hurt=敌人造成的生命损失，reflect=反击/荆棘/圣杯，cost=自损生命或消耗护盾。
  // 遗物20..28为战斗规则遗物；旧16件与旧编号不变。双生契约按原始等级计算，支援共享不递归。
  const LIMIT = 450;
  const near = i => [i - 3, i + 3, i % 3 ? i - 1 : -1, i % 3 < 2 ? i + 1 : -1].filter(k => k >= 0 && k < 6);
  const freeze = list => Object.freeze(list.map(item => Object.freeze(item)));
  const zeroParts = () => ({ hit: 0, fire: 0, poison: 0, bolt: 0, heal: 0, guard: 0, absorb: 0, hurt: 0, reflect: 0, cost: 0 });
  const addP = (pt, k, v) => { if (pt) pt[k] += v; };
  const HEROES = freeze([
    { name: '盾骑士', cd: 2.6, main: '盾击：@hit3L，获得@guard4L+2。受击时，造成@reflect，数值为抵挡量的6%×(Lv+1)', sub: '援护：每次行动获得@guard2L+1' },
    { name: '游侠', cd: 1.4, main: '连珠：@hit2L。若敌人已中毒，追加@hit1L', sub: '淬毒：每次行动施加@poison半级' },
    { name: '火法师', cd: 2.8, main: '火球：@hit6L，施加@fire等级', sub: '爆燃：每次行动施加@fire半级。敌人已灼烧时，@hit+10%×(Lv+1)' },
    { name: '牧师', cd: 3.0, main: '圣光：恢复@heal7L+4', sub: '祷言：每次行动恢复@heal3L' },
    { name: '吟游诗人', cd: 2.0, main: '战歌：@hit2L。相邻主战@fast+10%×(Lv+1)', sub: '节拍：主战@fast+8%×(Lv+1)' },
    { name: '刺客', cd: 2.2, main: '背刺：@hit6L。敌人生命低于40%时翻倍。在角落时@hit+30%', sub: '致命：敌人生命低于40%时，主战@hit+20%×(Lv+1)' },
    { name: '铁匠', cd: 2.4, main: '锻造：@hit4L。相邻主战@hit+8%×(Lv+1)', sub: '精锻：主战@hit+9%×(Lv+1)' },
    { name: '冰巫', cd: 2.6, main: '冰锥：@hit4L。相邻主战@hit+4%×(Lv+1)，敌人攻击间隔延长8%×(Lv+1)', sub: '霜冻：敌人攻击间隔延长4%×(Lv+1)' },
    { name: '毒师', cd: 2.4, main: '剧毒：@hit3L，施加@poison等级', sub: '蚀骨：敌人已中毒时，主战@hit+10%×(Lv+1)' },
    { name: '狂战士', cd: 2.2, main: '狂斩：@hit5L。小队每损失20点生命，追加@hit1L', sub: '嗜血：按主战@hit的6%×(Lv+1)恢复@heal' },
    { name: '雷术师', cd: 2.6, main: '连锁闪电：@hit3L。相邻主战累计行动3次，追加@bolt6L', sub: '蓄电：每行动3次，追加@hit6L，并为相邻雷术师充能1次' },
    { name: '龙骑士', cd: 3.2, main: '龙枪：@hit7L。每次行动后，本场@hit+5%×(Lv+1)', sub: '龙威：每次行动后，主战本场@hit+4%×(Lv+1)' },
    { name: '焰舞者', cd: 2.8, main: '焰爆：@hit3L，追加当前@fire层数×1.5的火伤。相邻组点燃时追加@fire3L火伤', sub: '引燃：每次行动施加@fire半级' },
    { name: '圣武士', cd: 2.6, main: '圣裁：@hit3L。消耗25%的@guard，追加消耗量×1.5的@hit', sub: '壁垒：每行动2次，获得@guard6L' },
    { name: '炼金师', cd: 2.6, main: '毒雾：@hit2L，施加@poison等级，恢复@heal2L。相邻组施毒时再恢复@heal2L', sub: '毒引：每次行动施加@poison半级，恢复@heal2L' },
    { name: '决斗家', cd: 2.2, main: '决斗：@hit5L。没有支援时翻倍。每个相邻空位使@hit+20%', sub: '喝彩：主战@fast+10%×(Lv+1)' },
    { name: '血术士', cd: 2.8, main: '血祭：消耗@cost10，至少保留1点生命。造成@hit9L', sub: '血契：小队生命低于50%时，按主战@hit的10%×(Lv+1)恢复@heal' },
    { name: '机械师', cd: 2.4, main: '火力：@hit3L。每名支援追加@hit2L。相邻主战合并时，较低者每级使本局@hit+2', sub: '协战：每行动4次，追加@hit4L，此后本场基础@hit+2L' },
    { name: '勇者', cd: 2.4, main: '并肩：@hit4L，每名相邻主战追加@hit2L', sub: '助阵：每次行动每名相邻主战追加@hit1L' }
  ]);
  const RELICS = freeze([
    ['孤军护符', '无支援主战直接伤害+35%'],
    ['协同徽记', '有支援主战攻速+20%'],
    ['百艺纹章', '全队每有1种不同职业，全体直接伤害+4%'],
    ['空位战旗', '每个空主战位使全体直接伤害+25%'],
    ['援护之盾', '每名支援开局提供12点护盾'],
    ['反震核心', '主战行动获得护盾时，造成护盾量40%的伤害'],
    ['圣光棱镜', '每次治疗量（含过量）的50%造成伤害'],
    ['毒息吊坠', '每组施毒者每秒回复1点生命'],
    ['炽焰之心', '灼烧伤害+60%'],
    ['濒死狂怒', '生命半血以下时攻速+40%'],
    ['寒霜王冠', '有冰巫时，全体直接伤害+25%'],
    ['八连战鼓', '全队每第8次主战行动追加一次本次直接伤害'],
    ['成长战刃', '主战每级（从第2级起）直接伤害+10%'],
    ['导师印记', '支援效果按等级+1'],
    ['荆棘护甲', '每次敌人攻击反伤15点'],
    ['不灭之心', '第一次受到致命伤时回复50点生命']
  ]);
  const EXTRAS = freeze([
    ['孤王之冠', '仅1名主战时，攻速+100%，生命上限+80'],
    ['双子星', '仅2名主战时共享支援，配齐2名支援时主战等级+2'],
    ['双生契约', '相邻同名主战获得最高相邻原始等级的一半（向上取整）'],
    ['镜像棱镜', '支援传给右侧主战，等级减半向上取整，光环不重复'],
    ['永燃火种', '每次施加灼烧时额外叠加 1 层'],
    ['熔盾炉', '每5秒消耗全部护盾，造成护盾量180%的伤害'],
    ['鲜血圣杯', '实际自损生命的250%反击'],
    ['逆转沙漏', '全队初始攻速-30%，每次自身行动累计+8%'],
    ['黄金诅咒', '获得3金。每持有1金，直伤+10%']
  ]);
  const DEFS = freeze([
    { name: '苔原史莱姆', hp: 220, cd: 3.0, dps: 6, skill: '黏液撞击' },
    { name: '狼王', hp: 390, cd: 2.4, dps: 9, skill: '连爪', rage: 1.3 },
    { name: '石像守卫', hp: 680, cd: 3.6, dps: 14, skill: '岩崩重击' },
    { name: '幽林妖灵', hp: 795, cd: 3.0, dps: 12, skill: '撕咬', pierce: 0.5 },
    { name: '风暴魔眼', hp: 960, cd: 2.0, dps: 13, skill: '雷霆俯冲', rage: 1.3 },
    { name: '幽影女王', hp: 1080, cd: 3.0, dps: 16, skill: '暗影汲取', drain: 1 / 3 },
    { name: '炽火魔灵', hp: 1320, cd: 2.4, dps: 16, skill: '噬魂', drain: 0.5 },
    { name: '熔岩巨像', hp: 1540, cd: 3.4, dps: 18, skill: '熔岩拳', pierce: 0.35 },
    { name: '赤焰古龙', hp: 1550, cd: 3.0, dps: 18, skill: '龙息', fury: 1.5 }
  ]);
  const ELITE_ROUNDS = [1, 4, 7];
  const roundOK = r => Number.isInteger(r) && r >= 0 && r < DEFS.length;

  function enemy(round, elite = false, difficulty = 0) {
    if (!roundOK(round)) throw new RangeError('round must be an integer in 0..8');
    if (!Number.isInteger(difficulty) || difficulty < 0 || difficulty > 5) throw new RangeError('difficulty must be an integer in 0..5');
    const b = DEFS[round], e = !!(elite && ELITE_ROUNDS.includes(round)), mul = e ? 1.25 : 1;
    const dmg = Math.round(Math.round(b.dps * b.cd) * mul * (1 + 0.05 * difficulty)), pierce = b.pierce ? Math.round(dmg * b.pierce) : 0, heal = b.drain ? Math.round(dmg * b.drain) : 0;
    let hint = (e ? '精英·' : '') + b.skill + '：造成' + dmg + '伤害';
    if (pierce) hint += '，其中' + pierce + '点无视护盾';
    if (heal) hint += '并回复自身' + heal + '生命';
    if (b.rage) hint += '；生命低于一半后攻速+30%';
    if (b.fury) hint += '，半血增伤50%，21秒起翻倍';
    return { name: b.name, hp: Math.round(b.hp * mul * (1 + 0.08 * difficulty)), cd: b.cd, hint, skill: b.skill, dps: b.dps, dmg, pierce, heal, lowSpeed: b.rage || 0, lowDmg: b.fury || 0, elite: e };
  }

  const BOSSES = freeze(DEFS.map((_, i) => enemy(i)));

  function check(board, round) {
    if (!roundOK(round)) throw new RangeError('round must be an integer in 0..8');
    if (!Array.isArray(board) || board.length !== 6) throw new TypeError('board must have 6 cells');
    for (const cell of board) {
      if (!Array.isArray(cell) || cell.length !== 2) throw new TypeError('cell must be [main, support]');
      for (const h of cell) {
        if (h === null) continue;
        if (typeof h !== 'object' || !Number.isInteger(h.id) || h.id < 0 || h.id > 18 || !Number.isInteger(h.lv) || h.lv < 1) {
          throw new RangeError('hero must be {id:0..18, lv:positive integer} or null');
        }
      }
    }
  }

  function levels(M, S, R) {
    const twins = R.has(21) && M.filter(Boolean).length === 2 && S.filter(Boolean).length === 2;
    const lv = M.map(m => m ? m.lv + (twins ? 2 : 0) : 0);
    if (R.has(22)) for (let s = 0; s < 6; s++) {
      const m = M[s];
      if (!m) continue;
      let hi = 0;
      for (const k of near(s)) if (M[k] && M[k].id === m.id) hi = Math.max(hi, M[k].lv);
      if (hi) lv[s] += Math.ceil(hi / 2);
    }
    return lv;
  }

  function fight(board, round, opt = {}) {
    check(board, round);
    opt = opt || {};
    const fast = !!opt.fast, R = new Set(Array.isArray(opt.relics) ? opt.relics : []), cap = opt.captain;
    const boss = enemy(round, !!opt.elite, opt.difficulty ?? 0);
    const M = board.map(c => c[0]), S = board.map(c => c[1]);
    const mains = M.filter(Boolean).length;
    const maxHp = (opt.maxHp ?? 150) + (R.has(20) && mains === 1 ? 80 : 0), max = boss.hp;
    const lv = levels(M, S, R);
    const neighbors = M.map((_, i) => near(i).filter(k => M[k]));
    const kinds = new Set([...M, ...S].filter(Boolean).map(h => h.id));
    const supports = S.filter(Boolean).length, empty = M.filter(h => !h).length;
    const qOf = q => q + 1 + (R.has(13) ? 1 : 0);
    const sup = S.map((p, i) => p ? [{ id: p.id, q: qOf(p.lv), src: i }] : []);
    // 双子星：恰好2主战时互加对方支援；镜像棱镜：向右传半级支援；同一支援格对同一主战只生效一次，不递归。
    if (R.has(21) && mains === 2) {
      const ms = [0, 1, 2, 3, 4, 5].filter(s => M[s]);
      for (const s of ms) {
        const o = ms[0] === s ? ms[1] : ms[0], src = S[o];
        if (src && !sup[s].some(x => x.src === o)) sup[s].push({ id: src.id, q: qOf(src.lv), src: o });
      }
    }
    if (R.has(23)) for (let s = 0; s < 6; s++) {
      const src = S[s], to = s % 3 < 2 ? s + 1 : -1;
      if (!src || !M[s] || to < 0 || !M[to] || sup[to].some(x => x.src === s)) continue;
      sup[to].push({ id: src.id, q: qOf(Math.ceil(src.lv / 2)), src: s });
    }
    const gold = R.has(28) ? Math.max(0, Math.floor(Number(opt.gold) || 0)) : 0;
    const gAmp = (R.has(2) ? 0.04 * kinds.size : 0) + (R.has(3) ? 0.25 * empty : 0) + (R.has(10) && kinds.has(7) ? 0.25 : 0) + (R.has(28) ? 0.10 * gold : 0) + (cap === 6 ? 0.12 : 0);
    const burnMul = 1 + (cap === 2 ? 0.5 : 0) + (R.has(8) ? 0.6 : 0);
    const cnt = [0, 0, 0, 0, 0, 0], amp = [0, 0, 0, 0, 0, 0], spd = [0, 0, 0, 0, 0, 0], next = [0, 0, 0, 0, 0, 0], zap = [0, 0, 0, 0, 0, 0], grow = [0, 0, 0, 0, 0, 0];
    const reflectors = [];
    let slow = 0;
    for (let s = 0; s < 6; s++) {
      const m = M[s], p = S[s];
      if (m && m.id === 7) slow += 0.08 * (lv[s] + 1);
      if (p && p.id === 7) slow += 0.04 * qOf(p.lv); // 冰巫减速是全场光环，只按原支援格计一次
      if (!m) continue;
      let haste = (cap === 4 ? 0.08 : 0) - (R.has(27) ? 0.30 : 0) + (R.has(20) && mains === 1 ? 1 : 0), bonus = 0;
      for (const k of neighbors[s]) {
        if (M[k].id === 4) haste += 0.10 * (lv[k] + 1);
        if (M[k].id === 6) bonus += 0.08 * (lv[k] + 1);
        if (M[k].id === 7) bonus += 0.04 * (lv[k] + 1);
        if (M[k].id === 18 && M[k].cap) haste += 0.15;
      }
      if (m.id === 5 && near(s).length === 2) bonus += 0.30;
      if (m.id === 15) bonus += 0.20 * near(s).filter(k => !M[k]).length;
      for (const x of sup[s]) {
        if (x.id === 4) haste += 0.08 * x.q;
        if (x.id === 6) bonus += 0.09 * x.q;
        if (x.id === 15) haste += 0.10 * x.q;
      }
      if (p) { if (R.has(1)) haste += 0.20; } else if (R.has(0)) bonus += 0.35;
      if (R.has(12)) bonus += 0.10 * (lv[s] - 1);
      amp[s] = bonus + gAmp;
      spd[s] = haste;
      const first = Math.max(1, Math.round(HEROES[m.id].cd * 10 / (1 + haste)));
      next[s] = cap === 1 ? Math.max(1, first - 10) : first;
      if (m.id === 0) reflectors.push({ s, rate: 0.06 * (lv[s] + 1) });
    }

    let hp = maxHp, shield = (cap === 0 ? 20 : 0) + (R.has(4) ? 12 * supports : 0), ehp = max, time = 0, win = false, actions = 0, saved = false;
    const dots = [], stacks = {burn:0, poison:0};
    let bossAt = Math.max(10, Math.round(boss.cd * 10 * (1 + slow)));
    let furnaceAt = R.has(25) ? 50 : Infinity;
    const events = [], stats = Array.from({ length: 6 }, () => ({ dmg: 0, heal: 0, shield: 0 }));
    const owner = Math.max(0, M.findIndex(h => h));
    const push = (i, dmg, tag, pt) => {
      if (fast) return null;
      const ev = { t: time / 10, i, hp, shield, enemy: ehp, dmg, tag, totals: stats.map(v => ({ ...v })), parts: pt || zeroParts(), fire: stacks.burn, poison: stacks.poison };
      events.push(ev);
      return ev;
    };
    function addDot(s, kind, amount) {
      if (kind === 'burn' && R.has(24)) amount++;
      stacks[kind] += amount;
      let d = dots.find(a => a.s === s && a.kind === kind);
      if (d) d.per += amount;
      else dots.push({s, kind, per:amount, at:time+10});
    }

    function act(s) {
      const m = M[s], p = S[s], L = lv[s] + 1, n = cnt[s], ss = sup[s], pt = fast ? null : zeroParts();
      const low = ehp * 5 < max * 2, burn0 = stacks.burn, poison0 = stacks.poison;
      const burnNew = m.id === 2 || ss.some(x => x.id === 2 || x.id === 12);
      const poisonNew = m.id === 8 || m.id === 14 || ss.some(x => x.id === 1 || x.id === 14);
      actions++;
      let base = 0, tag = HEROES[m.id].main.split('：')[0], det = 0, gain = 0, converted = 0, hpCost = 0, growAdd = 0;
      if (m.id === 12) det = Math.round(stacks.burn * burnMul * 1.5);
      if (m.id === 13) { converted = Math.ceil(shield * .25); shield -= converted; }
      if (m.id === 16) { const before = hp; hp = Math.max(1, hp - 10); hpCost = before - hp; }
      switch (m.id) {
        case 0: base = 3 * L; break;
        case 1: base = 2 * L + (poison0 ? L : 0); if (poison0) tag = '毒箭'; break;
        case 2: base = 6 * L; break;
        case 3: break;
        case 4: base = 2 * L; break;
        case 5: base = low ? 12 * L : 6 * L; if (low) tag = '斩杀'; break;
        case 6: base = 4 * L; break;
        case 7: base = 4 * L; break;
        case 8: base = 3 * L; break;
        case 9: base = (5 + Math.floor((maxHp - hp) / 20)) * L; break;
        case 10: base = 3 * L; break;
        case 11: base = 7 * L; break;
        case 12: base = 3 * L; break;
        case 13: base = 3 * L + converted * 1.5; break;
        case 14: base = 2 * L; break;
        case 15: base = 5 * L * (p ? 1 : 2); break;
        case 16: base = 9 * L; break;
        case 17: base = (3 + 2 * supports) * L + (m.power || 0); break;
        case 18: base = (4 + 2 * neighbors[s].length) * L; break;
      }
      base += grow[s];
      for (const x of ss) {
        if (x.id === 10 && (n + 1) % 3 === 0) base += 6 * x.q;
        if (x.id === 17 && (n + 1) % 4 === 0) { base += 4 * x.q; growAdd += 2 * x.q; }
        if (x.id === 18) base += x.q * neighbors[s].length;
      }
      let a = amp[s];
      if (m.id === 11) a += 0.05 * L * n;
      for (const x of ss) {
        if (x.id === 2 && burn0) a += 0.10 * x.q;
        if (x.id === 5 && low) a += 0.20 * x.q;
        if (x.id === 8 && poison0) a += 0.10 * x.q;
        if (x.id === 11) a += 0.04 * x.q * n;
      }
      let direct = Math.round(base * (1 + a));
      if (R.has(11) && actions % 8 === 0) direct *= 2;
      const hit = Math.min(ehp, direct);
      ehp -= hit;
      stats[s].dmg += hit;
      addP(pt, 'hit', hit);
      let total = hit;

      if (m.id === 2) addDot(s, 'burn', L-1);
      if (m.id === 8) addDot(s, 'poison', L-1);
      if (m.id === 14) addDot(s, 'poison', L-1);
      for (const x of ss) {
        if (x.id === 1) addDot(s, 'poison', Math.floor(x.q/2));
        if (x.id === 2) addDot(s, 'burn', Math.floor(x.q/2));
        if (x.id === 12) addDot(s, 'burn', Math.floor(x.q/2));
        if (x.id === 14) addDot(s, 'poison', Math.floor(x.q/2));
      }

      gain = m.id === 0 ? 4 * L + 2 : 0;
      for (const x of ss) {
        if (x.id === 0) gain += 2 * x.q + 1;
        if (x.id === 13 && n % 2) gain += 6 * x.q;
      }
      const lowHp = hp * 2 < maxHp;
      let rawHeal = (m.id === 3 ? 7 * L + 4 : 0) + (m.id === 14 ? 2 * L : 0);
      for (const x of ss) {
        if (x.id === 3) rawHeal += 3 * x.q;
        if (x.id === 14) rawHeal += 2 * x.q;
        if (x.id === 9) rawHeal += 0.06 * x.q * hit;
        if (x.id === 16 && lowHp) rawHeal += 0.10 * x.q * hit;
      }
      const rounded = Math.round(rawHeal), heal = Math.min(maxHp - hp, rounded);
      hp += heal;
      stats[s].heal += heal;
      addP(pt, 'heal', heal);
      if (m.id === 3) tag = heal > 0 ? '圣光+' + heal : '圣光';
      if (cap === 3 && rounded > heal) gain += Math.round((rounded - heal) * 0.5);
      shield += gain;
      stats[s].shield += gain;
      addP(pt, 'guard', gain);

      let bonus = 0;
      if (R.has(5)) bonus += Math.round(gain * 0.4);
      if (R.has(6)) bonus += Math.round(rounded * 0.5);
      let eh = Math.min(ehp, det);
      if (eh > 0) { ehp -= eh; stats[s].dmg += eh; total += eh; addP(pt, 'fire', eh); }
      eh = Math.min(ehp, bonus);
      if (eh > 0) { ehp -= eh; stats[s].dmg += eh; total += eh; addP(pt, 'hit', eh); }
      if (R.has(26) && hpCost > 0) {
        eh = Math.min(ehp, Math.round(hpCost * 2.5));
        if (eh > 0) { ehp -= eh; stats[s].dmg += eh; total += eh; addP(pt, 'reflect', eh); }
      }
      addP(pt, 'cost', converted + hpCost);
      cnt[s] = n + 1;

      const links = fast ? null : [];
      const charges = (n + 1) % 3 === 0 ? ss.reduce((a, x) => a + (x.id === 10 ? 1 : 0), 0) : 0;
      for (const k of neighbors[s]) {
        const lm = M[k], lk = lv[k] + 1;
        if (lm.id === 10) {
          for (let c = 0; c <= charges; c++) if (++zap[k] % 3 === 0) {
            const v = Math.min(ehp, 6 * lk);
            ehp -= v; stats[k].dmg += v; addP(pt, 'bolt', v);
            links?.push({ to: k, tag: '闪电', amount: v });
          }
        }
        if (lm.id === 12 && burnNew) {
          const v = Math.min(ehp, 3 * lk);
          ehp -= v; stats[k].dmg += v; addP(pt, 'fire', v);
          links?.push({ to: k, tag: '火花', amount: v });
        }
        if (lm.id === 14 && poisonNew) {
          const v = Math.min(maxHp - hp, 2 * lk);
          hp += v; stats[k].heal += v; addP(pt, 'heal', v);
          links?.push({ to: k, tag: '调和', amount: v });
        }
      }
      grow[s] += growAdd;
      if (R.has(11) && actions % 8 === 0 && direct) tag += '·战鼓';
      else if (R.has(6) && rounded) tag += '·棱镜';
      else if (R.has(5) && gain) tag += '·反震';
      const ev = push(s, total, tag, pt);
      if (ev) {
        ev.links = links;
        const active = p && (p.id !== 5 || low) && (p.id !== 8 || poison0) && (p.id !== 13 || n % 2) && (p.id !== 10 || (n + 1) % 3 === 0) && (p.id !== 16 || lowHp) && (p.id !== 17 || (n + 1) % 4 === 0);
        if (active) ev.aid = HEROES[p.id].sub.split('：')[0];
      }
      if (R.has(27)) spd[s] += 0.08;
    }

    function tickDots() {
      let total = 0, burn = false, poison = false;
      const pt = fast ? null : zeroParts(), ticks = fast ? null : [];
      for (const d of dots) {
        if (d.at !== time) continue;
        if (ehp > 0) {
          const per = d.kind === 'burn' ? Math.round(d.per * burnMul) : d.per;
          const hit = Math.min(ehp, per);
          ehp -= hit; total += hit; stats[d.s].dmg += hit;
          ticks?.push([d.s,d.kind==='burn'?'fire':'poison',hit]);
          if (d.kind === 'burn') { burn = true; addP(pt, 'fire', hit); }
          else {
            poison = true;
            addP(pt, 'poison', hit);
            if (R.has(7)) {
              const h = Math.min(maxHp - hp, 1);
              hp += h; stats[d.s].heal += h; addP(pt, 'heal', h);
              if (cap === 3 && h < 1) { shield++; stats[d.s].shield++; addP(pt, 'guard', 1); }
              if (R.has(6)) {
                const x = Math.min(ehp, 1);
                if (x > 0) { ehp -= x; total += x; stats[d.s].dmg += x; addP(pt, 'hit', x); }
              }
            }
          }
        }
        d.at += 10;
      }
      if (total > 0 && !fast) push(-2, total, burn && poison ? '灼烧+中毒' : burn ? '灼烧' : '中毒', pt).ticks=ticks;
    }

    for (;;) {
      let nt = bossAt;
      for (let s = 0; s < 6; s++) if (M[s] && next[s] < nt) nt = next[s];
      for (const d of dots) if (d.at < nt) nt = d.at;
      if (furnaceAt < nt) nt = furnaceAt;
      if (nt > LIMIT) { time = LIMIT; break; }
      time = nt;
      let ended = false;
      for (let s = 0; s < 6; s++) {
        if (!M[s] || next[s] !== time) continue;
        act(s);
        next[s] = time + Math.max(1, Math.round(HEROES[M[s].id].cd * 10 / (1 + spd[s] + (R.has(9) && hp * 2 <= maxHp ? 0.4 : 0))));
        if (ehp <= 0) { win = ended = true; break; }
      }
      if (ended) break;

      if (furnaceAt === time) {
        const used = shield;
        furnaceAt += 50;
        if (used > 0) {
          const pt = fast ? null : zeroParts();
          shield = 0;
          const fhit = Math.min(ehp, Math.round(used * 1.8));
          ehp -= fhit;
          stats[owner].dmg += fhit;
          addP(pt, 'hit', fhit);
          addP(pt, 'cost', used);
          push(-3, fhit, '熔盾炉', pt);
          if (ehp <= 0) { win = ended = true; }
        }
      }
      if (ended) break;

      if (dots.some(d => d.at === time)) {
        tickDots();
        if (ehp <= 0) { win = true; break; }
      }

      if (bossAt === time) {
        const hpBefore = hp;
        let dmg = boss.dmg;
        if (boss.lowDmg) dmg = Math.round(dmg * (time >= 210 ? 2 : ehp * 2 < max ? boss.lowDmg : 1));
        const absorbed = Math.min(shield, Math.max(0, dmg - boss.pierce));
        shield -= absorbed;
        const net = dmg - absorbed;
        let savedNow = false;
        if (R.has(15) && !saved && hp - net <= 0) { hp = 50; saved = savedNow = true; }
        else hp = Math.max(0, hp - net);
        let back = 0;
        if (absorbed > 0) {
          for (const r of reflectors) {
            const v = Math.min(ehp, Math.round(absorbed * r.rate));
            ehp -= v; stats[r.s].dmg += v; back += v;
          }
        }
        let back14 = 0;
        if (R.has(14) && ehp > 0) {
          back14 = Math.min(ehp, 15);
          ehp -= back14; stats[owner].dmg += back14;
        }
        if (boss.heal && ehp > 0) ehp = Math.min(max, ehp + boss.heal);
        const pt = fast ? null : zeroParts();
        if (pt) { pt.absorb = absorbed; pt.hurt = Math.max(0, hpBefore - hp); pt.reflect = back + back14; }
        push(-1, dmg, boss.skill + (back > 0 ? '·盾反' + back : '') + (back14 > 0 ? '·反伤' + back14 : '') + (savedNow ? '·回生' : ''), pt);
        if (hp <= 0) break;
        if (ehp <= 0) { win = true; break; }
        let wait = boss.cd * 10;
        if (boss.lowSpeed && ehp * 2 < max) wait /= boss.lowSpeed;
        bossAt = time + Math.max(10, Math.round(wait * (1 + slow)));
      }
      if (time >= LIMIT) break;
    }

    return { win, time: time / 10, events, stats, maxHp };
  }

  root.Raid = { heroes: HEROES, bosses: BOSSES, relics: RELICS, extras: EXTRAS, near, fight, enemy, levels };
})(globalThis);
