extends SceneTree
## Xvfb 下で試合画面を経過撮影する確認用スクリプト。 出力: /tmp/mshots/*.png
## 実行: xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 -s tools/capture_match.gd

var main: Control
var screen: Control
var _t := 0.0
var _step := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/mshots")
	var scene: PackedScene = load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)

func _shot(name_id: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/mshots/%s.png" % name_id)
	print("saved ", name_id)

func _find(node: Node, prefix: String) -> Button:
	if node is Button and (node as Button).text.begins_with(prefix):
		return node as Button
	for c: Node in node.get_children():
		var f: Button = _find(c, prefix)
		if f != null:
			return f
	return null

func _process(delta: float) -> bool:
	_t += delta
	if _t < (3.0 if _step == 0 else 2.2):
		return false
	_t = 0.0
	var G: Node = main.game
	match _step:
		0:
			G.new_game(11)
			G.turn = 20
			G.team = 60.0
			var Mt = load("res://scripts/ui/match_screen.gd")
			screen = Mt.new()
			screen.setup(main, "haru_nat", 1)
			main.set_screen(screen)
		1:
			screen._start_match()
			screen._speed = 2.0
		2:
			_shot("a1")
		3:
			_shot("a2")
		4:
			_shot("a3")
		5:
			_shot("a4")
			screen._request_action("tactics")
		6:
			_shot("b_modal")
			var tb: Button = _find(screen, "選手交代（")
			if tb != null:
				tb.pressed.emit()
			screen._select_sub_slot("OH1")
		7:
			_shot("b_modal_sub")
			screen._answer_modal("continue")
		8:
			_shot("c1")
		9:
			quit(0)
	_step += 1
	return false
