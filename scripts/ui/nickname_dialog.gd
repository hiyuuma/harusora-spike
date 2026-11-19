extends Control
## ランキングに表示するニックネームの設定（1〜12文字）。
const UI = preload("res://scripts/ui/ui_kit.gd")

signal closed(changed: bool)

var host: Node
var _edit: LineEdit
var _err: Label
var _ok: Button
var _later: Button
var _busy := false

func setup(h: Node) -> void:
	host = h

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.14, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := UI.panel(Color(1, 1, 1, 0.97), 22, true, Vector4(34, 26, 34, 26))
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -330
	p.offset_right = 330
	p.offset_top = -190
	p.offset_bottom = 190
	add_child(p)
	var v := UI.vbox(12)
	p.add_child(v)
	v.add_child(UI.label("ニックネームを決めよう", 30, UI.INK))
	v.add_child(UI.wrap_label("全国ランキングに表示される名前です（1〜12文字）。Manusのアカウント名は公開されません。", 18, UI.INK_SOFT))
	_edit = LineEdit.new()
	_edit.max_length = 12
	_edit.placeholder_text = "例：はるかぜ監督"
	_edit.text = Online.nickname if Online.nickname_set else ""
	_edit.custom_minimum_size = Vector2(0, 54)
	_edit.add_theme_font_size_override("font_size", 26)
	_edit.add_theme_color_override("font_color", UI.INK)
	_edit.add_theme_color_override("font_placeholder_color", Color(0.45, 0.5, 0.6, 0.7))
	_edit.add_theme_color_override("caret_color", UI.SKY_DEEP)
	_edit.add_theme_stylebox_override("normal", UI.box(Color("f2f8ff"), 12, Color(0.75, 0.86, 0.97), 2, false, Vector4(14, 8, 14, 8)))
	_edit.add_theme_stylebox_override("focus", UI.box(Color.WHITE, 12, UI.SKY, 3, false, Vector4(14, 8, 14, 8)))
	_edit.text_submitted.connect(func(_t: String) -> void: _save())
	v.add_child(_edit)
	_err = UI.label("", 18, Color("e0457b"))
	v.add_child(_err)
	var h := UI.hbox(14)
	_later = UI.flat_button("あとで", 22, Vector2(0, 52))
	_later.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_later.pressed.connect(func() -> void:
		host.sfx("cancel")
		closed.emit(false))
	_ok = UI.button("決定", UI.ORANGE, 22, Vector2(0, 52))
	_ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ok.pressed.connect(_save)
	h.add_child(_later)
	h.add_child(_ok)
	v.add_child(h)
	_edit.grab_focus.call_deferred()

func _save() -> void:
	if _busy:
		return
	_busy = true
	_ok.disabled = true
	_later.disabled = true
	_err.text = "保存中…"
	var err: String = await Online.set_nickname(_edit.text)
	if not is_inside_tree():
		return
	_busy = false
	_ok.disabled = false
	_later.disabled = false
	if err != "":
		_err.text = err
		return
	host.sfx("confirm")
	host.toast("ニックネームを「%s」にしました。" % Online.nickname, Color("3fb8af"))
	closed.emit(true)
