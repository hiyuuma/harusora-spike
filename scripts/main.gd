extends Control
## ルート。画面の切り替え、効果音、トースト、セーブ、ゲーム進行(Flow)を担当する。

const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const SfxBank = preload("res://scripts/sfx_bank.gd")
const Flow = preload("res://scripts/flow.gd")
const StoryScreen = preload("res://scripts/ui/story_screen.gd")
const TitleScreen = preload("res://scripts/ui/title_screen.gd")
const RosterScreen = preload("res://scripts/ui/roster_screen.gd")

var game: Node
var save_store: Node
var story_data: Dictionary = {}
var screen_layer: Control
var overlay_layer: Control
var toast_layer: VBoxContainer
var fade_rect: ColorRect
var current_screen: Control
var flow: Node
var _music_names := {
	"title": "music.title", "home": "music.home", "story": "music.story",
	"match": "music.match", "ending": "music.ending",
}
var _sfx_names := {
	"confirm": "ui.confirm", "cancel": "ui.cancel", "select": "ui.select", "point": "sfx.point",
	"ace": "sfx.ace", "block": "sfx.block", "whistle": "sfx.whistle", "win": "game.victory",
	"lose": "game.defeat", "cheer": "sfx.cheer", "cutin": "sfx.cutin", "grow": "sfx.grow",
}
var _cur_music := ""

func _ready() -> void:
	game = Game
	save_store = SaveStore
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_story()
	_setup_audio()
	var bg := ColorRect.new()
	bg.color = Color("dcecff")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	screen_layer = Control.new()
	screen_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen_layer)
	overlay_layer = Control.new()
	overlay_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay_layer)
	toast_layer = UI.vbox(8)
	toast_layer.anchor_left = 0.5
	toast_layer.anchor_right = 0.5
	toast_layer.offset_left = -240
	toast_layer.offset_right = 240
	toast_layer.offset_top = 70
	toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_layer)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.03, 0.06, 0.14, 0.0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade_rect)
	flow = Flow.new()
	flow.name = "Flow"
	flow.main = self
	add_child(flow)
	show_title()

func _load_story() -> void:
	var f := FileAccess.open("res://config/story.json", FileAccess.READ)
	if f == null:
		push_error("story.json missing")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		story_data = (parsed as Dictionary).get("events", {})

func _setup_audio() -> void:
	var bank: Dictionary = SfxBank.build_all()
	for cue: String in bank.keys():
		AudioDirector.register_stream(cue, bank[cue])
	var tracks := {"music.title": "title", "music.home": "home", "music.story": "story", "music.match": "match", "music.ending": "story"}
	for cue: String in tracks.keys():
		AudioDirector.register_cue(cue, "res://assets/audio/%s.mp3" % tracks[cue])

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		AudioDirector.unlock_audio()
		if _cur_music != "":
			AudioDirector.play_music(str(_music_names[_cur_music]))

# ---------------------------------------------------------------- 共通API
func sfx(sound: String) -> void:
	var cue: String = str(_sfx_names.get(sound, ""))
	if cue != "":
		AudioDirector.play_cue(cue)

func music(name_id: String) -> void:
	if name_id == _cur_music:
		return
	_cur_music = name_id
	if name_id == "":
		AudioDirector.stop_music(0.6)
	else:
		AudioDirector.play_music(str(_music_names[name_id]), 0.8)

func toast(text: String, color: Color = Color("ff6fa3")) -> void:
	if text == "":
		return
	var c := UI.chip(text, color, 20)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toast_layer.add_child(c)
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.18)
	tw.tween_interval(2.4)
	tw.tween_property(c, "modulate:a", 0.0, 0.4)
	tw.tween_callback(c.queue_free)

func fade_black(dur: float = 0.3) -> void:
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, dur)
	await tw.finished

func unfade(dur: float = 0.3) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, dur)
	await tw.finished
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

## 現在の画面を新しい画面に置き換える
func set_screen(node: Control) -> void:
	var old := current_screen
	current_screen = node
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_layer.add_child(node)
	node.modulate.a = 0.0
	var tw := node.create_tween()
	tw.tween_property(node, "modulate:a", 1.0, 0.22)
	if old != null and is_instance_valid(old):
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw2 := old.create_tween()
		tw2.tween_interval(0.22)
		tw2.tween_callback(old.queue_free)

func show_overlay(node: Control) -> void:
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_layer.add_child(node)
	overlay_layer.mouse_filter = Control.MOUSE_FILTER_PASS

func close_overlay(node: Control) -> void:
	if is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame
	if overlay_layer.get_child_count() == 0:
		overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE

func play_event(eid: String, skip_seen: bool = false) -> void:
	if not story_data.has(eid):
		push_warning("event not found: " + eid)
		return
	var seen_before: bool = game.event_seen(eid)
	var s := StoryScreen.new()
	s.setup(self, eid, skip_seen and seen_before)
	set_screen(s)
	await s.finished
	game.finish_event(eid)

func open_lineup() -> Node:
	var r := RosterScreen.new()
	r.setup(self, "lineup")
	return r

# ---------------------------------------------------------------- セーブ
func save_summary() -> Dictionary:
	var top := ""
	var rows: Array = game.bond_ranking()
	if rows.size() > 0:
		top = Chars.display_name(str((rows[0] as Dictionary).id))
	return {
		"label": Sched.turn_label(game.turn), "turn": game.turn,
		"team": int(round(game.team_rating())), "bond_top": top,
	}

func save_game(slot: String) -> bool:
	return save_store.write_slot(slot, game.to_dict(), save_summary())

func autosave() -> void:
	save_game("auto")

# ---------------------------------------------------------------- 画面遷移
func show_title() -> void:
	music("title")
	var t := TitleScreen.new()
	t.setup(self)
	set_screen(t)
	t.choice.connect(_on_title_choice)

func _on_title_choice(kind: String, arg: String) -> void:
	match kind:
		"new":
			await fade_black(0.4)
			game.new_game()
			flow.start(false)
			await unfade(0.3)
		"load":
			var d: Dictionary = save_store.read_slot(arg)
			if d.is_empty() or not game.from_dict(d.game):
				toast("セーブデータを読み込めませんでした。", Color("e0457b"))
				return
			await fade_black(0.4)
			flow.start(true)
			await unfade(0.3)

func return_to_title() -> void:
	flow.stop()
	await fade_black(0.3)
	show_title()
	await unfade(0.3)
