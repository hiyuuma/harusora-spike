extends Control
## ギャラリー: 解放したイベントCGとエンディング記録を見る。

const UI = preload("res://scripts/ui/ui_kit.gd")

signal finished

const CGS := [
	{"id": "cg_huddle", "name": "円陣"},
	{"id": "cg_fireworks", "name": "夏の夜の花火"},
	{"id": "cg_victory", "name": "歓喜の瞬間"},
	{"id": "cg_defeat", "name": "涙のあと"},
	{"id": "cg_graduation", "name": "卒業の日"},
]
const ENDINGS := [
	{"id": "champion", "name": "全国制覇エンド", "desc": "春高で優勝。"},
	{"id": "final", "name": "準優勝エンド", "desc": "春高決勝で惜敗。"},
	{"id": "nat", "name": "全国ベスト8エンド", "desc": "春高の舞台で戦い抜いた。"},
	{"id": "pref", "name": "県予選敗退エンド", "desc": "あと一歩届かなかった。"},
]

var host: Node
var _viewer: Control

func setup(h: Node) -> void:
	host = h

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.14, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := UI.panel(Color(1, 1, 1, 0.97), 24, true, Vector4(30, 22, 30, 22))
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 60
	p.offset_right = -60
	p.offset_top = 36
	p.offset_bottom = -36
	add_child(p)
	var v := UI.vbox(12)
	p.add_child(v)
	var head := UI.hbox(10)
	head.add_child(UI.label("ギャラリー", 32, UI.SKY_DEEP))
	head.add_child(UI.spacer(0, 0, true))
	var close := UI.flat_button("閉じる", 20, Vector2(110, 44))
	close.pressed.connect(func() -> void:
		host.sfx("cancel")
		finished.emit())
	head.add_child(close)
	v.add_child(head)
	var best: String = host.save_store.best_rank()
	v.add_child(UI.label("イベントCG（物語を進めると解放されます）   最高ランク：%s" % (best if best != "" else "なし"), 20, UI.INK_SOFT))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)
	for c: Dictionary in CGS:
		grid.add_child(_cg_card(c))
	v.add_child(UI.label("エンディング記録", 22, UI.INK))
	var er := UI.hbox(12)
	for e: Dictionary in ENDINGS:
		var n: int = host.save_store.ending_count(str(e.id))
		var pc := UI.panel(Color("eef6ff") if n > 0 else Color("eef0f3"), 14, false, Vector4(14, 8, 14, 8))
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := UI.vbox(2)
		col.add_child(UI.label(str(e.name) if n > 0 else "？？？", 20, UI.INK if n > 0 else UI.INK_SOFT))
		col.add_child(UI.label(("到達 %d回" % n) if n > 0 else "未到達", 16, UI.INK_SOFT))
		pc.add_child(col)
		er.add_child(pc)
	v.add_child(er)

func _cg_card(c: Dictionary) -> Control:
	var unlocked: bool = host.save_store.cg_unlocked(str(c.id))
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 168)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", UI.box(Color("dfe9f5"), 14, Color("b9d6f5"), 2, false, Vector4(6, 6, 6, 6)))
	b.add_theme_stylebox_override("hover", UI.box(Color("cfe3fa"), 14, UI.SKY, 3, false, Vector4(6, 6, 6, 6)))
	b.add_theme_stylebox_override("disabled", UI.box(Color("dfe3e9"), 14, Color("c5ccd6"), 2, false, Vector4(6, 6, 6, 6)))
	b.disabled = not unlocked
	if unlocked:
		var tr := TextureRect.new()
		tr.texture = UI.tex("res://assets/cg/%s.webp" % str(c.id))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 6
		tr.offset_top = 6
		tr.offset_right = -6
		tr.offset_bottom = -6
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tr)
		var chip := UI.chip(str(c.name), Color(0.05, 0.12, 0.28, 0.82), 17)
		chip.position = Vector2(14, 128)
		b.add_child(chip)
		b.pressed.connect(func() -> void: _view(str(c.id)))
	else:
		var l := UI.label("？？？", 30, Color("9aa6b6"))
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
	return b

func _view(cg_id: String) -> void:
	host.sfx("confirm")
	_viewer = Control.new()
	_viewer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewer.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewer.add_child(bg)
	var tr := TextureRect.new()
	tr.texture = UI.tex("res://assets/cg/%s.webp" % cg_id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewer.add_child(tr)
	var hint := UI.label("タップで閉じる", 18, Color(1, 1, 1, 0.8))
	hint.position = Vector2(20, 14)
	_viewer.add_child(hint)
	_viewer.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_viewer.queue_free())
	add_child(_viewer)
