extends SceneTree
## Xvfb 下で主要画面を PNG に保存する確認用スクリプト。 出力: /tmp/shots/*.png

var main: Control
var _step := 0
var _t := 0.0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	var scene: PackedScene = load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)

func _shot(name_id: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/shots/%s.png" % name_id)
	print("saved ", name_id)

func _process(delta: float) -> bool:
	_t += delta
	if _t < (3.0 if _step == 1 else 1.4):
		return false
	_t = 0.0
	var G: Node = main.game
	match _step:
		0:
			_shot("01_title")
			G.new_game(7)
			G.turn = 5
			G.team = 30.0
			G.players["hinata"].fatigue = 72.0
			G.players["rei"].injured = 2
			G.players["tsubasa"].bond = 45.0
			var Hub = load("res://scripts/ui/hub_screen.gd")
			var h = Hub.new()
			h.setup(main)
			main.set_screen(h)
		1:
			_shot("02_hub")
			var Tr = load("res://scripts/ui/training_screen.gd")
			var s = Tr.new()
			s.setup(main)
			main.set_screen(s)
		2:
			_shot("03_training")
			var s2: Control = main.current_screen
			s2._on_ok()
		3:
			_shot("04_training_result")
			var Af = load("res://scripts/ui/after_screen.gd")
			var a = Af.new()
			a.setup(main)
			main.set_screen(a)
		4:
			_shot("05_after")
			var a2: Control = main.current_screen
			a2._show_who("talk")
		5:
			_shot("06_after_who")
			var a3: Control = main.current_screen
			a3._show_stat_pick("hinata")
		6:
			_shot("07_stat_pick")
			var Ro = load("res://scripts/ui/roster_screen.gd")
			var r = Ro.new()
			r.setup(main, "lineup")
			main.set_screen(r)
		7:
			_shot("08_lineup")
			var Mt = load("res://scripts/ui/match_screen.gd")
			var m = Mt.new()
			m.setup(main, "ih_pref", 0)
			main.set_screen(m)
		8:
			_shot("09_match_prep")
			var m2: Control = main.current_screen
			m2._start_match()
		9:
			_shot("10_match_live_a")
		10:
			_shot("11_match_live_b")
			main.play_event("prologue")
		11:
			_shot("12_story_a")
			main.current_screen._skip = false
		12:
			_shot("13_story_b")
			var sm: Control = main.current_screen
			sm._on_click()
		13:
			_shot("14_story_c")
			var Sm = load("res://scripts/ui/summary_screen.gd")
			G.set_flag("haru_nat_entered")
			G.set_flag("haru_final")
			var su = Sm.new()
			su.setup(main, G.final_score())
			main.set_screen(su)
		14:
			_shot("15_summary")
			var Sv = load("res://scripts/ui/save_dialog.gd")
			var sd = Sv.new()
			sd.setup(main, "save")
			main.show_overlay(sd)
		15:
			_shot("16_save")
			quit(0)
	_step += 1
	return false
