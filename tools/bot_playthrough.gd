extends SceneTree
## ヘッドレスで1年間を最後まで自動プレイして、進行が止まらないことを検証する。
## 使い方: godot --headless -s tools/bot_playthrough.gd -- [seed] [style]
##   style: good(バランス良く休む) / lazy(休まず全力)

var main: Control
var _seen_ids: Dictionary = {}
var _timer := 0.0
var _elapsed := 0.0
var _last_sig := ""
var _stuck := 0.0
var _style := "good"
var _log: Array[String] = []
var _done := false

func _initialize() -> void:
	Engine.time_scale = 12.0
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		_style = args[1]
	var scene: PackedScene = load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)

func _process(delta: float) -> bool:
	if main == null or not is_instance_valid(main) or _done:
		return false
	_elapsed += delta
	_timer += delta
	var scr: Control = main.current_screen
	var G: Node = main.game
	var sig := "%s|%d|%s" % [str(scr.get_script().resource_path) if scr != null else "none", G.turn, str(G.turn_done)]
	if scr != null and sig == _last_sig:
		_stuck += delta / Engine.time_scale
	else:
		_stuck = 0.0
		_last_sig = sig
	if _stuck > 40.0:
		printerr("STUCK at ", sig)
		if scr.get("phase") != null:
			print("DEBUG phase=", scr.phase, " modal=", scr.get("_modal_open"), " auto=", scr.get("_auto_play"), " finished_flag=", scr.get("_finished"), " win=", scr.get("sim").finished if scr.get("sim") != null else "n/a")
		print("RESULT: STUCK ", sig)
		quit(2)
		return true
	if scr == null:
		return false
	var name_s: String = str(scr.get_script().resource_path).get_file()
	var iid := scr.get_instance_id()
	match name_s:
		"title_screen.gd":
			if not _seen_ids.has(iid):
				_seen_ids[iid] = true
				scr.choice.emit("new", "")
		"hub_screen.gd":
			if not _seen_ids.has(iid) and _timer > 0.5:
				_seen_ids[iid] = true
				var cmd := "train"
				if bool(G.turn_done.train):
					cmd = "after"
				scr.finished.emit(cmd)
				_timer = 0.0
		"training_screen.gd":
			if not _seen_ids.has(iid):
				_seen_ids[iid] = true
				_do_training(scr)
		"after_screen.gd":
			if not _seen_ids.has(iid):
				_seen_ids[iid] = true
				_do_after(scr)
		"story_screen.gd":
			scr._skip = true
			var cl: Control = scr.choice_layer
			for c in cl.get_children():
				for b in c.find_children("*", "Button", true, false):
					b.pressed.emit()
					break
		"match_screen.gd":
			if not _seen_ids.has(iid) or (scr.phase == "RESULT" and _timer > 1.0):
				_seen_ids[iid] = true
				_timer = 0.0
				scr.debug_auto_play()
		"roster_screen.gd":
			if not _seen_ids.has(iid):
				_seen_ids[iid] = true
				scr.finished.emit()
		"summary_screen.gd":
			if not _seen_ids.has(iid):
				_seen_ids[iid] = true
				var res: String = G.final_result()
				var sc: Dictionary = G.final_score()
				print("RESULT: ENDING ", res, " rank=", sc.rank, " score=", snapped(sc.score, 0.1), " turns_elapsed=", snapped(_elapsed, 1.0), "s")
				_done = true
				quit(0)
	return false

func _do_training(scr: Control) -> void:
	var G: Node = main.game
	var menus := ["serve", "receive", "spike", "block", "combo", "mental", "match", "physical"]
	var pick: String = menus[randi() % menus.size()]
	var inten := "normal"
	var worst := 0
	for id: String in ["tsubasa", "hinata", "kotone", "rei", "maya", "aoi", "chihaya", "akari"]:
		worst = maxi(worst, G.fatigue(id))
	if _style == "good" and worst >= 60:
		pick = "rest"
	if _style == "lazy":
		inten = "hard"
	scr.sel_menu = pick
	scr.sel_inten = inten
	scr._on_ok()
	await create_timer(0.4).timeout
	if main.current_screen == scr:
		scr.finished.emit(true)

func _do_after(scr: Control) -> void:
	var G: Node = main.game
	var choices := ["talk", "talk", "coach", "team", "study", "care"]
	var pick: String = choices[randi() % choices.size()]
	var ids := ["tsubasa", "hinata", "kotone", "rei", "maya", "aoi", "chihaya", "akari", "suzu"]
	var id: String = ids[randi() % ids.size()]
	match pick:
		"talk":
			scr._on_pick(id, "talk")
		"coach":
			scr._do_coach(ids[randi() % 8], ["ATK", "REC", "SRV", "BLK", "SET", "MEN"][randi() % 6])
		"care":
			scr._on_pick(ids[randi() % 8], "care")
		_:
			scr._on_action(pick)
	await create_timer(0.4).timeout
	if main.current_screen == scr:
		scr.finished.emit({"kind": "done"})
