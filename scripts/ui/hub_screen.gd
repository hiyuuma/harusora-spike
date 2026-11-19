extends Control
## 毎旬のホーム画面。コマンドを選んで finished(command) を返す。

const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const SaveDialog = preload("res://scripts/ui/save_dialog.gd")
const HelpDialog = preload("res://scripts/ui/help_dialog.gd")

signal finished(command: String)

var host: Node
var G: Node
var featured := ""
var sprite: TextureRect
var bubble_name: Label
var bubble_text: Label
var bubble: PanelContainer
var suzu_label: Label
var _busy := false
var _rows: Dictionary = {}

func setup(h: Node) -> void:
	host = h
	G = h.game

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var season: String = Sched.season_of(G.turn)
	var bg_name: String = {"spring": "school_gate", "summer": "gym_day", "autumn": "gym_evening", "winter": "clubroom"}[season]
	if bool(Sched.turn_info(G.turn).get("camp", false)):
		bg_name = "camp"
	var dim: float = 0.16 + G.tune("environment.background.dim", 0.0)
	add_child(UI.make_bg("res://assets/backgrounds/%s.webp" % bg_name, dim))
	_build_center()
	_build_top()
	_build_left()
	_build_right()
	_build_bottom()
	_pick_featured(_default_featured())
	host.music("home")

# ---------------------------------------------------------------- 上部バー
class Timeline extends Control:
	var turn := 0
	var Sched = preload("res://scripts/data/schedule.gd")
	func _draw() -> void:
		var n: int = Sched.TOTAL_TURNS
		var w: float = size.x
		var y: float = size.y * 0.5 + 4.0
		var step: float = (w - 24.0) / float(n - 1)
		draw_line(Vector2(12, y), Vector2(w - 12, y), Color(0.7, 0.8, 0.92), 4.0, true)
		draw_line(Vector2(12, y), Vector2(12.0 + step * float(turn), y), Color("ff9a3c"), 4.0, true)
		var font: Font = ThemeDB.fallback_font
		var last_month := -1
		for i in n:
			var info: Dictionary = Sched.turn_info(i)
			var x: float = 12.0 + step * float(i)
			var col := Color(0.7, 0.8, 0.92)
			if i <= turn:
				col = Color("ff9a3c")
			var r := 3.0
			var t: String = str(info.get("tournament", ""))
			if t != "":
				r = 7.0
				col = Color("e0457b") if i > turn else Color("f4b942")
			draw_circle(Vector2(x, y), r, col)
			if i == turn:
				draw_circle(Vector2(x, y), 11.0, Color(1, 0.6, 0.2, 0.35))
				draw_circle(Vector2(x, y), 8.0, Color.WHITE)
				draw_circle(Vector2(x, y), 5.0, Color("ff6fa3"))
			var m: int = int(info.month)
			if m != last_month:
				last_month = m
				draw_string(font, Vector2(x - 8, y - 14), "%d月" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.25, 0.32, 0.45))
		var labels := {"ih_pref": "IH県", "ih_nat": "IH全国", "haru_pref": "春高県", "haru_nat": "春高"}
		for i in n:
			var tt: String = str(Sched.turn_info(i).get("tournament", ""))
			if tt != "":
				var x2: float = 12.0 + step * float(i)
				draw_string(font, Vector2(x2 - 18, y + 26), str(labels[tt]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c0305f"))

func _build_top() -> void:
	var p := UI.panel(Color(1, 1, 1, 0.9), 20, true, Vector4(20, 8, 20, 8))
	p.position = Vector2(16, 12)
	p.size = Vector2(1248, 86)
	add_child(p)
	var h := UI.hbox(18)
	p.add_child(h)
	var date := UI.vbox(0)
	date.custom_minimum_size = Vector2(250, 0)
	var info: Dictionary = Sched.turn_info(G.turn)
	var big := UI.label(Sched.turn_label(G.turn), 44, UI.INK)
	date.add_child(big)
	var left: int = Sched.turns_left(G.turn)
	var camp_txt := "　【合宿中】" if bool(info.get("camp", false)) else ""
	date.add_child(UI.label("春高全国まで あと%d旬%s" % [left, camp_txt], 17, UI.INK_SOFT))
	h.add_child(date)
	var tl := Timeline.new()
	tl.turn = G.turn
	tl.custom_minimum_size = Vector2(520, 66)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tl)
	var chips := UI.vbox(4)
	chips.custom_minimum_size = Vector2(240, 0)
	var r1 := UI.hbox(6)
	r1.add_child(UI.chip("チームワーク %d" % int(G.team), UI.MINT, 17))
	r1.add_child(UI.chip("研究 %d" % int(G.scout), Color("4f7fd9"), 17))
	chips.add_child(r1)
	var r2 := UI.hbox(6)
	r2.add_child(UI.chip("チーム総合 %d" % int(round(G.team_rating())), UI.ORANGE, 17))
	chips.add_child(r2)
	h.add_child(chips)

# ---------------------------------------------------------------- 左: 部員リスト
func _build_left() -> void:
	var p := UI.panel(Color(1, 1, 1, 0.86), 20, true, Vector4(10, 8, 10, 8))
	p.position = Vector2(16, 108)
	p.size = Vector2(290, 592)
	add_child(p)
	var v := UI.vbox(4)
	p.add_child(v)
	var title := UI.label("部員のようす", 20, UI.SKY_DEEP)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	for id: String in Chars.ALL_IDS:
		var row := _member_row(id)
		v.add_child(row)

func _member_row(id: String) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.0), 14, Color(0, 0, 0, 0), 0, false, Vector4(6, 4, 6, 4)))
	b.add_theme_stylebox_override("hover", UI.box(Color("e8f4ff"), 14, Color("a9cdf2"), 2, false, Vector4(6, 4, 6, 4)))
	b.add_theme_stylebox_override("pressed", UI.box(Color("d3e9fc"), 14, UI.SKY, 2, false, Vector4(6, 4, 6, 4)))
	var row := UI.hbox(8)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -6
	row.offset_top = 3
	row.offset_bottom = -3
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inj: bool = G.is_injured(id)
	row.add_child(UI.face(id, 48, Chars.color_of(id)))
	var col := UI.vbox(1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UI.hbox(4)
	top.add_child(UI.label(Chars.display_name(id), 19, UI.INK))
	if inj:
		top.add_child(UI.chip("負傷", Color("e0457b"), 13))
	var st: Dictionary = G.char_event_state(id)
	if str(st.event) != "":
		top.add_child(UI.chip("！", UI.PINK, 14))
	col.add_child(top)
	if id != "suzu":
		var f: float = float(G.fatigue(id))
		var fc := UI.MINT
		if f >= 70.0:
			fc = Color("e0457b")
		elif f >= 40.0:
			fc = UI.ORANGE
		var bar := UI.StatBar.new()
		bar.value = f
		bar.color = fc
		bar.custom_minimum_size = Vector2(120, 8)
		var frow := UI.hbox(4)
		frow.add_child(UI.label("疲", 12, UI.INK_SOFT))
		frow.add_child(bar)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(frow)
	var brow := UI.hbox(4)
	brow.add_child(UI.label("絆", 12, UI.PINK))
	var bm := UI.bond_meter(float(G.bond(id)), 100, 8)
	bm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(bm)
	col.add_child(brow)
	row.add_child(col)
	b.add_child(row)
	b.pressed.connect(func() -> void:
		host.sfx("select")
		_pick_featured(id))
	_rows[id] = b
	return b

# ---------------------------------------------------------------- 中央: 立ち絵と吹き出し
func _build_center() -> void:
	sprite = TextureRect.new()
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sprite)
	bubble = UI.panel(Color(1, 1, 1, 0.94), 22, true, Vector4(22, 14, 22, 14))
	bubble.position = Vector2(336, 498)
	bubble.custom_minimum_size = Vector2(488, 0)
	bubble.size = Vector2(488, 100)
	add_child(bubble)
	var v := UI.vbox(4)
	bubble.add_child(v)
	bubble_name = UI.label("", 20, UI.SKY_DEEP)
	v.add_child(bubble_name)
	bubble_text = UI.wrap_label("", 23, UI.INK)
	bubble_text.custom_minimum_size = Vector2(440, 0)
	v.add_child(bubble_text)
	var hint := UI.label("名前をタップすると、ほかの部員とも話せます", 15, Color(1, 1, 1, 0.9))
	hint.position = Vector2(344, 614)
	add_child(hint)

func _default_featured() -> String:
	for id: String in Chars.ALL_IDS:
		if str(G.char_event_state(id).event) != "":
			return id
	var arr: Array = Chars.PLAYER_IDS.duplicate()
	arr.shuffle()
	return str(arr[0])

func _pick_featured(id: String) -> void:
	featured = id
	var info: Dictionary = Chars.info(id)
	var expr := "normal"
	var f: int = G.fatigue(id) if id != "suzu" else 0
	var line := ""
	var talk: Array = info.get("talk", [])
	if id != "suzu" and (G.is_injured(id) or f >= 70):
		expr = "worried"
		line = "先生、少し体が重くて……休ませてもらえると助かります。" if G.is_injured(id) == false else "ごめんなさい、ケガの具合がまだ……。"
	elif G.bond(id) >= 40:
		expr = "smile"
	if line == "" and talk.size() > 0:
		line = str(talk[randi() % talk.size()])
	if line == "":
		line = "今旬もよろしくお願いします。"
	sprite.texture = UI.tex(Chars.sprite_path(id, expr))
	var h := 700.0
	var w := h * 2.0 / 3.0
	sprite.size = Vector2(w, h)
	sprite.position = Vector2(560.0 - w / 2.0 + 30.0, 720.0 - h + 70.0)
	sprite.modulate.a = 0.0
	sprite.scale = Vector2.ONE
	var tw := sprite.create_tween().set_parallel(true)
	sprite.position.y += 18
	tw.tween_property(sprite, "modulate:a", 1.0, 0.25)
	tw.tween_property(sprite, "position:y", sprite.position.y - 18, 0.25)
	bubble_name.text = Chars.display_name(id)
	bubble_text.text = line
	bubble.reset_size.call_deferred()
	for k: String in _rows.keys():
		var b: Button = _rows[k]
		b.add_theme_stylebox_override("normal", UI.box(Color("fff0f6") if k == id else Color(1, 1, 1, 0.0), 14, UI.PINK if k == id else Color(0, 0, 0, 0), 2 if k == id else 0, false, Vector4(6, 4, 6, 4)))

# ---------------------------------------------------------------- 右: コマンド
func _build_right() -> void:
	var v := UI.vbox(10)
	v.position = Vector2(962, 108)
	v.custom_minimum_size = Vector2(300, 0)
	add_child(v)
	var done_t: bool = bool(G.turn_done.train)
	var done_a: bool = bool(G.turn_done.after)
	var b1 := _cmd_button("1 練習をする" if not done_t else "1 練習　済み", "今旬の練習メニューと強度を決める", UI.ORANGE, "train", done_t)
	var b2 := _cmd_button("2 放課後を過ごす" if not done_a else "2 放課後　済み", "交流・個別指導・戦術研究・ケアなど", UI.PINK, "after", done_a)
	v.add_child(b1)
	v.add_child(b2)
	var sep := UI.spacer(0, 4)
	v.add_child(sep)
	var b3 := _small_button("部員データ・オーダー編成", UI.SKY, "roster")
	v.add_child(b3)
	var row := UI.hbox(8)
	var sv := UI.button("セーブ", UI.MINT, 20, Vector2(0, 48))
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.pressed.connect(_on_save)
	var ld := UI.button("ロード", UI.MINT, 20, Vector2(0, 48))
	ld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ld.pressed.connect(_on_load)
	row.add_child(sv)
	row.add_child(ld)
	v.add_child(row)
	var row2 := UI.hbox(8)
	var hp := UI.flat_button("遊び方", 19, Vector2(0, 44))
	hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp.pressed.connect(_on_help)
	var tt := UI.flat_button("タイトルへ", 19, Vector2(0, 44))
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tt.pressed.connect(_on_title)
	row2.add_child(hp)
	row2.add_child(tt)
	v.add_child(row2)
	# 次の大会カード
	var nxt := _next_tournament()
	if not nxt.is_empty():
		var p := UI.panel(Color(1, 1, 1, 0.88), 16, true, Vector4(14, 8, 14, 8))
		var pv := UI.vbox(2)
		p.add_child(pv)
		pv.add_child(UI.label("次の大会", 15, UI.INK_SOFT))
		pv.add_child(UI.label(str(nxt.name), 20, Color("c0305f")))
		pv.add_child(UI.label("%s（あと%d旬）" % [str(nxt.when), int(nxt.left)], 16, UI.INK))
		v.add_child(p)

func _cmd_button(title_text: String, sub: String, color: Color, cmd: String, done: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 92)
	UI.style_button(b, color if not done else Color("9aa8bb"), Color.WHITE, 26, 20)
	b.text = ""
	b.disabled = done
	var col := UI.vbox(2)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 22
	col.offset_right = -14
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(UI.label(title_text, 28, Color.WHITE))
	col.add_child(UI.label(sub, 15, Color(1, 1, 1, 0.92)))
	b.add_child(col)
	b.pressed.connect(func() -> void: _emit(cmd))
	return b

func _small_button(text: String, color: Color, cmd: String) -> Button:
	var b := UI.button(text, color, 21, Vector2(0, 52))
	b.pressed.connect(func() -> void: _emit(cmd))
	return b

func _emit(cmd: String) -> void:
	if _busy:
		return
	_busy = true
	host.sfx("confirm")
	finished.emit(cmd)

func _next_tournament() -> Dictionary:
	for i in range(G.turn, Sched.TOTAL_TURNS):
		var t: String = str(Sched.turn_info(i).get("tournament", ""))
		if t == "":
			continue
		if t == "ih_nat" and not G.flag("ih_pref_won") and G.turn <= i:
			continue
		if G.eliminated and t != "haru_nat":
			continue
		var d: Dictionary = Sched.tournament(t)
		return {"name": d.name, "when": Sched.turn_label(i), "left": i - G.turn}
	return {}

func _on_save() -> void:
	if _busy:
		return
	host.sfx("confirm")
	var d := SaveDialog.new()
	d.setup(host, "save")
	host.show_overlay(d)
	await d.closed
	host.close_overlay(d)

func _on_load() -> void:
	if _busy:
		return
	host.sfx("confirm")
	var d := SaveDialog.new()
	d.setup(host, "load")
	host.show_overlay(d)
	var slot: String = await d.closed
	host.close_overlay(d)
	if slot == "":
		return
	var data: Dictionary = host.save_store.read_slot(slot)
	if not data.is_empty() and G.from_dict(data.game):
		_busy = true
		finished.emit("reload")

func _on_help() -> void:
	if _busy:
		return
	host.sfx("confirm")
	var d := HelpDialog.new()
	d.setup(host)
	host.show_overlay(d)
	await d.finished
	host.close_overlay(d)

func _on_title() -> void:
	if _busy:
		return
	host.sfx("confirm")
	var box := TitleConfirm.new()
	host.show_overlay(box)
	var ok: bool = await box.decided
	host.close_overlay(box)
	if ok:
		_busy = true
		finished.emit("title")

class TitleConfirm extends Control:
	signal decided(ok: bool)
	func _ready() -> void:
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
		v.add_child(UI.label("タイトルに戻りますか？", 30, UI.INK))
		v.add_child(UI.wrap_label("セーブしていない進行は失われます（旬のはじめのオートセーブは残ります）。", 20, UI.INK_SOFT))
		v.add_child(UI.spacer(0, 6, true))
		var h := UI.hbox(14)
		var no := UI.flat_button("つづける", 22, Vector2(0, 52))
		no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		no.pressed.connect(func() -> void: decided.emit(false))
		var yes := UI.button("戻る", UI.PINK, 22, Vector2(0, 52))
		yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		yes.pressed.connect(func() -> void: decided.emit(true))
		h.add_child(no)
		h.add_child(yes)
		v.add_child(h)

# ---------------------------------------------------------------- 下部: すずのアドバイス
func _build_bottom() -> void:
	var p := UI.panel(Color(1, 1, 1, 0.92), 20, true, Vector4(14, 8, 18, 8))
	p.position = Vector2(326, 654)
	p.size = Vector2(620, 54)
	add_child(p)
	var h := UI.hbox(10)
	p.add_child(h)
	h.add_child(UI.face("suzu", 40, Chars.color_of("suzu")))
	suzu_label = UI.wrap_label(_advice(), 17, UI.INK)
	suzu_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(suzu_label)

func _advice() -> String:
	var injured: Array[String] = []
	var tired: Array[String] = []
	var total := 0.0
	for id: String in Chars.PLAYER_IDS:
		if G.is_injured(id):
			injured.append(Chars.display_name(id))
		elif G.fatigue(id) >= 70:
			tired.append(Chars.display_name(id))
		total += float(G.fatigue(id))
	if injured.size() > 0:
		return "すず「%sさんがケガをしています。ケアや休養で回復させましょう。」" % "、".join(injured)
	var nxt := _next_tournament()
	if not nxt.is_empty() and int(nxt.left) <= 1 and int(nxt.left) >= 0:
		return "すず「いよいよ%sです。オーダーと疲労をもう一度確認しましょう。」" % str(nxt.name)
	if tired.size() > 0:
		return "すず「%sさんの疲れがたまっています。無理は禁物です。」" % "、".join(tired)
	if total / 8.0 >= 55.0:
		return "すず「チーム全体の疲労が高めです。休養日を入れませんか？」"
	for id: String in Chars.ALL_IDS:
		if str(G.char_event_state(id).event) != "":
			return "すず「%sさんが、先生に話したいことがあるみたいです。」" % Chars.display_name(id)
	if G.scout < 20.0 and G.turn > 5:
		return "すず「戦術研究が足りないと、相手の情報が見えません。放課後に分析しませんか？」"
	return "すず「今旬も練習と放課後の2つをこなして、チームを育てましょう。」"
