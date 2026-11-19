extends SceneTree
## 6人制ルールの不変条件テスト。 godot --headless -s tools/test_rules.gd -- [matches] [oppR]
const Chars = preload("res://scripts/data/chars.gd")
const MatchSim = preload("res://scripts/match/match_sim.gd")

var fails := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails <= 25:
			print("FAIL: ", msg)

func _run() -> void:
	var g: Node = root.get_node("Game")
	var args := OS.get_cmdline_user_args()
	var n: int = int(args[0]) if args.size() > 0 else 40
	var opp_r: float = float(args[1]) if args.size() > 1 else 45.0
	g.new_game(777)
	g.fix_lineup()
	var wins := 0
	var total_rallies := 0
	var set_counts := {2: 0, 3: 0}
	var margin_ok := 0
	var deuce_sets := 0
	var max_score := 0
	var libero_front_hits := 0
	for m in n:
		var rd := {"label": "x", "opp": "テスト", "r": opp_r, "style": ["balanced", "power", "speed", "serve", "defense"][m % 5]}
		var sim: RefCounted = MatchSim.new(g, "t", rd, g.rng)
		var guard := 0
		var last_sets := 0
		while not sim.finished and guard < 1200:
			guard += 1
			var d: Dictionary = sim.next_decision()
			if d.kind == "timeout" if d.has("kind") else false:
				sim.take_timeout("suzu")
			# --- ラリー前の配置検査
			for side in 2:
				var lay: Dictionary = sim.layout(side, false)
				_check(lay.size() == 6, "コート上は6人 (side %d, 実際 %d)" % [side, lay.size()])
				var lib: String = "L" if side == 0 else "oL"
				var front := 0
				for slot: String in lay:
					if int(lay[slot]) in [2, 3, 4]:
						front += 1
					if slot == lib:
						_check(int(lay[slot]) in [1, 5, 6], "リベロは後衛のみ")
						if int(lay[slot]) in [2, 3, 4]:
							libero_front_hits += 1
				_check(front == 3, "前衛は3人")
				var lay_s: Dictionary = sim.layout(side, true)
				_check(lay_s.size() == 6, "サーブ時も6人")
			var srv: int = sim.serving
			var server_slot: String = sim.slot_at(srv, 1)
			_check(server_slot != "L" and server_slot != "oL", "リベロはサーブしない")
			var rot_before: int = sim.rot
			var opp_before: int = sim.opp_rot
			var p1_before: String = sim.slot_at(0, 1)
			var p2_before: String = sim.slot_at(0, 2)
			var o_p2_before: String = sim.slot_at(1, 2)
			var score_before: Array = sim.score.duplicate()
			var r: Dictionary = sim.step_rally()
			total_rallies += 1
			var w: int = int(r.winner)
			if int(r.get("set_end", {}).size()) == 0:
				_check(sim.score[w] == int(score_before[w]) + 1, "得点は1点ずつ")
				if w != srv:
					if w == 0:
						_check(sim.rot == (rot_before + 1) % 6, "サイドアウトで自軍がローテ")
						_check(sim.slot_at(0, 1) == p2_before, "P2の選手がP1へ移る")
						_check(sim.opp_rot == opp_before, "相手はローテしない")
					else:
						_check(sim.opp_rot == (opp_before + 1) % 6, "サイドアウトで相手がローテ")
						_check(sim.slot_at(1, 1) == o_p2_before, "相手P2がP1へ")
						_check(sim.rot == rot_before, "自軍はローテしない")
				else:
					_check(sim.rot == rot_before and sim.opp_rot == opp_before, "ブレイク中はローテしない")
			if r.has("set_end"):
				var se: Dictionary = r.set_end
				var a: int = int(se.score[0])
				var b: int = int(se.score[1])
				var hi: int = maxi(a, b)
				var lo: int = mini(a, b)
				_check(hi >= 25 and hi - lo >= 2, "セット終了は25点以上かつ2点差 (%d-%d)" % [a, b])
				if hi > 25:
					_check(hi - lo == 2, "25点超は丁度2点差 (%d-%d)" % [a, b])
					deuce_sets += 1
				else:
					margin_ok += 1
				max_score = maxi(max_score, hi)
			_check(sim.timeouts >= 0 and sim.timeouts <= 2, "TOは0..2")
			_check(sim.subs_left >= 0 and sim.subs_left <= 6, "交代は0..6")
		_check(sim.finished, "試合は終了する")
		_check(maxi(sim.sets[0], sim.sets[1]) == 2 and mini(sim.sets[0], sim.sets[1]) <= 1, "2セット先取の3セットマッチ")
		var sc: int = sim.sets[0] + sim.sets[1]
		set_counts[sc] = int(set_counts.get(sc, 0)) + 1
		if sim.winner == 0:
			wins += 1
		# 第3セットも25点であること
		if sim.set_history.size() == 3:
			var h: Array = sim.set_history[2]
			_check(maxi(int(h[0]), int(h[1])) >= 25, "第3セットも25点制")
	print("--- matches=%d  win=%.0f%%  avg_rallies=%.0f  2-0 sets: %d  2-1 sets: %d  deuce sets: %d  max score: %d" % [n, 100.0 * wins / n, float(total_rallies) / n, set_counts[2], set_counts[3], deuce_sets, max_score])
	_test_substitution(g)
	print("checks=%d fails=%d" % [checks, fails])
	quit(1 if fails > 0 else 0)

func _test_substitution(g: Node) -> void:
	var rd := {"label": "x", "opp": "テスト", "r": 40.0, "style": "balanced"}
	var sim: RefCounted = MatchSim.new(g, "t", rd, g.rng)
	var bench: Array = g.bench_ids()
	_check(bench.size() >= 1, "控えがいる")
	var sub_id: String = str(bench[0])
	var starter: String = str(sim.lineup["OH1"])
	_check(sim.sub_reason("L", sub_id) != "", "リベロ枠は通常交代不可")
	_check(sim.substitute("OH1", sub_id), "控えをOH1へ")
	_check(sim.subs_left == 5, "交代は5回残り")
	_check(not sim.substitute("OH2", starter), "交代で下がった選手は別の枠に戻れない")
	_check(sim.sub_reason("OH1", "kotone") != "", "元の選手以外は戻せない")
	_check(sim.substitute("OH1", starter), "元の選手は元のポジションに戻れる")
	_check(sim.subs_left == 4, "交代は4回残り")
	_check(sim.sub_reason("OH1", sub_id) != "", "同じ枠はもう交代できない")
	_check(not sim.substitute("MB1", sub_id), "控えは1セット1回のみ")
