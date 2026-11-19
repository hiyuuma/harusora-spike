extends SceneTree
## godot --headless -s tools/sim_plans.gd -- [matches] [oppR]
const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")
const MatchSim = preload("res://scripts/match/match_sim.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var g: Node = root.get_node("Game")
	var args := OS.get_cmdline_user_args()
	var n: int = int(args[0]) if args.size() > 0 else 60
	var r: float = float(args[1]) if args.size() > 1 else 60.0
	g.new_game(4242)
	for t in 22:
		g.turn = t
		g.do_training(["spike", "receive", "block", "serve", "combo", "mental", "match", "physical"][t % 8], "normal" if t % 4 != 3 else "light")
		if t % 4 == 3:
			g.do_training("rest", "normal")
		g.end_turn()
	for id: String in Chars.PLAYER_IDS:
		g.players[id].fatigue = 15.0
	g.fix_lineup()
	print("team rating = %.1f" % g.team_rating())
	for style: String in ["balanced", "power", "speed", "serve", "defense"]:
		var rd := {"label": "x", "opp": "テスト", "r": r, "style": style}
		var base_rate := 0.0
		var rows: Array = []
		for o: String in ["balanced", "ace", "quick", "backrow"]:
			for d: String in ["balanced", "block", "dig"]:
				for v: String in ["safe", "attack", "target"]:
					g.tactics = {"o": o, "d": d, "v": v}
					var wins := 0
					for i in n:
						var sim: RefCounted = MatchSim.new(g, "t", rd, g.rng)
						var guard := 0
						while not sim.finished and guard < 800:
							guard += 1
							sim.next_decision()
							sim.step_rally()
						if sim.winner == 0:
							wins += 1
					var rate: float = float(wins) / float(n)
					rows.append([o + "/" + d + "/" + v, rate])
					if o == "balanced" and d == "balanced" and v == "safe":
						base_rate = rate
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
		var worst: Array = rows[rows.size() - 1]
		print("%-9s base=%.0f%% worst=%s %.0f%% top5: %s" % [style, base_rate * 100.0, worst[0], float(worst[1]) * 100.0, str(rows.slice(0, 5).map(func(x: Array) -> String: return "%s:%.0f" % [x[0], float(x[1]) * 100.0]))])
	quit()
