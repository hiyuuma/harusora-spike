extends Control
## 放課後の行動選択。finished({kind: "back"|"event"|"done", id?})

const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")

signal finished(result: Dictionary)

var host: Node
var G: Node
var content: Control
var _busy := false

func setup(h: Node) -> void:
	host = h
	G = h.game

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UI.make_bg("res://assets/backgrounds/clubroom.webp", 0.2 + G.tune("environment.background.dim", 0.0)))
	content = Control.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	_show_actions()

func _header(title_text: String, back_cb: Callable) -> void:
	var title := UI.panel(Color(1, 1, 1, 0.9), 18, true, Vector4(22, 6, 22, 6))
	title.position = Vector2(16, 12)
	title.size = Vector2(1248, 60)
	content.add_child(title)
	var th := UI.hbox(14)
	title.add_child(th)
	th.add_child(UI.label(title_text, 32, UI.INK))
	th.add_child(UI.chip(Sched.turn_label(G.turn), UI.SKY, 20))
	th.add_child(UI.spacer(0, 0, true))
	var back := UI.flat_button("戻る", 20, Vector2(110, 44))
	back.pressed.connect(func() -> void:
		host.sfx("cancel")
		back_cb.call())
	th.add_child(back)

# ---------------------------------------------------------------- 行動の選択
func _show_actions() -> void:
	UI.clear(content)
	_header("放課後の過ごし方", func() -> void: finished.emit({"kind": "back"}))
	var col := UI.vbox(12)
	col.position = Vector2(16, 88)
	col.custom_minimum_size = Vector2(760, 0)
	content.add_child(col)
	for a: Dictionary in Sched.AFTER_ACTIONS:
		col.add_child(_action_card(a))
	# 右: すずの案内
	var p := UI.panel(Color(1, 1, 1, 0.9), 22, true, Vector4(22, 18, 22, 18))
	p.position = Vector2(808, 88)
	p.size = Vector2(456, 612)
	content.add_child(p)
	var v := UI.vbox(10)
	p.add_child(v)
	var h := UI.hbox(10)
	h.add_child(UI.face("suzu", 64, Chars.color_of("suzu")))
	h.add_child(UI.label("すずのメモ", 24, UI.SKY_DEEP))
	v.add_child(h)
	for line in _memo_lines():
		var pl := UI.panel(Color("eef6ff"), 12, false, Vector4(12, 8, 12, 8))
		pl.add_child(UI.wrap_label(line, 18, UI.INK))
		v.add_child(pl)
	v.add_child(UI.spacer(0, 0, true))
	v.add_child(UI.wrap_label("放課後に選べるのは1回だけです。やりたいことをじっくり選びましょう。", 16, UI.INK_SOFT))

func _memo_lines() -> Array[String]:
	var out: Array[String] = []
	var ev: Array[String] = []
	for id: String in Chars.ALL_IDS:
		if str(G.char_event_state(id).event) != "":
			ev.append(Chars.display_name(id))
	if ev.size() > 0:
		out.append("特別なイベントが起きそうな子：%s" % "、".join(ev))
	var tired: Array[String] = []
	var worst := 0
	for id2: String in Chars.PLAYER_IDS:
		if G.is_injured(id2) or G.fatigue(id2) >= 60:
			tired.append(Chars.display_name(id2))
		worst = maxi(worst, G.fatigue(id2))
	if tired.size() > 0:
		out.append("休ませたほうがよさそうな子：%s" % "、".join(tired))
	out.append("戦術研究度 %d / 100（高いほど相手の情報が見えます）" % int(G.scout))
	out.append("チームワーク %d / 100" % int(G.team))
	var low := ""
	var low_v := 101
	for id3: String in Chars.ALL_IDS:
		if G.bond(id3) < low_v:
			low_v = G.bond(id3)
			low = Chars.display_name(id3)
	out.append("いちばん絆が浅いのは %s さん（%d）" % [low, low_v])
	return out

func _action_card(a: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 104)
	var col: Color = a.color
	b.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.92), 20, Color(1, 1, 1, 0.6), 3, true, Vector4(0, 0, 0, 0)))
	b.add_theme_stylebox_override("hover", UI.box(Color("f3faff"), 20, col, 4, true, Vector4(0, 0, 0, 0)))
	b.add_theme_stylebox_override("pressed", UI.box(Color("e3f1ff"), 20, col, 4, false, Vector4(0, 0, 0, 0)))
	var h := UI.hbox(16)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14
	h.offset_right = -14
	h.offset_top = 10
	h.offset_bottom = -10
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(col, 18, Color(0, 0, 0, 0), 0, false, Vector4(0, 0, 0, 0)))
	badge.custom_minimum_size = Vector2(84, 84)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := UI.label(str(a.icon), 44, Color.WHITE)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(icon)
	h.add_child(badge)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UI.label(str(a.name), 28, UI.INK))
	v.add_child(UI.wrap_label(str(a.desc), 17, UI.INK_SOFT))
	h.add_child(v)
	b.add_child(h)
	b.pressed.connect(func() -> void:
		host.sfx("confirm")
		_on_action(str(a.id)))
	return b

func _on_action(aid: String) -> void:
	match aid:
		"talk", "coach", "care":
			_show_who(aid)
		"study":
			var eid: String = G.next_study_event()
			if eid != "":
				finished.emit({"kind": "event", "id": eid})
			else:
				G.add_scout(6.0)
				_show_scene("suzu", "smile", ["すずとちはやと、相手チームの映像を見返した。", "新しい気づきがいくつもあった。"], ["戦術研究度 +6"], UI.SKY)
		"team":
			var tid: String = G.next_team_event()
			if tid != "":
				finished.emit({"kind": "event", "id": tid})
			else:
				var r: Dictionary = G.do_team_building()
				_show_scene("hinata", "smile", ["みんなでストレッチをして、おやつを分け合った。", "コートの外で笑い合う時間も、チームの力になる。"], ["チームワーク +%d" % int(r.team), "全員の疲労 少し回復"], UI.MINT)

# ---------------------------------------------------------------- 部員選択
func _show_who(aid: String) -> void:
	UI.clear(content)
	var action: Dictionary = Sched.after_action_by_id(aid)
	_header("%s：だれにしますか？" % str(action.name), _show_actions)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(16, 88)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	content.add_child(grid)
	var ids: Array = Chars.ALL_IDS.duplicate()
	if aid != "talk":
		ids.erase("suzu")
	for id: String in ids:
		grid.add_child(_who_card(id, aid))

func _who_card(id: String, aid: String) -> Control:
	var info: Dictionary = Chars.info(id)
	var col: Color = Chars.color_of(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(408, 190)
	b.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.92), 20, Color(1, 1, 1, 0.6), 3, true, Vector4(0, 0, 0, 0)))
	b.add_theme_stylebox_override("hover", UI.box(Color("f3faff"), 20, col, 4, true, Vector4(0, 0, 0, 0)))
	b.add_theme_stylebox_override("pressed", UI.box(Color("e3f1ff"), 20, col, 4, false, Vector4(0, 0, 0, 0)))
	var h := UI.hbox(12)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14
	h.offset_right = -14
	h.offset_top = 12
	h.offset_bottom = -12
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UI.face(id, 96, col))
	var v := UI.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := UI.hbox(6)
	top.add_child(UI.label(Chars.display_name(id), 24, UI.INK))
	top.add_child(UI.label(str(info.get("title", "")), 14, UI.INK_SOFT))
	v.add_child(top)
	var br := UI.hbox(6)
	br.add_child(UI.label("絆", 15, UI.PINK))
	var bm := UI.bond_meter(float(G.bond(id)), 120, 10)
	bm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br.add_child(bm)
	br.add_child(UI.label("%d" % G.bond(id), 15, UI.INK))
	v.add_child(br)
	if id != "suzu":
		var fr := UI.hbox(6)
		fr.add_child(UI.label("疲労", 15, UI.INK_SOFT))
		var fb := UI.StatBar.new()
		fb.value = float(G.fatigue(id))
		fb.color = UI.MINT if G.fatigue(id) < 40 else (UI.ORANGE if G.fatigue(id) < 70 else Color("e0457b"))
		fb.custom_minimum_size = Vector2(120, 10)
		fb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fr.add_child(fb)
		fr.add_child(UI.label("%d" % G.fatigue(id), 15, UI.INK))
		v.add_child(fr)
	var tags := UI.hbox(4)
	if G.is_injured(id):
		tags.add_child(UI.chip("負傷中", Color("e0457b"), 14))
	if aid == "talk":
		var st: Dictionary = G.char_event_state(id)
		if str(st.event) != "":
			tags.add_child(UI.chip("イベント発生！", UI.PINK, 14))
		elif G.next_chat(id) != "":
			tags.add_child(UI.chip("おしゃべり", UI.MINT, 14))
		elif str(st.reason) == "bond":
			tags.add_child(UI.chip("次の出来事は絆%d〜" % int(st.need), Color("8d99ae"), 14))
		elif str(st.reason) == "turn":
			tags.add_child(UI.chip("まだ時期が早いかも", Color("8d99ae"), 14))
	v.add_child(tags)
	h.add_child(v)
	b.add_child(h)
	b.pressed.connect(func() -> void:
		host.sfx("confirm")
		_on_pick(id, aid))
	return b

func _on_pick(id: String, aid: String) -> void:
	match aid:
		"talk":
			var st: Dictionary = G.char_event_state(id)
			if str(st.event) != "":
				finished.emit({"kind": "event", "id": str(st.event)})
				return
			var chat: String = G.next_chat(id)
			if chat != "":
				finished.emit({"kind": "event", "id": chat})
				return
			var talk: Array = Chars.info(id).get("talk", [])
			var line := "今日もありがとうございます、先生。"
			if talk.size() > 0:
				line = str(talk[randi() % talk.size()])
			G.add_bond(id, 2.0)
			_show_scene(id, "smile", [line], ["%sとの絆 +2" % Chars.display_name(id)], Chars.color_of(id))
		"coach":
			_show_stat_pick(id)
		"care":
			var before: int = G.fatigue(id)
			var r: Dictionary = G.do_care(id)
			var lines: Array[String] = ["ゆっくりストレッチをして、肩と足をほぐした。", "「ありがとうございます。だいぶ楽になりました」"]
			_show_scene(id, "smile", lines, ["疲労 %d → %d" % [before, G.fatigue(id)], "%sとの絆 +2" % Chars.display_name(id)], UI.SKY)
			if float(r.recovered) < 1.0:
				pass

func _show_stat_pick(id: String) -> void:
	UI.clear(content)
	_header("%sに何を教えますか？" % Chars.display_name(id), func() -> void: _show_who("coach"))
	var info: Dictionary = Chars.info(id)
	var spr := TextureRect.new()
	spr.texture = UI.tex(Chars.sprite_path(id, "determined"))
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	spr.size = Vector2(440, 660)
	spr.position = Vector2(-10, 130)
	spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(spr)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(440, 92)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	content.add_child(grid)
	var growth: Dictionary = info.get("growth", {})
	for key: String in Chars.STAT_KEYS:
		var col: Color = Chars.STAT_COLORS.get(key, UI.SKY)
		var b := Button.new()
		b.custom_minimum_size = Vector2(390, 170)
		b.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.92), 20, Color(1, 1, 1, 0.6), 3, true, Vector4(0, 0, 0, 0)))
		b.add_theme_stylebox_override("hover", UI.box(Color("f3faff"), 20, col, 4, true, Vector4(0, 0, 0, 0)))
		b.add_theme_stylebox_override("pressed", UI.box(Color("e3f1ff"), 20, col, 4, false, Vector4(0, 0, 0, 0)))
		var v := UI.vbox(6)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 18
		v.offset_right = -18
		v.offset_top = 14
		v.offset_bottom = -14
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var top := UI.hbox(8)
		top.add_child(UI.chip(str(Chars.STAT_NAMES.get(key, key)), col, 22))
		top.add_child(UI.spacer(0, 0, true))
		var cur: float = G.stat(id, key)
		var rk: String = Chars.rank_letter(cur)
		top.add_child(UI.label("%d" % int(round(cur)), 34, UI.INK))
		top.add_child(UI.label(rk, 28, Chars.rank_color(rk)))
		v.add_child(top)
		var bar := UI.StatBar.new()
		bar.value = cur
		bar.color = col
		bar.custom_minimum_size = Vector2(0, 16)
		v.add_child(bar)
		var g: float = float(growth.get(key, 1.0))
		var gt := "伸びやすい" if g >= 1.2 else ("ふつう" if g >= 0.95 else "ゆっくり")
		v.add_child(UI.label("この子の成長：%s   上昇の目安 +%.1f" % [gt, 5.0 * g * G.condition_factor(id)], 17, UI.INK_SOFT))
		b.add_child(v)
		b.pressed.connect(func() -> void:
			host.sfx("confirm")
			_do_coach(id, key))
		grid.add_child(b)
	var note := UI.panel(Color(1, 1, 1, 0.9), 14, false, Vector4(14, 6, 14, 6))
	note.position = Vector2(440, 650)
	note.add_child(UI.label("指導は疲労+5、絆+3。疲れていると効果が下がります。", 17, UI.INK_SOFT))
	content.add_child(note)

func _do_coach(id: String, key: String) -> void:
	var before: int = int(round(G.stat(id, key)))
	var r: Dictionary = G.do_coaching(id, key)
	var after: int = int(round(G.stat(id, key)))
	var kn: String = str(Chars.STAT_NAMES.get(key, key))
	var lines: Array[String] = ["マンツーマンで、%sを徹底的に見直した。" % kn, "「もう一本、お願いします！」"]
	_show_scene(id, "determined", lines, ["%s %d → %d (+%.1f)" % [kn, before, after, float(r.gain)], "%sとの絆 +3" % Chars.display_name(id)], UI.ORANGE)

# ---------------------------------------------------------------- 結果シーン
func _show_scene(id: String, expr: String, lines: Array[String], chips: Array[String], accent: Color) -> void:
	UI.clear(content)
	host.sfx("grow")
	var spr := TextureRect.new()
	spr.texture = UI.tex(Chars.sprite_path(id, expr))
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	spr.size = Vector2(560, 840)
	spr.position = Vector2(60, 100)
	spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(spr)
	UI.fade_in(spr, 0.3)
	var p := UI.panel(Color(1, 1, 1, 0.93), 24, true, Vector4(30, 24, 30, 24))
	p.position = Vector2(560, 150)
	p.size = Vector2(660, 0)
	content.add_child(p)
	var v := UI.vbox(14)
	p.add_child(v)
	var nm := Chars.display_name(id)
	var chip := UI.chip(nm, accent, 24)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(chip)
	for l in lines:
		v.add_child(UI.wrap_label(l, 24, UI.INK))
	for c in chips:
		var cc := UI.chip(c, Color("ff6fa3"), 20)
		cc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(cc)
	var ok := UI.button("OK", UI.ORANGE, 26, Vector2(0, 58))
	ok.pressed.connect(func() -> void:
		if _busy:
			return
		_busy = true
		host.sfx("confirm")
		finished.emit({"kind": "done"}))
	v.add_child(ok)
	UI.pop(p)
