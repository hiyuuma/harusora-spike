extends SceneTree
## godot --headless -s tools/smoke_roster.gd
## ROSTER_CAPTURE_DIR=/absolute/path xvfb-run -a godot -s tools/smoke_roster.gd

const Chars = preload("res://scripts/data/chars.gd")

class MockHost extends Node:
	var game: Node
	var messages: Array[String] = []
	var sounds: Array[String] = []

	func toast(text: String, color: Color = Color("ff6fa3")) -> void:
		assert(color.a > 0.0)
		messages.append(text)

	func sfx(sound_name: String) -> void:
		assert(sound_name in ["confirm", "cancel"])
		sounds.append(sound_name)

var _host: MockHost
var _game: Node
var _finished_count: int = 0
var _screen_script: Script


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	ProjectSettings.set_setting("debug/gdscript/warnings/treat_warnings_as_errors", true)
	_game = root.get_node("Game")
	_screen_script = load("res://scripts/ui/roster_screen.gd") as Script
	_host = MockHost.new()
	_host.game = _game
	root.add_child(_host)
	for mode: String in ["roster", "lineup"]:
		_game.new_game(142)
		var screen: Control = _screen_script.new() as Control
		screen.setup(_host, mode)
		screen.finished.connect(_on_finished)
		root.add_child(screen)
		await _frames(5)
		print("[layout] screen=", screen.size, " window=", root.size, " viewport=", root.get_visible_rect())
		assert(screen.size == Vector2(1280, 720), "Expected a full-screen 1280x720 control")
		_assert_lineup()
		if mode == "roster":
			await _capture("roster")
			for id: String in Chars.ALL_IDS:
				screen._select_member(id)
				await _frames(2)
				assert(screen._member == id)
				_assert_layout(screen)
			await _capture("manager")
			_game.players["hinata"].fatigue = 85.0
			_game.players["hinata"].bond = 65.0
			screen._select_member("hinata")
			await _frames(2)
			var portrait: TextureRect = _find_named(screen, "MemberPortrait") as TextureRect
			assert(portrait.texture.resource_path.ends_with("hinata_worried.webp"))
			_game.players["hinata"].fatigue = 10.0
			screen._select_member("hinata")
			await _frames(2)
			portrait = _find_named(screen, "MemberPortrait") as TextureRect
			assert(portrait.texture.resource_path.ends_with("hinata_smile.webp"))
			_game.set_flag("awaken_hinata")
			_game.set_flag("deep_hinata")
			_game.gain_stat("hinata", "ATK", 8.5)
			screen._select_member("hinata")
			await _frames(2)
			await _capture("awakened")
			screen._show_tab("lineup")
		else:
			assert(screen._tab_buttons.is_empty(), "Lineup-only mode must not show tabs")
		await _frames(4)
		_assert_layout(screen)
		await _capture(mode + "_lineup")
		assert(screen.debug_swap("S", "OH1"))
		assert(str(_game.lineup["OH1"]) == "tsubasa")
		_assert_lineup()
		assert(screen.debug_swap("OH1", "bench:akari"))
		assert(str(_game.lineup["OH1"]) == "akari")
		_assert_lineup()
		screen._select_card("S")
		await _frames(3)
		_assert_layout(screen)
		await _capture(mode + "_selection")
		assert(screen._swap_preview("OH1") != "")
		screen._select_card("S")
		assert(screen._selected.is_empty())
		var before: float = _game.team_rating()
		assert(screen.auto_lineup())
		assert(_game.team_rating() + 0.0001 >= before)
		_assert_lineup()
		var best: float = _brute_best(_game.SLOT_KEYS, Chars.PLAYER_IDS, 0, 0)
		assert(absf(_game.team_rating() * 7.0 - best) < 0.001, "Auto lineup must be globally optimal")
		assert(screen.restore_lineup())
		assert(_game.lineup == _game.DEFAULT_LINEUP)
		_game.players["akari"].injured = 2
		_game.players["akari"].fatigue = 100.0
		screen._refresh_lineup()
		await _frames(3)
		_assert_layout(screen)
		var unchanged: Dictionary = _game.lineup.duplicate()
		assert(not screen.debug_swap("OH1", "akari"))
		assert(_game.lineup == unchanged)
		_game.players["akari"].injured = 0
		_game.players["hinata"].injured = 2
		screen._refresh_lineup()
		await _frames(3)
		_assert_layout(screen)
		await _capture(mode + "_injury")
		assert(screen.debug_swap("OH1", "akari"), "An injured starter may leave the court")
		_assert_lineup(true)
		assert(not screen.debug_swap("OH1", "hinata"))
		assert(screen.auto_lineup())
		_assert_lineup(true)
		assert(screen.restore_lineup())
		assert(str(_game.lineup["OH1"]) == "akari")
		_assert_lineup(true)
		_game.players["rei"].injured = 2
		unchanged = _game.lineup.duplicate()
		assert(not screen.auto_lineup())
		assert(not screen.restore_lineup())
		assert(_game.lineup == unchanged, "An impossible healthy lineup must not corrupt the current lineup")
		_assert_lineup()
		_game.players["rei"].injured = 0
		_game.lineup = _game.DEFAULT_LINEUP.duplicate()
		var messages_before: int = _host.messages.size()
		screen.close()
		assert(_finished_count == (1 if mode == "roster" else 2))
		assert(_host.messages.size() > messages_before, "Close must announce automatic injury substitutions")
		_assert_lineup(true)
		screen.close()
		assert(_finished_count == (1 if mode == "roster" else 2), "Finished must emit once")
		screen.queue_free()
		await _frames(4)
		print("[PASS] roster smoke mode=", mode)
	# Malformed old state: duplicate, absent key, unknown player.
	_game.new_game(142)
	_game.lineup = {"S": "tsubasa", "OH1": "tsubasa", "OH2": "missing"}
	var recovery: Control = _screen_script.new() as Control
	recovery.setup(_host, "lineup")
	root.add_child(recovery)
	await _frames(3)
	_assert_lineup(true)
	recovery.close()
	recovery.queue_free()
	await _frames(4)
	_game.new_game(142)
	for id: String in Chars.PLAYER_IDS:
		_game.players[id].fatigue = 100.0
		_game.players[id].bond = 100.0
		_game.players[id].injured = 2
	var boundary: Control = _screen_script.new() as Control
	boundary.setup(_host)
	root.add_child(boundary)
	await _frames(4)
	_assert_layout(boundary)
	await _capture("roster_boundary")
	boundary.close()
	boundary.queue_free()
	await _frames(3)
	_host.queue_free()
	await _frames(3)
	print("[PASS] all roster tests: roster, lineup, all 9 details, expressions, swaps, optimality, injury rejection, shortage, restore, close, recovery")
	quit(0)


func _assert_lineup(healthy: bool = false) -> void:
	var used: Array[String] = []
	for slot: String in _game.SLOT_KEYS:
		assert(_game.lineup.has(slot), "Missing lineup slot")
		var id: String = str(_game.lineup[slot])
		assert(id in Chars.PLAYER_IDS, "Invalid lineup player")
		assert(id not in used, "Duplicate lineup player")
		if healthy:
			assert(not _game.is_injured(id), "Injured starter")
		used.append(id)


func _assert_layout(screen: Control) -> void:
	var body: Control = screen._body
	for child: Node in body.get_children():
		if child is Container:
			var control: Container = child as Container
			assert(control.size.x <= body.size.x + 1.0, "Layout exceeds body width")
			if control.size.y > body.size.y + 1.0:
				print("[overflow] layout=", control.size, " min=", control.get_combined_minimum_size(), " body=", body.size)
			assert(control.size.y <= body.size.y + 1.0, "Layout exceeds body height")
	_check_card_content(screen)


func _check_card_content(node: Node) -> void:
	if node is Button and (node as Button).text.is_empty():
		var card: Button = node as Button
		if card.get_child_count() > 0 and card.get_child(0) is MarginContainer:
			var margin: MarginContainer = card.get_child(0) as MarginContainer
			assert(margin.size.x <= card.size.x + 1.0, "Card content exceeds width")
			if margin.size.y > card.size.y + 1.0:
				print("[overflow] card=", card.size, " content=", margin.size, " min=", margin.get_combined_minimum_size(), " path=", card.get_path())
			assert(margin.size.y <= card.size.y + 1.0, "Card content exceeds height")
	for child: Node in node.get_children():
		_check_card_content(child)


func _brute_best(slots: Array[String], ids: Array[String], depth: int, mask: int) -> float:
	if depth == slots.size():
		return 0.0
	var result: float = -INF
	for index: int in ids.size():
		var bit: int = 1 << index
		if (mask & bit) != 0:
			continue
		var score: float = _game.slot_rating(slots[depth], ids[index]) * _game.condition_factor(ids[index])
		result = maxf(result, score + _brute_best(slots, ids, depth + 1, mask | bit))
	return result


func _frames(count: int) -> void:
	for _frame: int in count:
		await process_frame


func _capture(name_value: String) -> void:
	var directory: String = OS.get_environment("ROSTER_CAPTURE_DIR")
	if directory.is_empty():
		return
	await create_timer(0.22).timeout
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	assert(image.save_png(directory.path_join(name_value + ".png")) == OK)


func _find_named(node: Node, node_name: String) -> Node:
	if str(node.name) == node_name:
		return node
	for child: Node in node.get_children():
		var found: Node = _find_named(child, node_name)
		if found != null:
			return found
	return null


func _on_finished() -> void:
	_finished_count += 1
