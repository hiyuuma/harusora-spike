extends SceneTree
## godot --headless -s tools/smoke_match.gd
const MatchScreen = preload("res://scripts/ui/match_screen.gd")
const Chars = preload("res://scripts/data/chars.gd")

class MockHost extends Node:
	var game: Node
	var save_store: Node
	var sounds: Dictionary = {}
	var notices: Array[String] = []
	func toast(text: String, _color: Color = Color("ff6fa3")) -> void:
		notices.append(text)
	func sfx(sound: String) -> void:
		sounds[sound] = int(sounds.get(sound, 0)) + 1
	func open_lineup() -> Node:
		return MockLineup.new()

class LimitedHost extends Node:
	var game: Node
	var save_store: Node
	func toast(_text: String, _color: Color = Color("ff6fa3")) -> void:
		pass
	func sfx(_sound: String) -> void:
		pass

class MockLineup extends Control:
	signal finished
	func _ready() -> void:
		close.call_deferred()
	func close() -> void:
		finished.emit()

var _got_result: bool = false
var _result: Dictionary = {}
var _failed: bool = false

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		print("FAIL: " + message)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game: Node = root.get_node("Game")
	game.new_game(4242)
	game.scout = 80.0
	game.set_flag("awaken_tsubasa")
	var mock: MockHost = MockHost.new()
	mock.game = game
	mock.save_store = root.get_node("SaveStore")
	root.add_child(mock)
	var screen: MatchScreen = MatchScreen.new()
	screen.setup(mock, "ih_pref", 0)
	screen.finished.connect(_on_finished)
	root.add_child(screen)
	await process_frame
	await process_frame
	_check(screen.phase == "PREP", "準備フェーズ")
	_check(screen.size.is_equal_approx(Vector2(1280, 720)), "フルスクリーンの寸法")
	screen._choose_plan("o", "quick")
	_check(str(game.tactics.o) == "quick", "準備の作戦反映")
	screen._open_lineup()
	await process_frame
	await process_frame
	_check(not screen._modal_open, "オーダー画面からの復帰")
	game.players["hinata"].injured = 1
	screen.debug_auto_play()
	var frames: int = 0
	while not _got_result and frames < 6000:
		await process_frame
		frames += 1
		if frames == 2 and screen.phase == "LIVE":
			screen._request_action("tactics")
		if frames == 6 and screen.phase == "LIVE":
			screen._request_action("clutch")
	_check(_got_result, "finished が発火する")
	_check(_result.get("win") is bool, "result.win が bool")
	_check(_result.get("summary") is Dictionary, "summary が Dictionary")
	_check(_result.get("rewards") is Array, "rewards が Array")
	_check(game.match_log.size() == 1, "record_match は1回だけ")
	_check(not mock.notices.is_empty(), "負傷者の交代通知")
	_check(mock.sounds.has("point"), "得点音")
	_check(int(mock.sounds.get("whistle", 0)) >= 2, "試合開始・終了の笛")
	_check(mock.sounds.has("win") or mock.sounds.has("lose"), "結果音")
	_check(mock.sounds.has("cheer"), "指名カットイン")
	if _got_result:
		var before: int = game.match_log.size()
		screen._apply_rewards()
		screen._finish_result()
		_check(game.match_log.size() == before, "育成と記録の二重反映防止")
		_check(screen.sim.rally_count == int(mock.sounds.get("point", 0)), "毎ラリーで得点音を1回")
		_check(screen.sim.finished, "シミュレーター完走")
		for id: String in Chars.PLAYER_IDS:
			var expected: int = 22 if id in screen._initial_ids else 15
			_check(int(game.fatigue(id)) == expected, id + " の疲労反映")
		print("SMOKE_RESULT win=%s sets=%s rallies=%d frames=%d rewards=%d records=%d" % [str(_result.win), str(screen.sim.sets), screen.sim.rally_count, frames, (_result.rewards as Array).size(), game.match_log.size()])
	screen.queue_free()
	await process_frame
	await _test_pause_and_modal(game, mock)
	await _test_optional_host(game)
	mock.queue_free()
	await process_frame
	print("SMOKE_MATCH " + ("FAIL" if _failed else "PASS"))
	quit(1 if _failed else 0)

func _test_pause_and_modal(game: Node, mock: MockHost) -> void:
	game.new_game(13579)
	var screen: MatchScreen = MatchScreen.new()
	screen.setup(mock, "haru_nat", 4)
	root.add_child(screen)
	await process_frame
	screen._start_match()
	screen._set_speed(4.0)
	await process_frame
	await process_frame
	screen._toggle_pause()
	await process_frame
	var count: int = screen.sim.rally_count
	var position: Vector2 = screen._ball.position
	for i: int in 6:
		await process_frame
	_check(screen.sim.rally_count == count, "一時停止中に次のラリーへ進まない")
	_check(screen._ball.position.distance_to(position) < 0.5, "一時停止中にボールが止まる")
	screen._request_action("tactics")
	var frames: int = 0
	while not screen._modal_open and frames < 5000:
		await process_frame
		frames += 1
	_check(screen._modal_open, "一時停止したラリーから作戦モーダルへ到達する")
	if screen._modal_open:
		var subs_before: int = screen.sim.subs_left
		screen._select_sub_slot("OH1")
		screen._substitute("OH1", "akari")
		_check(str(screen.sim.lineup.OH1) == "akari", "選手交代")
		_check(screen.sim.subs_left == subs_before - 1, "交代枠を1回消費")
		_check("akari" in screen._participants, "途中出場の履歴")
		screen._choose_plan("d", "dig")
		_check(str(screen.sim.plan.d) == "dig" and str(game.tactics.d) == "dig", "試合中の作戦反映")
		var modal_count: int = screen.sim.rally_count
		for i: int in 6:
			await process_frame
		_check(screen.sim.rally_count == modal_count, "モーダル中の進行停止")
		screen._answer_modal("continue")
		await process_frame
		await process_frame
		_check(screen._paused, "モーダルを閉じても手動の一時停止を保持")
		screen._toggle_pause()
		await process_frame
	# await と Tween が動いている状態で破棄しても例外が出ないこと。
	screen.queue_free()
	for i: int in 4:
		await process_frame
	var modal_screen: MatchScreen = MatchScreen.new()
	modal_screen.setup(mock, "ih_pref", 0)
	root.add_child(modal_screen)
	await process_frame
	modal_screen._start_match()
	modal_screen._paused = true
	modal_screen._request_action("clutch")
	for i: int in 4:
		await process_frame
	_check(modal_screen._modal_open, "破棄テスト用の指名モーダル")
	modal_screen.queue_free()
	for i: int in 4:
		await process_frame
	print("SMOKE_CONTROLS pause/modal/substitute/free PASS")

func _test_optional_host(game: Node) -> void:
	game.new_game(2468)
	var limited: LimitedHost = LimitedHost.new()
	limited.game = game
	root.add_child(limited)
	var screen: MatchScreen = MatchScreen.new()
	screen.setup(limited, "ih_pref", 0)
	root.add_child(screen)
	await process_frame
	var order: Button = _find_button(screen, "オーダー変更")
	_check(order != null and order.disabled, "open_lineup 未実装なら無効化")
	screen.queue_free()
	limited.queue_free()
	await process_frame
	print("SMOKE_OPTIONAL_HOST PASS")

func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text:
		return node as Button
	for child: Node in node.get_children():
		var found: Button = _find_button(child, text)
		if found != null:
			return found
	return null

func _on_finished(result: Dictionary) -> void:
	_check(not _got_result, "finished は1回だけ")
	_got_result = true
	_result = result
