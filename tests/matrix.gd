extends SceneTree
const Sim = preload("res://raid_matrix/rm_sim.gd")
const Run = preload("res://raid_matrix/rm_run.gd")
const E = preload("res://raid_matrix/rm_effects.gd")
const D = preload("res://raid_matrix/rm_data.gd")
const Draw = preload("res://raid_matrix/rm_draw.gd")
var checks := 0
var errors := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ", label)

func _check_difficulty() -> void:
	var run := Run.new()
	var peer := Run.new()
	for mode in 3:
		run.new_run(73, true, mode)
		check(is_equal_approx(run.sim.boss.max_hp, D.BOSSES[0].hp * 0.8), "引导生命")
		run.new_run(73, false, mode)
		for i in 9:
			run.node_idx = 3 * i + 2
			run.sync_preview_sim()
			var base: float = D.BOSSES[run.current_boss_idx()].hp
			var hp: float = base * D.BOSS_HP_SCALE[mode][i / 3] if i % 3 == 2 else base
			check(is_equal_approx(run.sim.boss.max_hp, hp), "难度预览 %d/%d" % [mode, i])
			run.start_battle(73)
			check(is_equal_approx(run.sim.boss.max_hp, hp), "实战生命")
			if i % 3 == 2:
				run.phase = "wipe"
				check(run.retry_after_wipe() and is_equal_approx(run.sim.boss.max_hp, hp), "复活保留难度")
				peer.import_snapshot(run.export_snapshot())
				check(peer.difficulty == mode and is_equal_approx(peer.sim.boss.max_hp, hp), "难度快照")
	var legacy := run.export_snapshot()
	legacy.erase("difficulty")
	peer.import_snapshot(legacy)
	check(peer.difficulty == 1, "旧快照沿用原难度")

func _init():
	_check_difficulty()
	for boss in D.BOSSES:
		var occupied := {}
		for skill in boss.skills:
			var reachable := false
			for col in range(skill.col, skill.col + skill.size):
				var key := Vector2i(col, skill.row)
				check(col < 8 and skill.row < boss.rows and not occupied.has(key), boss.id + "/" + skill.id)
				occupied[key] = true
				reachable = reachable or col in D.ACT_UNLOCKED_COLS[boss.act]
			check(reachable, "锁列 " + skill.id)
	var s := Sim.new()
	s.setup(5)
	var cleave = s.boss.skills[0]
	for row in [1, 2]:
		s.heroes[row].taunt_t = 4.0
		s.heroes[row].taunt_seq = row
		var rows = [1] if row == 1 else [2, 1]
		check(Draw.skill_threat(cleave, s).rows == rows, "顺劈目标预览")
		check(s.heroes[row].taunt_saves == 0, "预览无副作用")
		var hit := E.boss_skill_dmg(cleave, cleave.damage)
		E.execute_boss_skill(s, cleave)
		check(s.heroes[row].taunt_saves == 1 and s.heroes[0].hp == s.heroes[0].max_hp, "嘲讽计数")
		check(s.heroes[row].max_hp - s.heroes[row].hp == hit, "去重")
	check(s.boss_attack_targets({"target":"ALL_ALLIES"}).size()==4, "全队")
	s.heroes[3].downed = true
	check(s.boss_attack_targets({"target":"ROW_3"}).is_empty(), "后排不补")
	s.heroes[0].downed = true
	s.heroes[2].taunt_t = 0.0
	s.heroes[1].taunt_t = 0.0
	check(s.get_hate_target().row == 1, "主位递补")
	for tier in [0,3]:
		s.setup(5, [], [{"item_id":"item_ice_loop","row":2,"col":1,"tier":tier},{"item_id":"item_core_pyro_staff","row":2,"col":0}])
		var it = s.items[0]
		var pool = Sim.lane_targets(s.boss.skills,it)
		check(pool.size()==2, "双层")
		E.execute_item(s,it,s.heroes[2])
		check(pool.all(func(sk):return sk.freeze_t == 1.0) and s.boss.adapt_stacks == 1, "冻结与适应")
		check(s.items[1].current_cd >= 0.799, "冻结后左充")
		check(not s.apply_boss_freeze(pool[0],3.0), "不续冻")
		s._decrement(1.0)
		check(not s.apply_boss_freeze(pool[0],1.0), "解冻免疫")
		s.setup(0, [], [{"item_id":"item_frost_guard","row":1,"col":2,"tier":tier}])
		E.execute_boss_skill(s,s.boss.skills[0])
		check(s.items[0].lane_hits == 1 and s.heroes[0].tank_absorbed >= 84, "邻排拦截")
		s.setup(0, [], [{"item_id":"item_counter_cut","row":0,"col":2,"tier":tier},{"item_id":"item_frost_bolt","row":1,"col":2}])
		E.execute_boss_skill(s,s.boss.skills[0])
		check(s.items[0].trigger_count==1 and s.items[1].current_cd > 0.59, "同列受击反斩")
		E.execute_boss_skill(s,s.boss.skills[0])
		check(s.items[0].trigger_count==1 and s.items[1].current_cd < 0.61, "冷却不续触发")
		s.setup(4, [], [{"item_id":"item_sun_ward","row":3,"col":3,"tier":tier},{"item_id":"item_frost_bolt","row":2,"col":3}])
		s.freeze_hero_col(3,2.0)
		check(s.items.all(func(f):return f.freeze_t==0) and s.items[1].current_cd >= 0.5 and s.items[0].lane_hits==1,"结界自解")
		E.execute_boss_skill(s,s.boss.skills[1])
		check(s.items[0].freeze_t>0 and s.items[1].freeze_t==0, "交叉冻结")
	s.setup(1, [], [{"item_id":"item_counter_cut","row":1,"col":3,"condition":"LANE_FEED"}])
	E.execute_boss_skill(s,s.boss.skills[3])
	check(is_equal_approx(s.boss.skills[1].current_cd,0.7) and s.items[0].lane_hits==1,"供能截流")
	s.setup(2, [], [{"item_id":"item_frost_hammer","row":0,"col":2,"condition":"BOSS_NORMAL_CD_GTE_80"}])
	s.boss.skills[1].current_cd=4.0
	check(not E.eval_condition(s,s.items[0]),"非同列与响应不触发")
	s.boss.skills[0].current_cd=2.5
	check(E.eval_condition(s,s.items[0]),"同列80％")
	for iid in D.ITEMS:
		for t in 4:
			var desc := E.format_desc(iid,t)
			check(desc != "" and not ("{" in desc+E.format_extra(iid,t)), "%s 阶 %d 文案" % [iid,t])
	var run := Run.new()
	run.new_run(30471)
	for node in [0,9,18]:
		run.node_idx = node
		run._enter_current_node()
		for row in 4:
			var camp: Dictionary = run.personal_events[row]
			var visited := {}
			for kind in camp.shop_choices:
				check(not visited.has(kind) and not run.event_shop_pool(row, kind).is_empty(), "不重复的有效商店")
				visited[kind] = true
			check(visited.size() == 3, "各幕三选一")
			check(run.choose_event_shop(row,camp.shop_choices[row%3]), "开店")
			var pool := run.event_shop_pool(row,camp.shop_kind)
			for offer in camp.shop_offers: check(offer.item_id in pool, "货架符合主题")
	run.new_run(30471)
	for k in 4:
		for id in run.event_shop_pool(k, "shop_role"):
			var def = D.ITEMS[id]
			check(def.pool_role == D.CORES[run.roster[k].core_id].role and def.size == 1 and def.trigger_mode!="CONDITION","第一幕职业牌")
	# 逐店校验品阶、附魔和刷新；不依赖某个种子恰好抽到稀有店。
	run.node_idx = 18
	run._enter_current_node()
	for kind in Run.SHOP_WEIGHTS:
		var pool := run.event_shop_pool(0,kind)
		var shelf := run._event_shop_offers(0,kind)
		check(shelf.size() == (4 if kind=="shop_role" else 3), "满货架 "+kind)
		var seen := {}
		for o in shelf:
			check(o.item_id in pool and not seen.has(o.item_id), "店铺归类 "+kind)
			seen[o.item_id] = true
			if kind in Run.SHOP_TIER: check(o.tier == Run.SHOP_TIER[kind], "精确品阶 "+kind)
			if kind == "shop_enchant": check(o.enchant in D.ENCHANTS and D.ITEMS[o.item_id].trigger_mode != "PASSIVE", "有效附魔")
	var shop: Dictionary = run.personal_events[0]
	shop.shop_choices = ["shop_enchant","shop_gold","shop_role"]
	run.roster[0].gold = 500
	check(run.choose_event_shop(0,"shop_enchant") and run.reroll_event_shop(0), "附魔刷新")
	var o: Dictionary = shop.shop_offers[0]
	check(run.buy_event_offer_at(0,0,-1,0) and run.stash_of(0)[0].enchant == o.enchant, "拖购附魔")
	var bag_item: Dictionary = run.stash_of(0)[0]
	bag_item.enchant = ""
	bag_item.tier = 1
	shop.shop_offers[0] = {"item_id":o.item_id,"tier":1,"cost":1,"enchant":"shiny"}
	check(run.buy_event_offer(0,0) and bag_item.tier==2 and bag_item.enchant=="shiny", "合成继承附魔")
	run.loadout.append(Run.Bag.make_item(991,"item_guard_stance",0,0))
	run.loadout.append(Run.Bag.make_item(992,"item_counter_cut",1,0))
	run.sync_preview_sim()
	check(run.find_item(991).condition=="ANY_ALLY_DEBUFF_GTE_3_OR_FROZEN" and not run.set_item_condition(991,"ALLY_ABOVE_HP_LT_40_PCT"),"首排援护")
	check(run.set_item_condition(992,"LANE_ATTACK") and run.set_item_condition(992,"LANE_FEED"),"武器也可切换条件")
	run.new_run(30471)
	var event = run.personal_events[0]
	check(not run.reroll_event_shop(0) and not run.buy_event_offer(0,0) and not run.choose_event_shop(0,"shop_fake"), "进店前不可购买、刷新或伪造选项")
	check(run.choose_event_shop(0,event.shop_choices[0]) and not run.choose_event_shop(0,event.shop_choices[1]), "商店单选锁定")
	event.choices[0]="class_mentor"
	check(run.choose_personal_event(0,"class_mentor") and run.reroll_event_trainer(0) and not run.reroll_event_trainer(0), "导师重掷上限")
	check(run.choose_personal_sub(0,0) and event.rerolls_left==2 and run.reroll_event_shop(0), "商店独立刷新")
	var copy := Run.new()
	copy.import_snapshot(run.export_snapshot())
	check(copy.personal_events==run.personal_events and copy.roster==run.roster,"营地快照")
	check(run.swap_rows(0,1) and run.personal_events[1].reward_done and not run.personal_events[0].reward_done,"换位保留奖励")
	run.node_idx=12
	run.boss_map[14]=9
	run._enter_current_node()
	check(run.current_boss_idx()==9 and not run.event_shop_pool(0,"shop_cross").is_empty(),"第二幕精英前瞻与跨职")
	run.personal_events[0].choices[0]="altar_enchant"
	check(run.choose_personal_event(0,"altar_enchant") and run.choose_personal_sub(0,run.personal_events[0].sub_options[0]),"附魔领取")
	check(run.roster[0].altar_used_act==2 and run.personal_events[0].reward_done,"附魔次数")

	run.new_run(20194, true)
	check(run.phase=="prep" and run.node_idx==2 and run.loadout.size()==8, "首战直达")
	run.new_run(20194)
	var ev := run.personal_events[0]
	check(ev.choices.size()==3 and ev.shop_choices.size()==3 and ev.shop_offers.is_empty() and not run.leave_personal_event(0),"营地同屏")
	check(run.choose_event_shop(0,ev.shop_choices[1]) and not ev.shop_offers.is_empty(),"进店")
	ev.choices[2]="shop_discount"
	check(run.choose_personal_event(0,"shop_discount") and ev.reward_done and not ev.done,"奖励后可购物")
	check(not run.choose_personal_event(0,ev.choices[0]),"不重复领奖")
	for k in [1,2,3]: run.auto_finish_row_event(k)
	check(run.node_idx==0 and run.personal_events[3].done,"等待最后真人")
	var before = run.roster[0].gold
	check(run.reroll_event_shop(0) and run.roster[0].gold==before and not run.roster[0].free_reroll,"免费首刷")
	check(run.reroll_event_shop(0) and run.roster[0].gold==before-D.REROLL_COST,"二刷扣费")
	run.leave_personal_event(0)
	check(not run.roster[0].discount, "离店清折扣")
	check(run.phase=="prep" and run.node_idx==2 and not run.leave_personal_event(0),"四人只推进一次")
	run.new_run(20000)
	run.roster[0].gold = 99
	check(run.choose_event_shop(0,run.personal_events[0].shop_choices[0]) and run.buy_event_offer(0,0) and not run.buy_event_offer(0,0),"先购买与去重")
	for k in 4: run.auto_finish_row_event(k)
	check(run.phase=="prep","购物后托管")
	run.new_run(20000)
	for j in 9:
		check(run.phase=="personal_event" and run.node_idx==j*3,"九个营地")
		for k in 4: run.auto_finish_row_event(k)
		check(run.phase=="prep" and run.node_idx==j*3+2,"九战")
		run.start_battle(7)
		if not j:
			run.sim.result="wipe"
			run.on_battle_finished()
			check(run.retry_after_wipe() and run.roster[0].level==1 and run.revive_coins==2,"重试不升级")
			run.start_battle(8)
		run.sim.result="win"
		run.on_battle_finished()
		check(run.roster.all(func(h): return h.level==[2,2,3,3,4,5,5,6,6][j]),"按进度升级")
		if run.phase=="boss_drop": run.sell_boss_drop()
	check(run.phase=="victory","完整战役")
	run.new_run(20000)
	var axe = run.row_items(1)[0]
	var move = run.preview_move(axe.uid,1,3)
	move.row = 1
	var plan = Draw._drag_link_plan(run,axe,move)
	check(plan.new.is_empty() and not plan.missing.is_empty(),"C4 无供能")
	check(growth(), "成长与联动测试执行完毕")
	print("CHECKS ",checks," ERRORS ",errors)
	quit(int(errors>0))

func growth() -> bool:
	var s := Sim.new()
	for id in D.ITEMS:
		var def: Dictionary = D.ITEMS[id]
		var fx: Dictionary = def.get("fx", {})
		for key in ["charge_dirs", "crit_charge_dirs", "haste_dirs", "reload_dirs"]:
			for dir in fx.get(key, []): check(dir in def.directions, id + " 缺方向 " + dir)
		check(def.internal_cd < 900 and not "每场" in str(def) and not "上限" in str(def), id)
	for id in D.SKILLS:
		var def: Dictionary = D.SKILLS[id]
		check(not def.has("max_stacks") and not "首次" in str(def) and not "每场" in str(def), id)
		for tier in 4: check(not "{" in D.format_skill_desc(id, tier), id)
	s.setup(0)
	s.items.clear()
	var h: Dictionary = s.heroes[0]
	h.skills = ["skill_first_aid", "skill_hard_shell", "skill_second_wind"]
	for i in 3:
		h.hp = h.max_hp
		h.shield = 0.0
		s._raw_hp_loss(h, h.max_hp * 0.7)
		var shield := float(h.shield)
		check(shield > 240 and h.regen == (i + 1) * D.skill_val("skill_second_wind", 1), "重新跌破血线")
		s._raw_hp_loss(h, 1.0)
		check(h.shield == shield, "低血不重复刷盾")
	s.setup(0)
	s.items.clear()
	h = s.heroes[0]
	s.place_item("item_revive_emblem", 0, 0)
	for i in 3:
		s.heroes[1].downed = true
		if i:
			s._decrement(12.0)
			s._progress_items(11.9)
			check(s.heroes[1].downed, "复苏仍有冷却")
		s._progress_items(0.1)
		check(not s.heroes[1].downed, "复苏可再次触发")
	s.setup(0)
	s.items.clear()
	h = s.heroes[0]
	h.skills = ["skill_steel_honing", "skill_melee_bloodlust", "skill_quick_reload"]
	s.place_item("item_armor_dagger", 0, 0)
	s.place_item("item_buckshot_pistol", 0, 1)
	var gun: Dictionary = s.items[1]
	for i in 45:
		gun.ammo = 0
		E.on_item_triggered(s, s.items[0])
		if i % 3 == 2: check(gun.ammo == 1, "连续装填")
		else: check(gun.ammo == 0, "空弹等待")
		E.roll_crit(s, gun, h)
	check(gun.live_crit > 2.6 and gun.live_dmg > 100 and E.crit_mult(h, gun, s) > 3.0, "暴击溢出与嗜血成长")
	s.setup(0)
	s.items.clear()
	h = s.heroes[0]
	s.place_item("item_nightshade_vial", 0, 0)
	s.place_item("item_core_cleave_axe", 1, 0)
	for i in 15:
		s.dispel_hero(h, 1)
		h.burn = 1
		s.dispel_hero(h, 1)
	check(s.items[0].live_poison == 15 and s.items[1].live_dmg == 180, "只计有效驱散与跨行充能")
	s.setup(0)
	s.items.clear()
	h = s.heroes[0]
	s.place_item("item_valor_chant", 0, 0, "", 3, "shiny")
	s.place_item("item_guardian_hymn", 0, 3, "", 3)
	for i in 30:
		s._trigger(s.items[0], h)
		E.execute_item(s, s.items[1], h)
	check(is_equal_approx(s.team_dmg_pct, D.tier_val("item_valor_chant", "buff", 3) * 0.60) and s.team_crit_add > 1.0 and s.team_armor > 1.0, "闪耀与团队成长")
	check(s.deal_hero_damage(h, 1000, "测试", "测试") in range(1, 500), "护甲不会反向回血")
	s.setup(0)
	s.items.clear()
	check(s.team_dmg_pct == 0 and s.team_crit_add == 0 and s.team_armor == 0, "换战清零")
	s.place_item("item_core_pyro_staff", 0, 2)
	s.place_item("item_core_holy_prayer", 1, 2)
	var edges := Draw._link_edges(s.items)
	check(edges.size() == 1 and edges.values()[0].a.row == 0, "上方触发不要求上方有充能")
	s._trigger(s.items[0], s.heroes[0])
	check(s.items[1].current_cd > 0, "预览与实战一致")
	check(Draw._card_directions(s.items[0]).is_empty() and Draw._card_directions(s.items[0], "turbo").size() == 4, "极速动态方向")
	check(Draw._card_directions({"item_id":"item_guard_stance"}) == ["UP"] and Draw._card_directions({"item_id":"item_guard_stance","condition":"BOSS_CASTING_ULTIMATE"}).is_empty(), "条件动态方向")
	s.setup(0)
	s.items.clear()
	s.place_item("item_core_frost_aegis", 0, 1)
	s.place_item("item_meteor_tome", 1, 1, "", 3, "shiny")
	s.items[0].last_trig_t = 0.0
	for i in 12: s._trigger(s.items[1], s.heroes[1])
	check(s.items[1].live_dmg == 12 * 3 * 20, "上方触发与闪耀分别追加，不递归")
	s.setup(0)
	h = s.heroes[0]
	h.skills = ["skill_toxin_amp", "skill_ember_mastery", "skill_herbal_tonic"]
	for kind in ["burn","poison"]:
		for i in 12: E.boss_dot(s, h, kind, 1)
		check(s.boss[kind] == 36, "毒火在第十二次仍增效")
	s.boss.burn = 0
	s.boss.poison = 0
	s.start_combat()
	var regen := int(h.regen)
	for i in 16: s._beats += 1; s._heartbeat()
	check(regen > 0 and h.regen == 3 * regen, "开局与后续节拍")
	var run := Run.new()
	s.setup(8)
	s.items.clear()
	s.place_item("item_diamond_warhorn",1,1,"",3,"shiny")
	s.place_item("item_diamond_astral_chronicle",2,1,"",3,"shiny")
	s.place_item("item_dawn_choir",3,1,"",3)
	s.start_combat()
	for i in 600:
		s.time += 0.05
		s._decrement(0.05)
		s._progress_items(0.05 if i<120 else 0.0)
	for it in s.items: check(it.trigger_count==1,"全队供能停止自然冷却后不自持")
	s.place_item("item_acid_dart",2,4)
	var dart := s.items.back() as Dictionary
	s._charge_team_cd(30)
	check(dart.current_cd == s._eff_cd(dart), "全队充能不积压")
	s.setup(8)
	s.items.clear()
	s.place_item("item_core_frost_aegis",0,2)
	s.place_item("item_siege_gatling",1,2)
	s.place_item("item_ice_shard",2,2)
	s.heroes[0].skills=["skill_tank_counter_slam"]
	s.heroes[1].skills=["skill_melee_ammo_frenzy"]
	s.heroes[2].skills=["skill_snowstorm","skill_caster_frost_ward"]
	s.heroes[3].skills=["skill_healer_overheal_shield"]
	s.items[1].ammo=1
	s._trigger(s.items[1],s.heroes[1])
	check(s.items[1].live_dmg==12 and s.items[1].ammo==0,"打空成长")
	s.reload_item(s.items[1],1)
	check(s.items[1].live_dmg==52,"仅实际补充的弹药成长")
	E.on_boss_frozen(s,{"col":2,"size":1})
	check(s.items[1].live_dmg==56 and s.items[2].live_dmg==28,"危险列与法术追击")
	s.heroes[0].hp -= 100
	s.heal_hero(s.heroes[0],100,s.heroes[3])
	check(s.heroes[0].oh_shield>0,"记录治疗护盾")
	s.deal_hero_damage(s.heroes[0],150,"测试","破盾")
	check(s.heroes[0].counter_bank>0 and s.items[0].current_cd==0.6,"盾反蓄力与破盾充能")
	s.deal_hero_damage(s.heroes[0],50,"测试","二击")
	check(s.heroes[0].counter_bank==0 and s.items[0].current_cd==0.6,"反击结算且不重复破盾")
	run.new_run(345, true)
	run.move_item(run.row_items(2)[1].uid, 2, 4)
	run.start_battle(9991)
	check(run.sim.run_until_end() == "win", "引导战 C5")
	run.on_battle_finished()
	check(run.boss_hp_mult == 1.0, "引导首胜后恢复敌人生命")
	return true
