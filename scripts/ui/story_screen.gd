extends Control
## ノベル形式の会話再生。config/story.json のイベントを実行する。

const Chars = preload("res://scripts/data/chars.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")

signal finished

const POS_X := {"left": 0.2, "center": 0.5, "right": 0.8}
const BG_PATHS := "res://assets/backgrounds/%s.webp"

var host: Node
var event_id := ""
var ops: Array = []
var labels: Dictionary = {}
var pc := 0
var cur_who := ""

var bg_a: TextureRect
var bg_b: TextureRect
var cg_rect: TextureRect
var sprite_layer: Control
var sprites: Dictionary = {}
var sprite_pos: Dictionary = {}
var box: PanelContainer
var name_chip: PanelContainer
var name_label: Label
var text_label: Label
var next_mark: Label
var choice_layer: Control
var title_layer: ColorRect
var title_label: Label
var flash_rect: ColorRect
var shake_root: Control
var log_panel: Control
var log_list: VBoxContainer
var auto_btn: Button
var skip_btn: Button
var toast_box: VBoxContainer

var _typing := false
var _type_t := 0.0
var _type_total := 0
var _waiting := false
var _auto := false
var _skip := false
var _running := false
var _history: Array = []
var _auto_timer := 0.0
var _text_speed := 55.0
var _skip_seen := false

signal _advanced
signal _chosen(idx: int)

func setup(h: Node, eid: String, skip_seen: bool = false) -> void:
	host = h
	event_id = eid
	_skip_seen = skip_seen

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build()
	_run.call_deferred()

func _build() -> void:
	shake_root = Control.new()
	shake_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	shake_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shake_root)
	bg_a = _make_bg_rect()
	bg_b = _make_bg_rect()
	bg_b.modulate.a = 0.0
	sprite_layer = Control.new()
	sprite_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	sprite_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(sprite_layer)
	cg_rect = _make_bg_rect()
	cg_rect.modulate.a = 0.0
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.04, 0.08, 0.18, 0.0))
	g.set_color(1, Color(0.04, 0.08, 0.18, 0.78))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 128
	grad.texture = gt
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.anchor_top = 0.62
	grad.anchor_right = 1.0
	grad.anchor_bottom = 1.0
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(grad)
	box = PanelContainer.new()
	box.anchor_left = 0.0
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = 48
	box.offset_right = -48
	box.offset_top = -196
	box.offset_bottom = -22
	box.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.12, 0.26, 0.78), 22, Color(1, 1, 1, 0.5), 2, true, Vector4(34, 20, 34, 16)))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(box)
	text_label = Label.new()
	text_label.add_theme_font_size_override("font_size", 28)
	text_label.add_theme_color_override("font_color", Color.WHITE)
	text_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(text_label)
	next_mark = UI.label("▼", 20, Color("ffe066"))
	next_mark.anchor_left = 1.0
	next_mark.anchor_right = 1.0
	next_mark.anchor_top = 1.0
	next_mark.anchor_bottom = 1.0
	next_mark.offset_left = -92
	next_mark.offset_top = -62
	next_mark.visible = false
	shake_root.add_child(next_mark)
	name_chip = PanelContainer.new()
	name_chip.anchor_top = 1.0
	name_chip.anchor_bottom = 1.0
	name_chip.offset_left = 78
	name_chip.offset_top = -234
	name_chip.offset_bottom = -190
	name_chip.add_theme_stylebox_override("panel", UI.box(Color("ff9a3c"), 14, Color.WHITE, 2, true, Vector4(24, 4, 24, 4)))
	name_label = UI.label("", 26, Color.WHITE)
	name_chip.add_child(name_label)
	name_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(name_chip)
	var top := UI.hbox(8)
	top.anchor_left = 1.0
	top.anchor_right = 1.0
	top.offset_left = -330
	top.offset_top = 14
	top.offset_right = -16
	var log_btn := UI.flat_button("ログ", 18, Vector2(80, 40))
	log_btn.pressed.connect(_show_log)
	auto_btn = UI.flat_button("オート", 18, Vector2(96, 40))
	auto_btn.toggle_mode = true
	auto_btn.toggled.connect(func(on: bool) -> void:
		_auto = on
		if on:
			_skip = false
			skip_btn.set_pressed_no_signal(false))
	skip_btn = UI.flat_button("スキップ", 18, Vector2(112, 40))
	skip_btn.toggle_mode = true
	skip_btn.toggled.connect(func(on: bool) -> void:
		_skip = on
		if on:
			_auto = false
			auto_btn.set_pressed_no_signal(false)
			if _typing:
				_finish_typing())
	top.add_child(log_btn)
	top.add_child(auto_btn)
	top.add_child(skip_btn)
	shake_root.add_child(top)
	choice_layer = Control.new()
	choice_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	choice_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(choice_layer)
	toast_box = UI.vbox(6)
	toast_box.offset_left = 24
	toast_box.offset_top = 16
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(toast_box)
	flash_rect = ColorRect.new()
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(flash_rect)
	title_layer = ColorRect.new()
	title_layer.color = Color(0.03, 0.06, 0.14, 0.0)
	title_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label = UI.label("", 44, Color.WHITE)
	title_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.modulate.a = 0.0
	title_layer.add_child(title_label)
	shake_root.add_child(title_layer)
	box.visible = false
	name_chip.visible = false

func _make_bg_rect() -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(t)
	return t

func _process(delta: float) -> void:
	if _typing:
		var spd: float = _text_speed * (6.0 if _skip else 1.0)
		_type_t += delta * spd
		var n := int(_type_t)
		if n >= _type_total:
			_finish_typing()
		else:
			text_label.visible_characters = n
	elif _waiting:
		next_mark.modulate.a = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
		if _skip:
			_auto_timer += delta
			if _auto_timer > 0.06:
				_auto_timer = 0.0
				_trigger_advance()
		elif _auto:
			_auto_timer += delta
			var wait_s: float = 0.9 + float(_type_total) * 0.045
			if _auto_timer > wait_s:
				_auto_timer = 0.0
				_trigger_advance()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_on_click()

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
			get_viewport().set_input_as_handled()
			_on_click()

func _on_click() -> void:
	if log_panel != null:
		return
	if _typing:
		_finish_typing()
	elif _waiting:
		_trigger_advance()

func _trigger_advance() -> void:
	if _waiting:
		_waiting = false
		next_mark.visible = false
		_advanced.emit()

func _finish_typing() -> void:
	_typing = false
	text_label.visible_characters = -1
	_waiting = true
	_auto_timer = 0.0
	next_mark.visible = true

# ---------------------------------------------------------------- 実行
func _run() -> void:
	var data: Dictionary = host.story_data
	if not data.has(event_id):
		push_error("missing event: " + event_id)
		finished.emit()
		return
	_running = true
	ops = data[event_id].ops
	labels = data[event_id].labels
	_text_speed = float(host.game.tune("ui.text_speed", 55.0))
	if _skip_seen:
		_skip = true
		skip_btn.set_pressed_no_signal(true)
	pc = 0
	while pc < ops.size() and _running:
		var op: Array = ops[pc]
		pc += 1
		await _exec(op)
	_running = false
	await _fade_out()
	finished.emit()

func _fade_out() -> void:
	var tw := create_tween()
	tw.tween_property(shake_root, "modulate:a", 0.0, 0.25)
	await tw.finished

func _exec(op: Array) -> void:
	match str(op[0]):
		"title":
			await _show_title(str(op[1]))
		"say":
			await _say(str(op[1]), str(op[2]), str(op[3]))
		"choice":
			await _choice(op[1])
		"bg":
			await _set_bg(str(op[1]))
		"cg":
			await _show_cg(str(op[1]))
		"cgoff":
			await _hide_cg()
		"show":
			_show_sprite(str(op[1]), str(op[2]), str(op[3]))
			if not _skip:
				await get_tree().create_timer(0.12).timeout
		"expr":
			_set_expr(str(op[1]), str(op[2]))
		"hide":
			_hide_sprite(str(op[1]))
		"hideall":
			for id: String in sprites.keys():
				_hide_sprite(id)
		"wait":
			if not _skip:
				await get_tree().create_timer(float(op[1])).timeout
		"shake":
			_shake()
		"flash":
			_flash()
		"goto":
			_goto(str(op[1]))
		"if":
			if host.game.check_cond(op[1]):
				_goto(str(op[2]))
		"fx":
			_apply_fx(op[1])
		"end":
			pc = ops.size()

func _goto(label: String) -> void:
	if labels.has(label):
		pc = int(labels[label])
	else:
		push_warning("missing label " + label)

func _apply_fx(fx: Array) -> void:
	var msg: String = host.game.apply_effect(fx)
	if msg != "":
		_toast(msg, str(fx[0]))

func _toast(msg: String, kind: String) -> void:
	var col := Color("ff6fa3")
	match kind:
		"stat": col = Color("ff9a3c")
		"team": col = Color("3fb8af")
		"scout": col = Color("4f7fd9")
		"flag": col = Color("f4b942")
	var c := UI.chip(msg, col, 20)
	toast_box.add_child(c)
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.2)
	tw.tween_property(c, "modulate:a", 0.0, 0.4)
	tw.tween_callback(c.queue_free)

# ---------------------------------------------------------------- 表示
func _show_title(text: String) -> void:
	title_label.text = text
	title_layer.color.a = 0.0
	box.visible = false
	name_chip.visible = false
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(title_layer, "color:a", 0.88, 0.35)
	tw.tween_property(title_label, "modulate:a", 1.0, 0.5)
	await tw.finished
	if not _skip:
		await get_tree().create_timer(1.5).timeout
	var tw2 := create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(title_layer, "color:a", 0.0, 0.4)
	tw2.tween_property(title_label, "modulate:a", 0.0, 0.3)
	await tw2.finished

func _set_bg(id: String) -> void:
	var path := BG_PATHS % id
	if id == "black":
		path = ""
	var t: Texture2D = UI.tex(path) if path != "" else null
	if _skip:
		bg_a.texture = t
		bg_a.modulate.a = 1.0
		bg_b.modulate.a = 0.0
		return
	bg_b.texture = t
	bg_b.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(bg_b, "modulate:a", 1.0, 0.45)
	await tw.finished
	bg_a.texture = bg_b.texture
	bg_b.modulate.a = 0.0

func _show_cg(id: String) -> void:
	var t: Texture2D = UI.tex("res://assets/cg/%s.webp" % id)
	host.save_store.unlock_cg(id)
	cg_rect.texture = t
	for sid: String in sprites.keys():
		sprites[sid].visible = false
	var tw := create_tween()
	tw.tween_property(cg_rect, "modulate:a", 1.0, 0.5)
	await tw.finished

func _hide_cg() -> void:
	var tw := create_tween()
	tw.tween_property(cg_rect, "modulate:a", 0.0, 0.45)
	await tw.finished
	for sid: String in sprites.keys():
		sprites[sid].visible = true

func _show_sprite(id: String, expr: String, pos: String) -> void:
	var tr: TextureRect
	var fresh := false
	if sprites.has(id):
		tr = sprites[id]
	else:
		tr = TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite_layer.add_child(tr)
		sprites[id] = tr
		fresh = true
	tr.texture = UI.tex(Chars.sprite_path(id, expr))
	var vs: Vector2 = size if size.x > 10.0 else Vector2(1280, 720)
	var h: float = vs.y * 1.04
	var w: float = h * 2.0 / 3.0
	tr.size = Vector2(w, h)
	var x: float = vs.x * float(POS_X.get(pos, 0.5)) - w / 2.0
	var y: float = vs.y - h + 30.0
	sprite_pos[id] = pos
	if fresh:
		tr.position = Vector2(x, y + 24)
		tr.modulate.a = 0.0
		var tw := tr.create_tween().set_parallel(true)
		tw.tween_property(tr, "position:y", y, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(tr, "modulate:a", 1.0, 0.3)
	else:
		var tw2 := tr.create_tween()
		tw2.tween_property(tr, "position", Vector2(x, y), 0.25)

func _set_expr(id: String, expr: String) -> void:
	if sprites.has(id):
		sprites[id].texture = UI.tex(Chars.sprite_path(id, expr))

func _hide_sprite(id: String) -> void:
	if not sprites.has(id):
		return
	var tr: TextureRect = sprites[id]
	sprites.erase(id)
	sprite_pos.erase(id)
	var tw := tr.create_tween()
	tw.tween_property(tr, "modulate:a", 0.0, 0.2)
	tw.tween_callback(tr.queue_free)

func _shake() -> void:
	if host.game.tune("ui.reduced_motion", 0.0) > 0.5:
		return
	var tw := create_tween()
	for i in 6:
		tw.tween_property(shake_root, "position", Vector2(randf_range(-10, 10), randf_range(-8, 8)), 0.04)
	tw.tween_property(shake_root, "position", Vector2.ZERO, 0.04)

func _flash() -> void:
	flash_rect.color.a = 0.9
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, 0.5)

func _highlight(who: String) -> void:
	for id: String in sprites.keys():
		var tr: TextureRect = sprites[id]
		var target := Color(1, 1, 1, 1)
		if who != "" and who != id and Chars.has(who):
			target = Color(0.72, 0.74, 0.8, 1)
		var tw := tr.create_tween()
		tw.tween_property(tr, "self_modulate", target, 0.15)

func _say(who: String, ex: String, text: String) -> void:
	if ex != "" and sprites.has(who):
		_set_expr(who, ex)
	cur_who = who
	box.visible = true
	var shown_name: String = Chars.display_name(who)
	if who == "narr" or shown_name == "":
		name_chip.visible = false
		text_label.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	else:
		name_chip.visible = true
		name_label.text = shown_name
		var col: Color = Chars.color_of(who)
		name_chip.add_theme_stylebox_override("panel", UI.box(col, 14, Color.WHITE, 2, true, Vector4(24, 4, 24, 4)))
		text_label.add_theme_color_override("font_color", Color.WHITE)
	_highlight(who)
	text_label.text = text
	_history.append({"who": shown_name, "text": text})
	_type_total = text.length()
	_type_t = 0.0
	if _skip:
		_finish_typing()
	else:
		text_label.visible_characters = 0
		_typing = true
		_waiting = false
		next_mark.visible = false
	await _advanced

func _choice(options: Array) -> void:
	_skip = false
	skip_btn.set_pressed_no_signal(false)
	_auto = false
	auto_btn.set_pressed_no_signal(false)
	box.visible = true
	UI.clear(choice_layer)
	var col := UI.vbox(14)
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0.42
	col.anchor_bottom = 0.42
	col.offset_left = -430
	col.offset_right = 430
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	choice_layer.add_child(col)
	choice_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var hint := UI.label("あなたの返事は？", 22, Color("ffe066"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)
	var idx := 0
	for opt: Dictionary in options:
		var b := Button.new()
		b.text = str(opt.text)
		b.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		b.custom_minimum_size = Vector2(0, 66)
		UI.style_button(b, Color(0.08, 0.2, 0.42, 0.92), Color.WHITE, 24, 18)
		b.add_theme_stylebox_override("normal", UI.box(Color(0.1, 0.22, 0.46, 0.93), 18, Color("9fd0ff"), 3, true, Vector4(22, 10, 22, 10)))
		b.add_theme_stylebox_override("hover", UI.box(Color("2d6fcb"), 18, Color("ffe066"), 3, true, Vector4(22, 10, 22, 10)))
		var i := idx
		b.pressed.connect(func() -> void: _chosen.emit(i))
		col.add_child(b)
		idx += 1
		UI.fade_in(b, 0.2)
	var chosen: int = await _chosen
	choice_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.clear(choice_layer)
	var o: Dictionary = options[chosen]
	_history.append({"who": "あなた", "text": "「選択」" + str(o.text)})
	for fx: Array in o.fx:
		_apply_fx(fx)
	if str(o.goto) != "":
		_goto(str(o.goto))

# ---------------------------------------------------------------- ログ
func _show_log() -> void:
	if log_panel != null:
		return
	log_panel = Control.new()
	log_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.14, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	log_panel.add_child(dim)
	var p := UI.panel(Color(1, 1, 1, 0.95), 20, true, Vector4(24, 18, 24, 18))
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 120
	p.offset_right = -120
	p.offset_top = 50
	p.offset_bottom = -50
	log_panel.add_child(p)
	var v := UI.vbox(10)
	p.add_child(v)
	var head := UI.hbox(10)
	head.add_child(UI.label("会話ログ", 26, UI.INK))
	head.add_child(UI.spacer(0, 0, true))
	var close := UI.flat_button("閉じる", 20, Vector2(110, 42))
	close.pressed.connect(func() -> void:
		log_panel.queue_free()
		log_panel = null)
	head.add_child(close)
	v.add_child(head)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	log_list = UI.vbox(8)
	log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(log_list)
	for h: Dictionary in _history:
		var row := UI.hbox(12)
		var nm := UI.label(str(h.who), 20, UI.SKY_DEEP)
		nm.custom_minimum_size = Vector2(90, 0)
		row.add_child(nm)
		row.add_child(UI.wrap_label(str(h.text), 20, UI.INK))
		log_list.add_child(row)
	add_child(log_panel)
	await get_tree().process_frame
	sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
