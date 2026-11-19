extends Node
## 1年間の進行（旬ごとの育成・大会・エンディング）を制御するコルーチン。

const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const HubScreen = preload("res://scripts/ui/hub_screen.gd")
const TrainingScreen = preload("res://scripts/ui/training_screen.gd")
const AfterScreen = preload("res://scripts/ui/after_screen.gd")
const MatchScreen = preload("res://scripts/ui/match_screen.gd")
const RosterScreen = preload("res://scripts/ui/roster_screen.gd")
const SummaryScreen = preload("res://scripts/ui/summary_screen.gd")

var main: Control
var _gen := 0

func start(resume: bool) -> void:
	_gen += 1
	_run(_gen, resume)

func stop() -> void:
	_gen += 1

func _alive(gen: int) -> bool:
	return gen == _gen and is_inside_tree()

# ---------------------------------------------------------------- メインループ
func _run(gen: int, resume: bool) -> void:
	var G: Node = main.game
	while _alive(gen) and G.turn < Sched.TOTAL_TURNS:
		var t: int = G.turn
		var info: Dictionary = Sched.turn_info(t)
		var mid_turn: bool = resume and (bool(G.turn_done.train) or bool(G.turn_done.after))
		resume = false
		if not mid_turn:
			main.autosave()
			var ev: String = str(info.get("event", ""))
			if ev != "" and not G.event_seen(ev):
				main.music("story")
				await main.play_event(ev)
				if not _alive(gen):
					return
		var tid: String = str(info.get("tournament", ""))
		if tid == "haru_nat":
			await _final_stage(gen)
			return
		if tid != "" and not (tid == "ih_nat" and not G.flag("ih_pref_won")):
			await _tournament(gen, tid)
			if not _alive(gen):
				return
			await _end_turn(gen)
			continue
		if G.eliminated:
			await _end_turn(gen)
			continue
		var ok: bool = await _normal_turn(gen)
		if not ok or not _alive(gen):
			return
		await _end_turn(gen)

func _end_turn(gen: int) -> void:
	var G: Node = main.game
	G.end_turn()
	if not _alive(gen):
		return
	if G.turn >= Sched.TOTAL_TURNS:
		return
	await _turn_card()

func _turn_card() -> void:
	var G: Node = main.game
	var card := ColorRect.new()
	card.color = Color(0.05, 0.12, 0.28, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := UI.vbox(6)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var l1 := UI.label(Sched.turn_label(G.turn), 64, Color.WHITE)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var left: int = Sched.turns_left(G.turn)
	var sub := "春高全国大会まで、あと%d旬" % left
	if left <= 0:
		sub = "いよいよ決戦の日"
	var l2 := UI.label(sub, 26, Color("ffe066"))
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l1)
	box.add_child(l2)
	card.add_child(box)
	main.show_overlay(card)
	var tw := card.create_tween()
	tw.tween_property(card, "color:a", 0.82, 0.22)
	tw.tween_interval(0.75)
	tw.tween_property(card, "color:a", 0.0, 0.25)
	box.modulate.a = 0.0
	var tw2 := box.create_tween()
	tw2.tween_property(box, "modulate:a", 1.0, 0.25)
	tw2.tween_interval(0.6)
	tw2.tween_property(box, "modulate:a", 0.0, 0.2)
	await tw.finished
	await main.close_overlay(card)

# ---------------------------------------------------------------- 通常の旬
func _normal_turn(gen: int) -> bool:
	var G: Node = main.game
	while _alive(gen) and not (bool(G.turn_done.train) and bool(G.turn_done.after)):
		main.music("home")
		var hub := HubScreen.new()
		hub.setup(main)
		main.set_screen(hub)
		var cmd: String = await hub.finished
		if not _alive(gen):
			return false
		match cmd:
			"train":
				var ts := TrainingScreen.new()
				ts.setup(main)
				main.set_screen(ts)
				var done: bool = await ts.finished
				if not _alive(gen):
					return false
				if done:
					G.turn_done.train = true
			"after":
				var res: Dictionary = await _after_school(gen)
				if not _alive(gen):
					return false
				if bool(res.get("done", false)):
					G.turn_done.after = true
			"roster":
				var rs := RosterScreen.new()
				rs.setup(main, "roster")
				main.set_screen(rs)
				await rs.finished
			"reload":
				start(true)
				return false
			"title":
				await main.return_to_title()
				return false
	return true

func _after_school(gen: int) -> Dictionary:
	var a := AfterScreen.new()
	a.setup(main)
	main.set_screen(a)
	var res: Dictionary = await a.finished
	if not _alive(gen):
		return {}
	if str(res.get("kind", "")) == "event":
		main.music("story")
		await main.play_event(str(res.id))
		return {"done": true}
	if str(res.get("kind", "")) == "done":
		return {"done": true}
	return {"done": false}

# ---------------------------------------------------------------- 大会
func _tournament(gen: int, tid: String) -> Dictionary:
	var G: Node = main.game
	var def: Dictionary = Sched.tournament(tid)
	if tid == "ih_nat":
		G.set_flag("ih_nat_entered")
	if tid == "haru_nat":
		G.set_flag("haru_nat_entered")
	main.music("story")
	await main.play_event(str(def.pre))
	if not _alive(gen):
		return {}
	G.start_tournament(tid)
	var rounds: Array = def.rounds
	var cleared := true
	var lost_round := -1
	for i in rounds.size():
		if tid == "haru_nat" and i == rounds.size() - 1:
			G.set_flag("haru_final")
		var ms := MatchScreen.new()
		ms.setup(main, tid, i)
		main.music("match")
		main.set_screen(ms)
		var res: Dictionary = await ms.finished
		if not _alive(gen):
			return {}
		G.tour["round"] = i
		if not bool(res.get("win", false)):
			cleared = false
			lost_round = i
			break
		if i < rounds.size() - 1:
			for pid: String in Chars.PLAYER_IDS:
				G.add_fatigue(pid, -8.0)
			main.toast("勝ち上がり！ 次は %s" % str((rounds[i + 1] as Dictionary).opp), Color("3fb8af"))
	G.tour["alive"] = cleared
	main.music("story")
	var win_flag: String = str(def.get("flag_win", ""))
	if cleared and win_flag != "":
		G.set_flag(win_flag)
	if tid == "haru_pref" and not cleared:
		G.eliminated = true
	var ev := ""
	if cleared:
		ev = str(def.get("win", ""))
	else:
		ev = str(def.get("lose", ""))
	if ev != "":
		await main.play_event(ev)
	return {"cleared": cleared, "lost_round": lost_round}

# ---------------------------------------------------------------- 最終局面
func _final_stage(gen: int) -> void:
	var G: Node = main.game
	if G.flag("haru_pref_won"):
		var r: Dictionary = await _tournament(gen, "haru_nat")
		if not _alive(gen):
			return
		var ev := "post_haru_nat_champion"
		if not bool(r.get("cleared", false)):
			ev = "post_haru_nat_final_lose" if int(r.get("lost_round", 0)) >= 4 else "post_haru_nat_out"
		await main.play_event(ev)
	if not _alive(gen):
		return
	var result: String = G.final_result()
	main.music("ending")
	await main.play_event("ending_" + result)
	if not _alive(gen):
		return
	for gid: String in ["tsubasa", "aoi", "chihaya"]:
		await main.play_event("grad_" + gid)
		if not _alive(gen):
			return
	var score: Dictionary = G.final_score()
	main.save_store.record_ending(result, str(score.rank))
	var sc := SummaryScreen.new()
	sc.setup(main, score)
	main.set_screen(sc)
	await sc.finished
	if not _alive(gen):
		return
	await main.return_to_title()
