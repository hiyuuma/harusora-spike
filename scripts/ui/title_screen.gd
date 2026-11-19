extends Control
## タイトル画面。

const Chars = preload("res://scripts/data/chars.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const SaveDialog = preload("res://scripts/ui/save_dialog.gd")
const HelpDialog = preload("res://scripts/ui/help_dialog.gd")
const GalleryScreen = preload("res://scripts/ui/gallery_screen.gd")
const RankingScreen = preload("res://scripts/ui/ranking_screen.gd")
const NicknameDialog = preload("res://scripts/ui/nickname_dialog.gd")

signal choice(kind: String, arg: String)

var host: Node
var _busy := false
var _sprites: Array[TextureRect] = []
var _t := 0.0
var _online_box: VBoxContainer
var _overlay_open := false

func setup(h: Node) -> void:
	host = h

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := UI.make_bg("res://assets/backgrounds/title_bg.webp")
	add_child(bg)
	# 右側に立ち絵
	var cast := [["tsubasa", "smile", 600.0, 0.78, 28.0], ["kotone", "normal", 1160.0, 0.76, 30.0], ["hinata", "smile", 880.0, 0.98, 10.0]]
	for c: Array in cast:
		var tr := TextureRect.new()
		tr.texture = UI.tex(Chars.sprite_path(str(c[0]), str(c[1])))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		var h: float = 720.0 * float(c[3]) * 1.0
		var w: float = h * 2.0 / 3.0
		tr.size = Vector2(w, h)
		tr.position = Vector2(float(c[2]) - w / 2.0, 720.0 - h + float(c[4]))
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.modulate.a = 0.0
		add_child(tr)
		_sprites.append(tr)
		var tw := tr.create_tween()
		tw.tween_interval(0.25 * float(_sprites.size()))
		tw.tween_property(tr, "modulate:a", 1.0, 0.7)
	# 左側の暗幕グラデ
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.12, 0.3, 0.72))
	g.set_color(1, Color(0.03, 0.12, 0.3, 0.0))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 128
	gt.height = 4
	grad.texture = gt
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.anchor_right = 0.62
	grad.anchor_bottom = 1.0
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)
	move_child(grad, 1)
	# ロゴ
	var logo := UI.vbox(0)
	logo.position = Vector2(64, 54)
	var kicker := UI.label("高校女子バレーボール育成ADV", 24, Color("ffe066"))
	logo.add_child(kicker)
	var t1 := UI.label("ハルソラ", 86, Color.WHITE)
	t1.add_theme_constant_override("outline_size", 16)
	t1.add_theme_color_override("font_outline_color", UI.SKY_DEEP)
	var t2 := UI.label("スパイク", 86, Color("fff3b0"))
	t2.add_theme_constant_override("outline_size", 16)
	t2.add_theme_color_override("font_outline_color", Color("e0457b"))
	logo.add_child(t1)
	logo.add_child(t2)
	var sub := UI.label("― 君とつなぐ一年 ―", 30, Color.WHITE)
	sub.add_theme_constant_override("outline_size", 6)
	sub.add_theme_color_override("font_outline_color", Color(0.03, 0.12, 0.3, 0.8))
	logo.add_child(sub)
	add_child(logo)
	# メニュー
	var menu := UI.vbox(12)
	menu.position = Vector2(76, 388)
	menu.custom_minimum_size = Vector2(330, 0)
	add_child(menu)
	var b_new := UI.button("はじめから", UI.ORANGE, 28, Vector2(330, 62))
	b_new.pressed.connect(_on_new)
	menu.add_child(b_new)
	var b_cont := UI.button("つづきから", UI.SKY, 26, Vector2(330, 56))
	b_cont.disabled = not host.save_store.has_any_save()
	b_cont.pressed.connect(_on_continue)
	menu.add_child(b_cont)
	var row := UI.hbox(10)
	var b_gal := UI.button("ギャラリー", UI.MINT, 22, Vector2(160, 52))
	b_gal.pressed.connect(_on_gallery)
	var b_help := UI.button("遊び方", UI.PINK, 22, Vector2(160, 52))
	b_help.pressed.connect(_on_help)
	row.add_child(b_gal)
	row.add_child(b_help)
	menu.add_child(row)
	var b_rank := UI.flat_button("全国ランキング", 22, Vector2(330, 48))
	b_rank.pressed.connect(_on_ranking)
	menu.add_child(b_rank)
	# 実績表示
	var best: String = host.save_store.best_rank()
	if best != "":
		var chip := UI.chip("最高ランク %s" % best, Color("f4b942"), 20, UI.INK)
		chip.position = Vector2(80, 648)
		add_child(chip)
	# 音のON/OFF
	var snd := UI.flat_button("音 ON", 18, Vector2(96, 42))
	snd.toggle_mode = true
	snd.anchor_left = 1.0
	snd.anchor_right = 1.0
	snd.offset_left = -116
	snd.offset_top = 16
	snd.offset_right = -20
	snd.button_pressed = AudioServer.is_bus_mute(0)
	snd.text = "音 OFF" if snd.button_pressed else "音 ON"
	snd.toggled.connect(func(on: bool) -> void:
		AudioServer.set_bus_mute(0, on)
		snd.text = "音 OFF" if on else "音 ON")
	add_child(snd)
	var ver := UI.label("1年間・全29旬 / 部員9名 / 100以上のイベント", 16, Color(1, 1, 1, 0.85))
	ver.position = Vector2(80, 686)
	add_child(ver)
	# オンライン（ログイン・クラウドセーブ）
	_online_box = UI.vbox(8)
	_online_box.anchor_left = 1.0
	_online_box.anchor_right = 1.0
	_online_box.offset_left = -340
	_online_box.offset_right = -20
	_online_box.offset_top = 70
	add_child(_online_box)
	Online.status_changed.connect(_refresh_online)
	Online.nickname_needed.connect(_open_nickname)
	Online.sync_finished.connect(_on_sync_finished)
	_refresh_online()

func _exit_tree() -> void:
	if Online.status_changed.is_connected(_refresh_online):
		Online.status_changed.disconnect(_refresh_online)
	if Online.nickname_needed.is_connected(_open_nickname):
		Online.nickname_needed.disconnect(_open_nickname)
	if Online.sync_finished.is_connected(_on_sync_finished):
		Online.sync_finished.disconnect(_on_sync_finished)

func _on_sync_finished(message: String, ok: bool) -> void:
	host.toast(message, Color("3fb8af") if ok else Color("e0457b"))

func _refresh_online() -> void:
	if _online_box == null or not is_instance_valid(_online_box):
		return
	UI.clear(_online_box)
	var p := UI.panel(Color(1, 1, 1, 0.9), 16, true, Vector4(16, 12, 16, 12))
	var v := UI.vbox(6)
	p.add_child(v)
	match Online.status:
		"authenticated":
			var top := UI.hbox(8)
			top.add_child(UI.chip("ログイン中", UI.MINT, 15))
			top.add_child(UI.spacer(0, 0, true))
			var out := UI.flat_button("ログアウト", 15, Vector2(104, 34))
			out.pressed.connect(func() -> void:
				host.sfx("cancel")
				Online.logout())
			top.add_child(out)
			v.add_child(top)
			var nm := UI.label(Online.nickname if Online.nickname_set else "ニックネーム未設定", 22, UI.INK)
			nm.clip_text = true
			v.add_child(nm)
			var st := "同期中…" if Online.syncing else Online.last_sync_message
			if st != "":
				v.add_child(UI.wrap_label(st, 15, UI.INK_SOFT if Online.last_sync_ok else Color("e0457b")))
			var edit := UI.flat_button("ニックネームを変更", 17, Vector2(0, 38))
			edit.pressed.connect(_open_nickname)
			v.add_child(edit)
		"logged_out":
			v.add_child(UI.label("オンライン機能", 18, UI.SKY_DEEP))
			v.add_child(UI.wrap_label("ログインすると、クラウドセーブと全国ランキングが使えます。", 15, UI.INK_SOFT))
			var b := UI.button("ログイン", UI.ORANGE, 20, Vector2(0, 46))
			b.pressed.connect(func() -> void:
				host.sfx("confirm")
				Online.login())
			v.add_child(b)
		_:
			var l := UI.wrap_label("オンライン機能（クラウドセーブ・ランキング）は、公開されたゲームで使えます。", 14, UI.INK_SOFT)
			v.add_child(l)
	_online_box.add_child(p)

func _process(delta: float) -> void:
	_t += delta
	for i in _sprites.size():
		var tr := _sprites[i]
		tr.pivot_offset = Vector2(tr.size.x / 2.0, tr.size.y)
		tr.scale = Vector2.ONE * (1.0 + 0.006 * sin(_t * 1.3 + float(i) * 1.7))

func _on_new() -> void:
	if _busy:
		return
	host.sfx("confirm")
	if host.save_store.has_any_save():
		var d := _confirm_overlay("最初から始めますか？", "いまのセーブデータは残ります（スロットは上書きされません）。")
		var ok: bool = await d.decided
		host.close_overlay(d)
		if not ok:
			return
	_busy = true
	choice.emit("new", "")

func _on_continue() -> void:
	host.sfx("confirm")
	var d := SaveDialog.new()
	d.setup(host, "load")
	host.show_overlay(d)
	var slot: String = await d.closed
	host.close_overlay(d)
	if slot != "":
		_busy = true
		choice.emit("load", slot)

func _on_gallery() -> void:
	host.sfx("confirm")
	var g := GalleryScreen.new()
	g.setup(host)
	host.show_overlay(g)
	await g.finished
	host.close_overlay(g)

func _on_ranking() -> void:
	if _overlay_open:
		return
	host.sfx("confirm")
	_overlay_open = true
	var r := RankingScreen.new()
	r.setup(host)
	host.show_overlay(r)
	await r.finished
	host.close_overlay(r)
	_overlay_open = false

func _open_nickname() -> void:
	if _overlay_open or not Online.is_logged_in():
		return
	host.sfx("confirm")
	_overlay_open = true
	var d := NicknameDialog.new()
	d.setup(host)
	host.show_overlay(d)
	await d.closed
	host.close_overlay(d)
	_overlay_open = false

func _on_help() -> void:
	host.sfx("confirm")
	var d := HelpDialog.new()
	d.setup(host)
	host.show_overlay(d)
	await d.finished
	host.close_overlay(d)

func _confirm_overlay(title_text: String, body: String) -> Control:
	var c := ConfirmBox.new()
	c.build(title_text, body)
	host.show_overlay(c)
	return c

class ConfirmBox extends Control:
	signal decided(ok: bool)
	func build(title_text: String, body: String) -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		var dim := ColorRect.new()
		dim.color = Color(0.03, 0.06, 0.14, 0.7)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(dim)
		var p := UI.panel(Color(1, 1, 1, 0.97), 22, true, Vector4(34, 26, 34, 26))
		p.anchor_left = 0.5
		p.anchor_right = 0.5
		p.anchor_top = 0.5
		p.anchor_bottom = 0.5
		p.offset_left = -300
		p.offset_right = 300
		p.offset_top = -120
		p.offset_bottom = 120
		add_child(p)
		var v := UI.vbox(14)
		p.add_child(v)
		v.add_child(UI.label(title_text, 30, UI.INK))
		v.add_child(UI.wrap_label(body, 20, UI.INK_SOFT))
		v.add_child(UI.spacer(0, 6, true))
		var h := UI.hbox(14)
		var no := UI.flat_button("やめる", 22, Vector2(0, 52))
		no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		no.pressed.connect(func() -> void: decided.emit(false))
		var yes := UI.button("はじめる", UI.ORANGE, 22, Vector2(0, 52))
		yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		yes.pressed.connect(func() -> void: decided.emit(true))
		h.add_child(no)
		h.add_child(yes)
		v.add_child(h)
