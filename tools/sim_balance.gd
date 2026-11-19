extends SceneTree
## 使い方: godot --headless -s tools/sim_balance.gd -- [runs] [policy]
## 育成ボットで1年を進め、大会ごとの突破率をモンテカルロで測る。

const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")
const MatchSim = preload("res://scripts/match/match_sim.gd")

var g: Node

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	g = root.get_node("Game")
	var args := OS.get_cmdline_user_args()
	var runs: int = int(args[0]) if args.size() > 0 else 30
	var policy: String = args[1] if args.size() > 1 else "good"
	var agg := {}
	for run_i in runs:
		_play_year(run_i + 1, policy, agg)
	print("=== policy=%s runs=%d ===" % [policy, runs])
	var keys: Array = agg.keys()
	keys.sort()
	for k: String in keys:
		var d: Dictionary = agg[k]
		print("%-26s rating=%.1f  pass=%.0f%%  champ=%.0f%%  avg_round=%.2f" % [k, d.rating / d.n, 100.0 * d.passed / d.n, 100.0 * d.champ / d.n, d.rounds / d.n])
	quit()

func _bot_training() -> void:
	var order := ["spike", "receive", "block", "serve", "combo", "mental", "match", "physical"]
	var avg_f := 0.0
	for id: String in Chars.PLAYER_IDS:
		avg_f += g.fatigue(id)
	avg_f /= 8.0
	var menu: String = order[g.turn % order.size()]
	var inten := "normal"
	if avg_f > 50.0:
		menu = "rest"
	elif avg_f > 38.0:
		inten = "light"
	elif avg_f < 20.0:
		inten = "hard"
	g.do_training(menu, inten)
	# 放課後: 最も低い主力能力を個別指導
	var lowest_id := ""
	var lowest_val := 999.0
	var lowest_key := "ATK"
	for slot: String in g.SLOT_KEYS:
		var id: String = g.lineup[slot]
		for key: String in ["ATK", "REC", "BLK", "SRV"]:
			var v: float = g.stat(id, key)
			if v < lowest_val and Chars.POS_WEIGHTS[g.SLOT_POS[slot]].get(key, 0.0) >= 0.1:
				lowest_val = v
				lowest_id = id
				lowest_key = key
	if g.turn % 3 == 2:
		g.do_team_building()
	elif lowest_id != "":
		g.do_coaching(lowest_id, lowest_key)

func _plans_for(style: String, smart: bool) -> void:
	if not smart:
		g.tactics = {"o": "balanced", "d": "balanced", "v": "safe"}
		return
	var best: Dictionary = Sched.STYLES[style]
	g.tactics = {
		"o": best.best_o if best.best_o != "" else "balanced",
		"d": best.best_d if best.best_d != "" else "balanced",
		"v": best.best_v if best.best_v != "" else "safe",
	}

func _clutch_policy(sim: RefCounted) -> void:
	var best := ""
	var best_val := -1.0
	for id: String in sim.clutch_candidates():
		if not sim.BOOSTS.has(id):
			continue
		var v: float = sim.boost_scale(id) * (1.0 + (0.5 if id != "suzu" else 0.0))
		if v > best_val:
			best_val = v
			best = id
	if best != "":
		sim.call_clutch(best)

func _play_match(tid: String, round_def: Dictionary, smart: bool) -> bool:
	_plans_for(str(round_def.style), smart)
	var sim: RefCounted = MatchSim.new(g, tid, round_def, g.rng)
	var guard := 0
	while not sim.finished and guard < 600:
		guard += 1
		var d: Dictionary = sim.next_decision()
		if not d.is_empty():
			if d.kind == "timeout":
				sim.take_timeout("suzu")
			elif d.kind == "clutch" and smart:
				_clutch_policy(sim)
		sim.step_rally()
	return sim.winner == 0

func _record(agg: Dictionary, key: String, rating: float, passed: bool, champ: bool, rounds: int) -> void:
	if not agg.has(key):
		agg[key] = {"n": 0.0, "rating": 0.0, "passed": 0.0, "champ": 0.0, "rounds": 0.0}
	var d: Dictionary = agg[key]
	d.n += 1.0
	d.rating += rating
	d.passed += 1.0 if passed else 0.0
	d.champ += 1.0 if champ else 0.0
	d.rounds += float(rounds)

func _set_bond_flags(policy: String) -> void:
	# good: 主力4人が覚醒済み(後半)、deepは全員
	if policy == "good" and g.turn >= 22:
		for id: String in ["tsubasa", "hinata", "rei", "kotone", "maya"]:
			g.set_flag("awaken_" + id)
	if policy == "good" and g.turn >= 16:
		for id: String in Chars.ALL_IDS:
			g.set_flag("deep_" + id)

func _play_year(seed_value: int, policy: String, agg: Dictionary) -> void:
	g.new_game(seed_value * 7919)
	var smart: bool = policy != "lazy"
	for t in Sched.TOTAL_TURNS:
		g.turn = t
		_set_bond_flags(policy)
		var info: Dictionary = Sched.turn_info(t)
		if info.has("tournament"):
			var tid: String = info.tournament
			if tid == "ih_nat" and not g.flag("ih_pref_won"):
				g.end_turn()
				continue
			if tid == "haru_nat" and not g.flag("haru_pref_won"):
				break
			var def: Dictionary = Sched.tournament(tid)
			var alive := true
			var rounds := 0
			g.fix_lineup()
			var rating: float = g.team_rating()
			for rd: Dictionary in def.rounds:
				if not _play_match(tid, rd, smart):
					alive = false
					break
				rounds += 1
			if alive:
				g.set_flag(str(def.flag_win))
				if tid == "ih_pref": g.set_flag("ih_pref_won")
				if tid == "haru_pref": g.set_flag("haru_pref_won")
			_record(agg, tid, rating, alive, alive, rounds)
			for id: String in Chars.PLAYER_IDS:
				g.add_fatigue(id, 10.0)
			g.end_turn()
			continue
		_bot_training()
		g.end_turn()
