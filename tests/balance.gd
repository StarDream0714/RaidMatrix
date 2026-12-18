extends SceneTree
## v0.7.3 全控自动 / 单控 + 3 AI / 初次冒险。传 -- 局数 起始种子 步长 [auto|solo|intro] [主控行 0..3] [难度 0普通 1困难 2噩梦]
const Run = preload("res://raid_matrix/rm_run.gd")
const D = preload("res://raid_matrix/rm_data.gd")
const AI = preload("res://raid_matrix/rm_ai.gd")
const ALL = [0, 1, 2, 3]
var clears := [0, 0, 0]
var battles := 0
var main_row := 2
var difficulty := 0

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() else 50
	var first := int(args[1]) if args.size() > 1 else 20000
	var stride := int(args[2]) if args.size() > 2 else 97
	var mode := args[3] if args.size() > 3 else "auto"
	if args.size()>4: main_row = clampi(int(args[4]),0,3)
	if args.size()>5: difficulty = int(args[5])
	for i in n:
		if not play(first + i * stride, mode):
			printerr("未正常结算 ", first + i * stride)
			quit(1)
			return
	print("TOTAL ", n, " ", clears, " battles ", battles)
	quit()

func play(seed_value: int, mode: String) -> bool:
	var run := Run.new()
	run.new_run(seed_value, mode == "intro", difficulty)
	var rows := ALL.duplicate()
	if mode == "auto": rows.clear()
	else: rows.erase(main_row)
	var stage := 0
	for j in 60:
		match run.phase:
			"personal_event":
				AI.auto_handle_personal_events(run, rows)
				run.sync_preview_sim()
				AI.auto_handle_personal_events(run, ALL if mode == "auto" else [main_row])
				if run.phase != "prep": return false
			"boss_drop":
				var role: String = D.ITEMS[run.boss_drop.item_id].pool_role
				for r in 4:
					if D.CORES[run.roster[r].core_id].role == role:
						if not run.assign_boss_drop(r): run.sell_boss_drop(0)
						break
			"wipe":
				if not run.retry_after_wipe(): return false
			"prep":
				if rows:
					AI.run_prep_for_ai(run, rows)
					run.sync_preview_sim()
				run.start_battle(run.rng.randi())
				var sim = run.sim
				if sim.run_until_end(120.0) == "": return false
				battles += 1
				var node := run.node_idx + 1
				print("B ", seed_value, " ", node, " ", sim.result, " ", snapped(sim.time, 0.01), " ", int(sim.boss.hp * 100 / sim.boss.max_hp), " ", sim._vert_links)
				if node % 9 == 0 and sim.result == "win":
					clears[stage] += 1
					stage += 1
				run.on_battle_finished()
			"victory", "gameover":
				print("END ", seed_value, " ", stage)
				return true
	return false
