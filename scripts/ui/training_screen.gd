extends Control
## 練習メニューの選択と結果表示。finished(done: bool)

const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")

signal finished(done: bool)

var host: Node
var G: Node
var sel_menu := "spike"
var sel_inten := "normal"
var bg_holder: Control
var cards: Dictionary = {}
var detail: VBoxContainer
var ok_btn: Button
var _camp := false
var _done := false

func setup(h: Node) -> void:
	host = h
	G = h.game

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_camp = bool(Sched.turn_info(G.turn).get("camp", false))
	bg_holder = Control.new()
	bg_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_holder)
	_build_select()

func _set_bg(name_id: String) -> void:
	var dim: float = 0.22 + G.tune("environment.background.dim", 0.0)
	var nb := UI.make_bg("res://assets/backgrounds/%s.webp" % name_id, dim)
	bg_holder.add_child(nb)
	UI.fade_in(nb, 0.3)
	while bg_holder.get_child_count() > 2:
		var old := bg_holder.get_child(0)
		bg_holder.remove_child(old)
		old.queue_free()

# ---------------------------------------------------------------- 選択
func _build_select() -> void:
	var title := UI.panel(Color(1, 1, 1, 0.9), 18, true, Vector4(22, 6, 22, 6))
	title.position = Vector2(16, 12)
	title.size = Vector2(1248, 60)
	add_child(title)
	var th := UI.hbox(14)
	title.add_child(th)
	th.add_child(UI.label("練習メニュー", 32, UI.INK))
	th.add_child(UI.chip(Sched.turn_label(G.turn), UI.SKY, 20))
	if _camp:
		th.add_child(UI.chip("合宿中：成長ボーナス", UI.PINK, 19))
	th.add_child(UI.spacer(0, 0, true))
	var back := UI.flat_button("戻る", 20, Vector2(110, 44))
	back.pressed.connect(func() -> void:
		host.sfx("cancel")
		finished.emit(false))
	th.add_child(back)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(16, 84)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for m: Dictionary in Sched.MENUS:
		grid.add_child(_menu_card(m))
	var rp := UI.panel(Color(1, 1, 1, 0.92), 22, true, Vector4(22, 16, 22, 16))
	rp.position = Vector2(690, 84)
	rp.size = Vector2(574, 616)
	add_child(rp)
	detail = UI.vbox(8)
	rp.add_child(detail)
	_select(sel_menu)

func _menu_card(m: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(200, 196)
	var col: Color = m.color
	b.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.92), 20, Color(1, 1, 1, 0.6), 3, true, Vector4(0, 0, 0, 0)))
	b.add_theme_stylebox_override("hover", UI.box(Color("f3faff"), 20, col, 4, true, Vector4(0, 0, 0, 0)))
	b.add_theme_stylebox_override("pressed", UI.box(Color("e3f1ff"), 20, col, 4, false, Vector4(0, 0, 0, 0)))
	var v := UI.vbox(4)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_right = -10
	v.offset_top = 10
	v.offset_bottom = -10
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(col, 14, Color(0, 0, 0, 0), 0, false, Vector4(8, 8, 8, 8)))
	badge.custom_minimum_size = Vector2(0, 76)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := UI.label(str(m.icon), 36, Color.WHITE)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(icon)
	v.add_child(badge)
	var nm := UI.label(str(m.name), 20, UI.INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	v.add_child(nm)
	var f: int = int(m.fatigue)
	var ft := "疲労が回復" if f < 0 else ("疲労 小" if f <= 5 else ("疲労 中" if f <= 10 else "疲労 大"))
	var fl := UI.label(ft, 15, UI.INK_SOFT)
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(fl)
	b.add_child(v)
	b.pressed.connect(func() -> void:
		host.sfx("select")
		_select(str(m.id)))
	cards[str(m.id)] = b
	return b

func _select(menu_id: String) -> void:
	sel_menu = menu_id
	for k: String in cards.keys():
		var m: Dictionary = Sched.menu_by_id(k)
		var col: Color = m.color
		var on: bool = k == menu_id
		var b: Button = cards[k]
		b.add_theme_stylebox_override("normal", UI.box(Color("fffbea") if on else Color(1, 1, 1, 0.92), 20, col if on else Color(1, 1, 1, 0.6), 5 if on else 3, true, Vector4(0, 0, 0, 0)))
	_set_bg(str(Sched.BACKGROUND_FOR_MENU.get(menu_id, "gym_day")))
	_refresh_detail()

func _est(menu: Dictionary, inten: Dictionary) -> Dictionary:
	var gm: float = G.tune("gameplay.training.gain_multiplier", 1.0)
	var fm: float = G.tune("gameplay.training.fatigue_multiplier", 1.0)
	var is_rest: bool = str(menu.id) == "rest"
	var team_bonus: float = 1.0 + G.team / 450.0
	var camp_mul: float = 1.35 if _camp else 1.0
	var gains := {}
	for key: String in menu.gains:
		gains[key] = float(menu.gains[key]) * (1.0 if is_rest else float(inten.gain)) * gm * team_bonus * G.GROWTH_SCALE * camp_mul
	var fat: float = float(menu.fatigue)
	if fat > 0.0:
		fat *= float(inten.fatigue) * fm * (1.2 if _camp else 1.0)
	var tg: float = float(menu.team) * float(inten.gain) * gm if not is_rest else float(menu.team)
	return {"gains": gains, "fatigue": fat, "team": tg}

func _refresh_detail() -> void:
	UI.clear(detail)
	var menu: Dictionary = Sched.menu_by_id(sel_menu)
	var inten: Dictionary = Sched.intensity_by_id(sel_inten)
	var est := _est(menu, inten)
	var head := UI.hbox(10)
	head.add_child(UI.chip(str(menu.icon), menu.color, 22))
	head.add_child(UI.label(str(menu.name), 32, UI.INK))
	detail.add_child(head)
	detail.add_child(UI.wrap_label(str(menu.desc), 19, UI.INK_SOFT))
	detail.add_child(UI.label("のびる能力（目安・部員の平均）", 17, UI.SKY_DEEP))
	for key: String in menu.gains:
		var r := UI.hbox(8)
		var nm := UI.label(str(Chars.STAT_NAMES.get(key, key)), 19, UI.INK)
		nm.custom_minimum_size = Vector2(110, 0)
		r.add_child(nm)
		var bar := UI.StatBar.new()
		bar.max_value = 6.0
		bar.value = float((est.gains as Dictionary)[key])
		bar.color = Chars.STAT_COLORS.get(key, UI.SKY)
		bar.custom_minimum_size = Vector2(160, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(bar)
		r.add_child(UI.label("+%.1f" % float((est.gains as Dictionary)[key]), 19, Color("e0457b")))
		detail.add_child(r)
	if float(est.team) > 0.0:
		var r2 := UI.hbox(8)
		var nm2 := UI.label("チームワーク", 19, UI.INK)
		nm2.custom_minimum_size = Vector2(110, 0)
		r2.add_child(nm2)
		r2.add_child(UI.label("+%.1f" % float(est.team), 19, UI.MINT))
		detail.add_child(r2)
	var fatigue_text := ""
	if float(est.fatigue) < 0.0:
		fatigue_text = "全員の疲労  %d 回復" % int(-float(est.fatigue))
	else:
		fatigue_text = "全員の疲労  +%d 目安" % int(round(float(est.fatigue)))
	detail.add_child(UI.label(fatigue_text, 19, UI.INK))
	detail.add_child(UI.label("強度", 17, UI.SKY_DEEP))
	var ir := UI.hbox(8)
	for it: Dictionary in Sched.INTENSITIES:
		var on: bool = str(it.id) == sel_inten
		var b: Button
		if on:
			b = UI.button(str(it.name), UI.ORANGE, 22, Vector2(0, 54))
		else:
			b = UI.flat_button(str(it.name), 22, Vector2(0, 54))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var iid := str(it.id)
		b.pressed.connect(func() -> void:
			host.sfx("select")
			sel_inten = iid
			_refresh_detail())
		ir.add_child(b)
	detail.add_child(ir)
	detail.add_child(UI.wrap_label(str(inten.desc), 16, UI.INK_SOFT))
	var warn: Array[String] = []
	var danger: Array[String] = []
	for id: String in Chars.PLAYER_IDS:
		var after: float = float(G.fatigue(id)) + float(est.fatigue)
		if G.is_injured(id):
			continue
		if after >= 85.0 and float(est.fatigue) > 0.0:
			danger.append(Chars.display_name(id))
		elif after >= 70.0 and float(est.fatigue) > 0.0:
			warn.append(Chars.display_name(id))
	if danger.size() > 0:
		var w := UI.panel(Color("ffe3ea"), 12, false, Vector4(12, 6, 12, 6))
		w.add_child(UI.wrap_label("ケガの危険：%s（疲労85以上）" % "、".join(danger), 17, Color("b0214f")))
		detail.add_child(w)
	elif warn.size() > 0:
		var w2 := UI.panel(Color("fff3d6"), 12, false, Vector4(12, 6, 12, 6))
		w2.add_child(UI.wrap_label("疲労に注意：%s" % "、".join(warn), 17, Color("9a5a00")))
		detail.add_child(w2)
	var inj: Array[String] = []
	for id2: String in Chars.PLAYER_IDS:
		if G.is_injured(id2):
			inj.append(Chars.display_name(id2))
	if inj.size() > 0:
		detail.add_child(UI.wrap_label("負傷中：%s（練習効果が小さくなります）" % "、".join(inj), 16, Color("b0214f")))
	detail.add_child(UI.spacer(0, 0, true))
	ok_btn = UI.button("この練習で決定", UI.ORANGE, 28, Vector2(0, 66))
	ok_btn.pressed.connect(_on_ok)
	detail.add_child(ok_btn)

func _on_ok() -> void:
	if _done:
		return
	_done = true
	host.sfx("confirm")
	var result: Dictionary = G.do_training(sel_menu, sel_inten)
	_show_result(result)

# ---------------------------------------------------------------- 結果
func _show_result(r: Dictionary) -> void:
	for c in get_children():
		if c != bg_holder:
			c.queue_free()
	var menu: Dictionary = Sched.menu_by_id(str(r.menu))
	var p := UI.panel(Color(1, 1, 1, 0.93), 22, true, Vector4(24, 16, 24, 16))
	p.position = Vector2(60, 24)
	p.size = Vector2(1160, 672)
	add_child(p)
	var v := UI.vbox(8)
	p.add_child(v)
	var head := UI.hbox(12)
	head.add_child(UI.chip(str(menu.icon), menu.color, 22))
	head.add_child(UI.label("%s　結果" % str(menu.name), 34, UI.INK))
	if bool(r.camp):
		head.add_child(UI.chip("合宿ボーナス", UI.PINK, 18))
	head.add_child(UI.spacer(0, 0, true))
	if float(r.team) > 0.0:
		head.add_child(UI.chip("チームワーク +%.1f" % float(r.team), UI.MINT, 20))
	v.add_child(head)
	var rows := UI.vbox(4)
	v.add_child(rows)
	var idx := 0
	for id: String in Chars.PLAYER_IDS:
		var pr: Dictionary = (r.players as Dictionary)[id]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UI.box(Color("f2f8ff") if idx % 2 == 0 else Color("e9f3fd"), 12, Color(0, 0, 0, 0), 0, false, Vector4(12, 4, 12, 4)))
		var h := UI.hbox(12)
		row.add_child(h)
		h.add_child(UI.face(id, 46, Chars.color_of(id)))
		var nm := UI.label(Chars.display_name(id), 21, UI.INK)
		nm.custom_minimum_size = Vector2(90, 0)
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(nm)
		var gh := UI.hbox(6)
		gh.custom_minimum_size = Vector2(430, 0)
		gh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var any := false
		for key: String in pr.gains:
			var gv: float = float(pr.gains[key])
			any = true
			var col: Color = Chars.STAT_COLORS.get(key, UI.SKY)
			gh.add_child(UI.chip("%s +%.1f" % [str(Chars.STAT_NAMES.get(key, key)), gv], col, 16))
		if not any:
			gh.add_child(UI.label("変化なし", 17, UI.INK_SOFT))
		h.add_child(gh)
		var fv: float = float(pr.fatigue)
		var fl := UI.label("疲労 %s%d  →  %d" % ["+" if fv >= 0.0 else "", int(round(fv)), G.fatigue(id)], 18, UI.INK)
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fl.custom_minimum_size = Vector2(190, 0)
		h.add_child(fl)
		var fb := UI.StatBar.new()
		fb.value = float(G.fatigue(id))
		var fcol := UI.MINT
		if G.fatigue(id) >= 70:
			fcol = Color("e0457b")
		elif G.fatigue(id) >= 40:
			fcol = UI.ORANGE
		fb.color = fcol
		fb.custom_minimum_size = Vector2(110, 12)
		fb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(fb)
		if bool(pr.injured):
			h.add_child(UI.chip("ケガ！", Color("e0457b"), 17))
		rows.add_child(row)
		row.modulate.a = 0.0
		var tw := row.create_tween()
		tw.tween_interval(0.12 * float(idx))
		tw.tween_property(row, "modulate:a", 1.0, 0.25)
		idx += 1
	v.add_child(UI.spacer(0, 0, true))
	var inj: Array = r.injuries
	if inj.size() > 0:
		var names: Array[String] = []
		for i: String in inj:
			names.append(Chars.display_name(i))
		var w := UI.panel(Color("ffe3ea"), 12, false, Vector4(14, 8, 14, 8))
		w.add_child(UI.wrap_label("%sが練習中にケガをしてしまいました。ケアや休養でしっかり治しましょう。" % "、".join(names), 19, Color("b0214f")))
		v.add_child(w)
		host.sfx("lose")
	else:
		host.sfx("grow")
	var ok := UI.button("OK", UI.ORANGE, 28, Vector2(0, 62))
	ok.pressed.connect(func() -> void:
		host.sfx("confirm")
		finished.emit(true))
	v.add_child(ok)
