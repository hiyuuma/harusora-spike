extends Control
## セーブ・ロード用のスロット選択ダイアログ。

const Chars = preload("res://scripts/data/chars.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")

signal closed(slot: String)

var host: Node
var mode := "load"

func setup(h: Node, m: String) -> void:
	host = h
	mode = m

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.14, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := UI.panel(Color(1, 1, 1, 0.97), 24, true, Vector4(30, 22, 30, 22))
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -400
	p.offset_right = 400
	p.offset_top = -280
	p.offset_bottom = 280
	add_child(p)
	var v := UI.vbox(12)
	p.add_child(v)
	var head := UI.hbox(10)
	head.add_child(UI.label("セーブする" if mode == "save" else "つづきから選ぶ", 30, UI.INK))
	head.add_child(UI.spacer(0, 0, true))
	var close := UI.flat_button("閉じる", 20, Vector2(110, 44))
	close.pressed.connect(func() -> void:
		host.sfx("cancel")
		closed.emit(""))
	head.add_child(close)
	v.add_child(head)
	var note := "旬のはじめに自動でセーブされます。手動セーブは、いまの育成の進み具合をそのまま保存します。" if mode == "save" else "セーブデータを選んでください。"
	v.add_child(UI.wrap_label(note, 17, UI.INK_SOFT))
	for sid: String in host.save_store.SLOT_IDS:
		v.add_child(_slot_row(sid))

func _slot_row(sid: String) -> Control:
	var summary: Dictionary = host.save_store.slot_summary(sid)
	var empty := summary.is_empty()
	var is_auto := sid == "auto"
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 92)
	b.add_theme_stylebox_override("normal", UI.box(Color("eef6ff") if not empty else Color("f1f3f6"), 16, Color("b9d6f5"), 2, false, Vector4(18, 8, 18, 8)))
	b.add_theme_stylebox_override("hover", UI.box(Color("dcedff"), 16, UI.SKY, 3, false, Vector4(18, 8, 18, 8)))
	b.add_theme_stylebox_override("pressed", UI.box(Color("c9e2fb"), 16, UI.SKY_DEEP, 3, false, Vector4(18, 8, 18, 8)))
	b.add_theme_stylebox_override("disabled", UI.box(Color("eceff3"), 16, Color("d5dbe3"), 2, false, Vector4(18, 8, 18, 8)))
	b.focus_mode = Control.FOCUS_ALL
	var disabled_it: bool = (mode == "load" and empty) or (mode == "save" and is_auto)
	b.disabled = disabled_it
	var row := UI.hbox(16)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18
	row.offset_right = -18
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_text := "オートセーブ" if is_auto else "スロット %s" % sid
	var nm := UI.label(name_text, 24, UI.SKY_DEEP)
	nm.custom_minimum_size = Vector2(190, 0)
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(nm)
	if empty:
		var e := UI.label("（空き）", 22, UI.INK_SOFT)
		e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(e)
	else:
		var info := UI.vbox(2)
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.add_child(UI.label("%s   チーム総合 %d" % [str(summary.get("label", "")), int(summary.get("team", 0))], 24, UI.INK))
		var best := str(summary.get("bond_top", ""))
		var ts := Time.get_datetime_dict_from_unix_time(int(summary.get("saved_at", 0)))
		var when := "%d/%d %02d:%02d" % [int(ts.month), int(ts.day), int(ts.hour), int(ts.minute)]
		info.add_child(UI.label("いちばん仲良し：%s   保存 %s" % [best, when], 17, UI.INK_SOFT))
		row.add_child(info)
	b.add_child(row)
	b.pressed.connect(func() -> void: _picked(sid))
	return b

func _picked(sid: String) -> void:
	host.sfx("confirm")
	if mode == "load":
		closed.emit(sid)
		return
	var ok: bool = host.save_game(sid)
	host.toast("スロット%sにセーブしました。" % sid if ok else "セーブに失敗しました。", Color("3fb8af") if ok else Color("e0457b"))
	closed.emit(sid)
