extends Control
## 全国ランキング（上位30名）。閲覧はログインなしでも可能。
const UI = preload("res://scripts/ui/ui_kit.gd")

signal finished

var host: Node
var _list: VBoxContainer
var _foot: Label
var _loading := false
var _token := 0

func setup(h: Node) -> void:
	host = h

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.14, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := UI.panel(Color(1, 1, 1, 0.97), 24, true, Vector4(30, 22, 30, 22))
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -450
	p.offset_right = 450
	p.offset_top = -330
	p.offset_bottom = 330
	add_child(p)
	var v := UI.vbox(10)
	p.add_child(v)
	var head := UI.hbox(10)
	head.add_child(UI.label("全国ランキング", 32, UI.INK))
	head.add_child(UI.chip("1年間の合計点", UI.SKY, 16))
	head.add_child(UI.spacer(0, 0, true))
	var reload := UI.flat_button("更新", 20, Vector2(90, 44))
	reload.pressed.connect(func() -> void:
		host.sfx("confirm")
		_load())
	head.add_child(reload)
	var close := UI.flat_button("閉じる", 20, Vector2(110, 44))
	close.pressed.connect(func() -> void:
		host.sfx("cancel")
		finished.emit())
	head.add_child(close)
	v.add_child(head)
	v.add_child(UI.wrap_label("クリア時の合計点の自己ベストが載ります。記録は各プレイヤーの自己申告です。ニックネームは公開されますが、アカウント名は公開されません。", 16, UI.INK_SOFT))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_list = UI.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	_foot = UI.label("", 22, Color("e0457b"))
	v.add_child(_foot)
	_load()

func _message(text: String, retry: bool = false) -> void:
	UI.clear(_list)
	var l := UI.wrap_label(text, 22, UI.INK_SOFT)
	l.custom_minimum_size = Vector2(800, 0)
	_list.add_child(l)
	if retry:
		var b := UI.button("もう一度読み込む", UI.SKY, 22, Vector2(260, 52))
		b.pressed.connect(_load)
		_list.add_child(b)

func _load() -> void:
	if _loading:
		return
	_loading = true
	_token += 1
	var my_token := _token
	_foot.text = ""
	if not Online.is_available():
		_message(Online.offline_reason())
		_loading = false
		return
	_message("読み込み中…")
	var res: Dictionary = await Online.fetch_ranking(30)
	_loading = false
	if my_token != _token or not is_inside_tree():
		return
	if not bool(res.get("ok")) or not res.get("data") is Dictionary:
		_message(Online.friendly_error(res), true)
		return
	var data: Dictionary = res.data
	var entries: Array = data.get("entries", []) as Array
	var mine: Dictionary = data.get("myRank") as Dictionary if data.get("myRank") is Dictionary else {}
	UI.clear(_list)
	if entries.is_empty():
		_message("まだ記録がありません。最初のランクインを目指そう！")
	for e: Variant in entries:
		_list.add_child(_row(e as Dictionary, int(mine.get("rank", -1))))
	if not mine.is_empty():
		_foot.text = "あなたの順位：%d位（%s）" % [int(mine.get("rank", 0)), Online.format_score(int(mine.get("score", 0)))]
	elif Online.is_logged_in():
		_foot.text = "まだ記録がありません。1年間を走り切ってみよう。"
	else:
		_foot.text = "ログインして1年間をクリアすると、ランキングに参加できます。"

func _row(e: Dictionary, my_rank: int) -> Control:
	var rank := int(e.get("rank", 0))
	var is_me := rank == my_rank
	var medal := {1: Color("d98e00"), 2: Color("7d8aa0"), 3: Color("b5683a")}
	var r := PanelContainer.new()
	var bg := Color("fff0f6") if is_me else (Color("f5f8fc") if rank % 2 == 0 else Color("eef6ff"))
	r.add_theme_stylebox_override("panel", UI.box(bg, 12, Color("ff6fa3") if is_me else Color(0, 0, 0, 0), 2 if is_me else 0, false, Vector4(14, 7, 14, 7)))
	var h := UI.hbox(14)
	var rk := UI.label("%d位" % rank, 24, medal.get(rank, UI.INK_SOFT), true)
	rk.custom_minimum_size = Vector2(76, 0)
	h.add_child(rk)
	var name_l := UI.label(str(e.get("displayName", "")), 24, UI.INK)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	h.add_child(name_l)
	if is_me:
		h.add_child(UI.chip("あなた", UI.PINK, 16))
	var sc := UI.label(Online.format_score(int(e.get("score", 0))), 24, Color("e0457b"), true)
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sc.custom_minimum_size = Vector2(140, 0)
	h.add_child(sc)
	r.add_child(h)
	return r
