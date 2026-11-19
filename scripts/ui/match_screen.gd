extends Control
## ラリー進行の所有者は _match_loop だけ。手動操作もラリーの境界で処理する。

signal finished(result: Dictionary)

const MatchSim = preload("res://scripts/match/match_sim.gd")
const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")

## 試合準備での表示順（第1ローテーションの P1〜P6 ＋ リベロ）と、コート上の役割表記
const PREP_ORDER: Array[String] = ["S", "OH1", "MB1", "OP", "OH2", "MB2", "L"]
const PREP_POS := {"S": "P1", "OH1": "P2", "MB1": "P3", "OP": "P4", "OH2": "P5", "MB2": "P6", "L": "LIB"}
const ROLE_SHORT := {"S": "S", "OH1": "OH", "OH2": "OH", "MB1": "MB", "MB2": "MB", "OP": "OP", "L": "リベロ"}
const LOG_LINES := 4

var host: Node
var game: Node
var sim: MatchSim
var tournament_id: String = ""
var round_index: int = 0
var phase: String = "PREP"
var rewards: Array[String] = []

var _tour: Dictionary = {}
var _round: Dictionary = {}
var _body: Control
var _modal_layer: Control
var _modal_card: PanelContainer
var _modal_content: VBoxContainer
var _modal_footer: HBoxContainer
var _modal_open: bool = false
var _modal_answer: String = ""
var _pending_action: String = ""
var _paused: bool = false
var _speed: float = 1.0
var _auto_play: bool = false
var _started: bool = false
var _rewarded: bool = false
var _emitted: bool = false
var _participants: Array[String] = []
var _initial_ids: Array[String] = []
var _court: CourtView
var _ball: BallView
var _tokens: Dictionary = {}
var _score_label: Label
var _set_label: Label
var _serve_label: Label
var _resource_label: Label
var _momentum_label: Label
var _status_label: Label
var _rot_label: Label
var _token_vis: Dictionary = {}
var _token_sig: String = ""
var _lay_pre: Array = [{}, {}]
var _lay_play: Array = [{}, {}]
var _momentum: UI.StatBar
var _log_labels: Array[Label] = []
var _logs: Array[String] = []
var _pause_button: Button
var _clutch_button: Button
var _tactic_button: Button
var _popup: PanelContainer
var _popup_label: Label
var _popup_faces: Dictionary = {}
var _banner: PanelContainer
var _banner_label: Label
var _popup_tween: Tween
var _banner_tween: Tween
var _cutin: Control
var _cutin_skip: bool = false
var _sub_rows: VBoxContainer
var _sub_title: Label
var _sub_candidates: HBoxContainer
var _sub_selected: String = ""

func setup(h: Node, tid: String, index: int) -> void:
	host = h
	game = host.game
	tournament_id = tid
	round_index = index
	_tour = Sched.tournament(tid)
	var rounds: Array = _tour.get("rounds", [])
	if not rounds.is_empty():
		round_index = clampi(index, 0, rounds.size() - 1)
		_round = rounds[round_index]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	if game == null or _round.is_empty():
		add_child(UI.label("大会データを読み込めませんでした。", 24, UI.INK))
		return
	var venue: String = "arena" if str(_tour.get("venue", "gym_day")) == "arena" else "gym_day"
	add_child(UI.make_bg("res://assets/backgrounds/%s.webp" % venue, 0.48))
	_body = Control.new()
	_body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_body)
	_modal_layer = Control.new()
	_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.visible = false
	add_child(_modal_layer)
	_build_prep()

func _place(node: Control, parent: Node, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func _section(parent: Node, rect: Rect2, color: Color = UI.PAPER) -> VBoxContainer:
	var panel: PanelContainer = UI.panel(color)
	_place(panel, parent, rect)
	var column: VBoxContainer = UI.vbox(8)
	panel.add_child(column)
	return column

func _square_face(id: String, diameter: int, ring: Color) -> Control:
	var face: Control = UI.face(id, diameter, ring)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return face

func _header(tag: String) -> void:
	var row: HBoxContainer = UI.hbox(14)
	_place(row, _body, Rect2(24, 16, 1232, 56))
	row.add_child(UI.chip(str(_tour.get("short", "大会")), UI.SKY_DEEP, 22))
	row.add_child(UI.label(str(_round.get("label", "")), 28, Color.WHITE, true))
	row.add_child(UI.spacer(0, 0, true))
	var marks: String = ""
	var rounds: Array = _tour.get("rounds", [])
	for i: int in rounds.size():
		marks += ("●" if i == round_index else "○") + "  "
	row.add_child(UI.label(marks, 24, UI.GOLD))
	row.add_child(UI.chip(tag, UI.MINT, 18))

func _build_prep() -> void:
	UI.clear(_body)
	_header("試合準備")
	var ours: VBoxContainer = _section(_body, Rect2(24, 88, 330, 536))
	ours.add_theme_constant_override("separation", 3)
	ours.add_child(UI.label("スタメン6人＋リベロ", 22, UI.SKY_DEEP, true))
	for slot: String in PREP_ORDER:
		var id: String = str(game.lineup[slot])
		var row: HBoxContainer = UI.hbox(8)
		row.add_child(_square_face(id, 46, Chars.color_of(id)))
		var info: VBoxContainer = UI.vbox(0)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var rating: float = float(game.slot_rating(slot, id)) * float(game.condition_factor(id))
		var name_row: HBoxContainer = UI.hbox(4)
		name_row.add_child(UI.label(Chars.display_name(id), 18, UI.INK, true))
		name_row.add_child(UI.spacer(0, 0, true))
		name_row.add_child(UI.label("%d %s" % [roundi(rating), Chars.rank_letter(rating)], 18, UI.SKY_DEEP))
		if game.is_injured(id):
			name_row.add_child(UI.chip("負傷", UI.PINK, 16))
		info.add_child(name_row)
		var slot_text: String = "%s　%s" % [str(PREP_POS[slot]), str(game.SLOT_NAMES[slot])]
		info.add_child(UI.label(slot_text + "　疲労 %d" % int(game.fatigue(id)), 16, UI.INK_SOFT))
		var fatigue_bar: UI.StatBar = UI.StatBar.new()
		fatigue_bar.value = float(game.fatigue(id))
		fatigue_bar.color = UI.ORANGE
		fatigue_bar.custom_minimum_size = Vector2(0, 4)
		info.add_child(fatigue_bar)
		ours.add_child(row)
	ours.add_child(UI.spacer(0, 0, true))
	var order: Button = UI.flat_button("オーダー変更", 20)
	order.disabled = not host.has_method("open_lineup")
	order.tooltip_text = "試合前に選手の配置を変更します。" if not order.disabled else "オーダー変更は利用できません。"
	order.pressed.connect(_open_lineup)
	ours.add_child(order)
	var opponent: VBoxContainer = _section(_body, Rect2(370, 88, 300, 536))
	opponent.add_theme_constant_override("separation", 4)
	opponent.add_child(UI.label("対戦校", 20, UI.INK_SOFT))
	var crest_row: HBoxContainer = UI.hbox()
	crest_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var crest: PanelContainer = UI.panel(UI.SKY_DEEP, 64, false, Vector4(10, 10, 10, 10))
	crest.custom_minimum_size = Vector2(86, 86)
	var initial: Label = UI.label(str(_round.opp).left(1), 42, Color.WHITE, true)
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crest.add_child(initial)
	crest_row.add_child(crest)
	opponent.add_child(crest_row)
	var school: Label = UI.wrap_label(str(_round.opp), 26, UI.SKY_DEEP)
	school.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	opponent.add_child(school)
	if bool(_round.get("rival", false)):
		opponent.add_child(UI.chip("宿敵", UI.PINK, 20))
	opponent.add_child(UI.wrap_label(str(_round.get("note", "")), 16))
	var study: float = float(game.scout)
	var style: Dictionary = Sched.STYLES.get(str(_round.style), Sched.STYLES.balanced)
	opponent.add_child(UI.label("戦い方：" + (str(style.name) if study >= 20.0 else "？？？"), 18, UI.INK))
	var star_count: int = clampi(roundi(float(_round.r) / 20.0), 1, 5)
	var stars: String = "★".repeat(star_count) + "☆".repeat(5 - star_count)
	opponent.add_child(UI.label("強さ " + stars, 20, UI.ORANGE))
	if study >= 45.0:
		opponent.add_child(UI.wrap_label(str(style.hint), 16, UI.INK_SOFT))
		opponent.add_child(UI.label("相手総合 約%d" % int(_round.r), 20, UI.INK))
	opponent.add_child(UI.label("自校総合 %.1f" % float(game.team_rating()), 20, UI.SKY_DEEP))
	opponent.add_child(UI.spacer(0, 0, true))
	opponent.add_child(UI.wrap_label("研究度 %d / 100\n戦術研究で相手の情報が増えます。" % int(study), 16, UI.INK_SOFT))
	var plans: VBoxContainer = _section(_body, Rect2(686, 88, 570, 536))
	plans.add_child(UI.label("この試合の作戦", 22, UI.SKY_DEEP, true))
	_build_plan_picker(plans, true)
	var start: Button = UI.button("試合開始　→", UI.PINK, 26, Vector2(0, 60))
	_place(start, _body, Rect2(370, 640, 886, 60))
	start.pressed.connect(_start_match)
	var note: Label = UI.wrap_label("25点先取(24-24以降は2点差)\n3セットマッチ・2セット先取", 17, Color.WHITE)
	_place(note, _body, Rect2(32, 636, 330, 60))

func _open_lineup() -> void:
	if _started or _modal_open or not host.has_method("open_lineup"):
		return
	var node: Node = host.open_lineup()
	if not is_instance_valid(node) or not node is Control or not node.has_signal("finished"):
		if is_instance_valid(node):
			node.queue_free()
		host.toast("オーダー画面を開けませんでした。", UI.PINK)
		return
	_modal_open = true
	host.sfx("confirm")
	add_child(node)
	await node.finished
	if not is_inside_tree():
		return
	if is_instance_valid(node):
		node.queue_free()
	_modal_open = false
	_build_prep()

func _build_plan_picker(parent: VBoxContainer, compact: bool = false) -> void:
	var row: HBoxContainer = UI.hbox(8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	var databases: Array[Dictionary] = [MatchSim.PLAN_O, MatchSim.PLAN_D, MatchSim.PLAN_V]
	var keys: Array[String] = ["o", "d", "v"]
	var names: Array[String] = ["攻撃", "守備", "サーブ"]
	var style: Dictionary = Sched.STYLES.get(str(_round.style), Sched.STYLES.balanced)
	for i: int in 3:
		var col: VBoxContainer = UI.vbox(6)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = 1.0
		row.add_child(col)
		col.add_child(UI.label(names[i], 20, UI.SKY_DEEP, true))
		var group: ButtonGroup = ButtonGroup.new()
		var data: Dictionary = databases[i]
		var key: String = keys[i]
		var current: Dictionary = sim.plan if _started else game.tactics
		for choice: String in data:
			var entry: Dictionary = data[choice]
			var recommended: bool = float(game.scout) >= 70.0 and str(style.get("best_" + key, "")) == choice
			var b: Button = UI.flat_button("", 18, Vector2(0, 100 if compact else 96))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.toggle_mode = true
			b.button_group = group
			b.set_pressed_no_signal(str(current.get(key, "")) == choice)
			b.add_theme_stylebox_override("pressed", UI.box(Color("d5edff"), 14, UI.SKY_DEEP, 3, false, Vector4(8, 6, 8, 6)))
			b.tooltip_text = str(entry.name) + "\n" + str(entry.desc)
			var contents: VBoxContainer = UI.vbox(3)
			contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var title: Label = UI.wrap_label(str(entry.name), 18, UI.INK)
			title.max_lines_visible = 1
			title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			contents.add_child(title)
			var desc: Label = UI.wrap_label(str(entry.desc), 16, UI.INK_SOFT)
			desc.max_lines_visible = 1 if recommended else 2
			desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			contents.add_child(desc)
			if recommended:
				contents.add_child(UI.label("おすすめ", 16, UI.ORANGE, true))
			var inset: MarginContainer = UI.margin(contents, 8, 6, 8, 6)
			inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(inset)
			# ボタンの最小サイズにも内容の高さを反映する。
			inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			b.clip_contents = true
			col.add_child(b)
			b.pressed.connect(_choose_plan.bind(key, choice))

func _choose_plan(key: String, choice: String) -> void:
	var plan: Dictionary = (sim.plan if _started else game.tactics).duplicate()
	plan[key] = choice
	game.tactics = plan.duplicate()
	if _started:
		sim.set_plan(str(plan.o), str(plan.d), str(plan.v))
	host.sfx("confirm")

func _start_match() -> void:
	if _started or _modal_open or not is_inside_tree():
		return
	var changes: Array[String] = game.fix_lineup()
	for text: String in changes:
		host.toast(text, UI.ORANGE)
	# 控えが足りない場合は、ケガをおして出場する（能力が下がる）。
	var playing_hurt: Array[String] = []
	for slot: String in game.SLOT_KEYS:
		var pid: String = str(game.lineup[slot])
		if game.is_injured(pid):
			playing_hurt.append(Chars.display_name(pid))
	if playing_hurt.size() > 0:
		host.toast("控えが足りず、%sはケガをおして出場します。" % "、".join(playing_hurt), UI.PINK)
	sim = MatchSim.new(game, tournament_id, _round, game.rng)
	_started = true
	phase = "LIVE"
	_initial_ids = sim.our_ids().duplicate()
	_participants = _initial_ids.duplicate()
	host.sfx("whistle")
	_build_live()
	_match_loop.call_deferred()

func _build_live() -> void:
	UI.clear(_body)
	_header("試合中")
	var court_panel: PanelContainer = UI.panel(Color(0.94, 0.97, 1.0, 0.94), 20, true, Vector4(6, 6, 6, 6))
	_place(court_panel, _body, Rect2(24, 88, 788, 536))
	_court = CourtView.new()
	court_panel.add_child(_court)
	_tokens.clear()
	_token_vis.clear()
	_token_sig = ""
	_build_tokens()
	_ball = BallView.new()
	_ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_court.add_child(_ball)
	_ball.position = Vector2(388, 260)
	var right: VBoxContainer = _section(_body, Rect2(828, 88, 428, 536))
	right.add_theme_constant_override("separation", 6)
	_set_label = UI.label("", 20, UI.INK_SOFT)
	right.add_child(_set_label)
	_score_label = UI.label("", 40, UI.SKY_DEEP, true)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(_score_label)
	_serve_label = UI.wrap_label("", 19, UI.INK)
	right.add_child(_serve_label)
	_status_label = UI.label("", 24, UI.PINK, true)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(_status_label)
	_momentum_label = UI.label("", 18, UI.INK_SOFT)
	right.add_child(_momentum_label)
	_momentum = UI.StatBar.new()
	_momentum.custom_minimum_size = Vector2(0, 14)
	_momentum.color = UI.MINT
	right.add_child(_momentum)
	_resource_label = UI.label("", 18, UI.INK)
	right.add_child(_resource_label)
	_rot_label = UI.wrap_label("", 16, UI.INK_SOFT)
	right.add_child(_rot_label)
	right.add_child(UI.label("ラリーログ", 20, UI.SKY_DEEP, true))
	_log_labels.clear()
	for i: int in LOG_LINES:
		var line: Label = UI.wrap_label("", 18, UI.INK if i == LOG_LINES - 1 else UI.INK_SOFT)
		line.max_lines_visible = 2 if i == LOG_LINES - 1 else 1
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.custom_minimum_size.y = 36
		right.add_child(line)
		_log_labels.append(line)
	var controls: HBoxContainer = UI.hbox(10)
	_place(controls, _body, Rect2(24, 642, 1232, 58))
	controls.add_child(UI.label("速度", 18, Color.WHITE))
	var speed_group: ButtonGroup = ButtonGroup.new()
	for multiplier: int in [1, 2, 4]:
		var speed_button: Button = UI.flat_button("×%d" % multiplier, 20, Vector2(70, 48))
		speed_button.toggle_mode = true
		speed_button.button_group = speed_group
		speed_button.set_pressed_no_signal(is_equal_approx(_speed, float(multiplier)))
		speed_button.pressed.connect(_set_speed.bind(float(multiplier)))
		controls.add_child(speed_button)
	controls.add_child(UI.spacer(0, 0, true))
	_pause_button = UI.flat_button("一時停止", 20, Vector2(144, 48))
	_pause_button.pressed.connect(_toggle_pause)
	controls.add_child(_pause_button)
	_clutch_button = UI.button("ここ一番！", UI.PINK, 22, Vector2(180, 48))
	_clutch_button.pressed.connect(_request_action.bind("clutch"))
	controls.add_child(_clutch_button)
	_tactic_button = UI.button("作戦・交代", UI.SKY, 22, Vector2(180, 48))
	_tactic_button.pressed.connect(_request_action.bind("tactics"))
	controls.add_child(_tactic_button)
	_build_announcements()
	_refresh_live()

func _lineup_sig() -> String:
	var parts: Array[String] = []
	for slot: String in game.SLOT_KEYS:
		parts.append(str(sim.lineup[slot]))
	return ",".join(parts)

func _build_tokens() -> void:
	## 自校7枠(6人＋リベロ)と相手7枠のトークンを作り直す。コートに立つのは各チーム6人だけ。
	for key: String in _tokens:
		var old: Control = _tokens[key]
		if is_instance_valid(old):
			old.queue_free()
	_tokens.clear()
	_token_vis.clear()
	for slot: String in game.SLOT_KEYS:
		var id: String = str(sim.lineup[slot])
		var token: Control = UI.face(id, 54, Chars.color_of(id))
		token.set_meta("d", 54)
		_court.add_child(token)
		var caption: Label = UI.label("%s %s" % [Chars.display_name(id), str(ROLE_SHORT[slot])], 16, UI.INK)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place(caption, token, Rect2(-34, 54, 122, 24))
		_tokens[slot] = token
	for key: String in ["o1", "o2", "o3", "o4", "o5", "o6", "oL"]:
		var libero: bool = key == "oL"
		var token: PanelContainer = UI.panel(UI.GOLD if libero else UI.ORANGE, 30, false, Vector4(0, 0, 0, 0))
		token.set_meta("d", 50)
		var number: Label = UI.label("L" if libero else str(int(key.substr(1))), 26, UI.INK if libero else Color.WHITE, true)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		token.add_child(number)
		_court.add_child(token)
		_tokens[key] = token
	_token_sig = _lineup_sig()
	if _ball != null:
		_ball.move_to_front()
	_apply_layouts(_current_layouts(), sim.serving, false)

func _current_layouts() -> Array:
	return [sim.layout(0, sim.serving == 0), sim.layout(1, sim.serving == 1)]

func _cache_layouts() -> void:
	## ラリー開始前の配置を保存する。step_rally() 後はローテーションが進んでしまうため。
	_lay_pre = _current_layouts()
	_lay_play = [sim.layout(0, false), sim.layout(1, false)]

func _apply_layouts(lays: Array, serve_side: int, animate: bool) -> void:
	## 各トークンを配置する。レイアウトに無い選手(リベロと交代中のミドル等)は控える。
	for key: String in _tokens:
		var token: Control = _tokens[key]
		var side: int = 1 if key.begins_with("o") else 0
		var lay: Dictionary = lays[side]
		if not lay.has(key):
			token.visible = false
			_token_vis[key] = false
			continue
		var pos: int = int(lay[key])
		var target: Vector2 = _court.normalized(side, pos, serve_side == side and pos == 1)
		var diameter: int = int(token.get_meta("d", 54))
		var was_visible: bool = bool(_token_vis.get(key, false))
		token.visible = true
		_token_vis[key] = true
		if animate and was_visible and not _auto_play:
			var from: Vector2 = Vector2(token.anchor_left, token.anchor_top)
			if from.distance_to(target) > 0.002:
				var tween: Tween = create_tween()
				tween.tween_method(_move_token.bind(token, diameter), from, target, 0.32 / maxf(_speed, 1.0))
		else:
			_token_anchor(token, target, diameter)

func _move_token(value: Vector2, token: Control, diameter: int) -> void:
	if is_instance_valid(token):
		_token_anchor(token, value, diameter)

func _sync_tokens(animate: bool) -> void:
	if _court == null or sim == null:
		return
	if _lineup_sig() != _token_sig:
		_build_tokens()
	else:
		_apply_layouts(_current_layouts(), sim.serving, animate)

func _slot_point(side: int, slot: String, serve: bool = false) -> Vector2:
	var lay: Dictionary = _lay_pre[side] if serve else _lay_play[side]
	if lay.has(slot):
		var pos: int = int(lay[slot])
		return _court.normalized(side, pos, serve and pos == 1) * _court.size
	return _court.size * Vector2(0.5, 0.75 if side == 0 else 0.25)

func _token_anchor(token: Control, point: Vector2, diameter: int) -> void:
	token.anchor_left = point.x
	token.anchor_right = point.x
	token.anchor_top = point.y
	token.anchor_bottom = point.y
	token.offset_left = -float(diameter) / 2.0
	token.offset_top = -float(diameter) / 2.0
	token.offset_right = float(diameter) / 2.0
	token.offset_bottom = float(diameter) / 2.0
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _build_announcements() -> void:
	_popup = UI.panel(Color(0.98, 0.99, 1.0, 0.98), 20, true)
	_place(_popup, _body, Rect2(170, 100, 500, 88))
	var row: HBoxContainer = UI.hbox(12)
	_popup.add_child(row)
	for id: String in Chars.ALL_IDS:
		var face: Control = UI.face(id, 60, Chars.color_of(id))
		face.visible = false
		row.add_child(face)
		_popup_faces[id] = face
	_popup_label = UI.wrap_label("", 28, UI.SKY_DEEP)
	row.add_child(_popup_label)
	_popup.visible = false
	_banner = UI.panel(UI.SKY_DEEP, 20, true)
	_place(_banner, _body, Rect2(130, 278, 580, 100))
	_banner_label = UI.label("", 28, Color.WHITE, true)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_label)
	_banner.visible = false

func _set_speed(value: float) -> void:
	_speed = value
	host.sfx("confirm")

func _toggle_pause() -> void:
	if phase != "LIVE" or _modal_open:
		return
	_paused = not _paused
	_pause_button.text = "再開" if _paused else "一時停止"
	host.sfx("confirm")

func _request_action(kind: String) -> void:
	if phase != "LIVE" or _modal_open or not _pending_action.is_empty() or sim.finished:
		return
	if kind == "clutch" and sim.clutch_used:
		return
	_pending_action = kind
	_clutch_button.disabled = true
	_tactic_button.disabled = true
	host.sfx("confirm")

func _refresh_live() -> void:
	_set_label.text = "第%dセット　セット数 %d - %d　（25点先取）" % [sim.set_no, sim.sets[0], sim.sets[1]]
	_score_label.text = "%02d　-　%02d" % [sim.score[0], sim.score[1]]
	_serve_label.text = "%sハルソラ高校　対　%s%s" % ["● " if sim.serving == 0 else "", sim.opp_name, " ●" if sim.serving == 1 else ""]
	_serve_label.tooltip_text = "● はサーブ権"
	var status: Dictionary = sim.point_status()
	match str(status.kind):
		"set_point":
			_status_label.text = "セットポイント！" if int(status.side) == 0 else "相手セットポイント……"
		"match_point":
			_status_label.text = "マッチポイント！" if int(status.side) == 0 else "相手マッチポイント……"
		"deuce":
			_status_label.text = "デュース！ 2点差がつくまで続く"
		_:
			_status_label.text = "コートチェンジ済み(13点)" if sim.court_changed else ""
	_status_label.add_theme_color_override("font_color", UI.INK_SOFT if str(status.kind) == "" else (UI.PINK if int(status.side) != 1 else UI.SKY_DEEP))
	_momentum_label.text = "勢い　自校 %d　相手 %d" % [sim.mom[0], sim.mom[1]]
	_momentum.value = clampf(50.0 + float(sim.mom[0] - sim.mom[1]) * 15.0, 0.0, 100.0)
	_momentum.queue_redraw()
	_resource_label.text = "タイムアウト 自%d・相%d　交代 残り%d/6" % [sim.timeouts, sim.opp_timeouts, sim.subs_left]
	_rot_label.text = "自校ローテ%d：%s\n相手ローテ%d：%s" % [sim.rotation_number(0), sim.our_rot_note(), sim.rotation_number(1), sim.opp_rot_note()]
	_clutch_button.disabled = sim.clutch_used or not _pending_action.is_empty() or sim.finished
	_tactic_button.disabled = not _pending_action.is_empty() or sim.finished

func _add_log(text: String) -> void:
	if text.is_empty():
		return
	_logs.append(text)
	while _logs.size() > LOG_LINES:
		_logs.pop_front()
	for i: int in _log_labels.size():
		var index: int = i - (_log_labels.size() - _logs.size())
		_log_labels[i].text = _logs[index] if index >= 0 else ""
		_log_labels[i].tooltip_text = _log_labels[i].text

func _match_loop() -> void:
	while is_inside_tree() and phase == "LIVE" and not sim.finished:
		if not _pending_action.is_empty():
			var requested: String = _pending_action
			_pending_action = ""
			await _decision(requested)
			if not is_inside_tree():
				return
			_sync_tokens(false)
			_refresh_live()
			continue
		if _paused or _modal_open:
			await get_tree().process_frame
			continue
		var decision: Dictionary = sim.next_decision()
		if not decision.is_empty():
			await _decision(str(decision.kind))
			if not is_inside_tree():
				return
			_sync_tokens(false)
			_refresh_live()
			continue
		_cache_layouts()
		var rally: Dictionary = sim.step_rally()
		var actor: String = str(rally.actor)
		if actor in Chars.PLAYER_IDS and actor not in _participants:
			_participants.append(actor)
		await _animate_rally(rally)
		if not is_inside_tree():
			return
		for extra: Variant in rally.get("extra", []):
			_add_log(str(extra))
		_add_log(str(rally.text))
		host.sfx("point")
		if str(rally.kind) in ["ace", "block"]:
			host.sfx(str(rally.kind))
		_refresh_live()
		_jump_tokens(int(rally.winner))
		if bool(rally.big):
			_show_big(rally)
		if bool(rally.get("court_change", false)):
			_flash_banner("コートチェンジ！　13点に到達")
			_add_log("第3セットは13点でコートチェンジ。")
		if rally.has("set_end"):
			var ended: Dictionary = rally.set_end
			_show_set_banner(ended)
			# シミュレーターは次セットの点数を先に初期化するので、終了点を保持して見せる。
			_score_label.text = "%02d　-　%02d" % [int(ended.score[0]), int(ended.score[1])]
			_set_label.text = "第%dセット終了　セット数 %d - %d" % [sim.set_history.size(), sim.sets[0], sim.sets[1]]
			await _live_delay(1.1)
			if not is_inside_tree():
				return
			_sync_tokens(false)
		else:
			_sync_tokens(true)
			await _live_delay(0.32)
	if not is_inside_tree():
		return
	_pending_action = ""
	_paused = false
	host.sfx("whistle")
	_build_result()
	if _auto_play:
		await get_tree().process_frame
		if is_inside_tree():
			_finish_result()

func _live_delay(seconds: float) -> void:
	if _auto_play:
		await get_tree().process_frame
		return
	var elapsed: float = 0.0
	while is_inside_tree() and elapsed < seconds:
		if not _pending_action.is_empty():
			return
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if not _paused:
			elapsed += get_process_delta_time() * _animation_speed()

func _animation_speed() -> float:
	# rally_speed は待ち時間倍率。小さいほど速くなる既存チューニング項目。
	return _speed / maxf(0.05, float(game.tune("gameplay.match.rally_speed", 1.0)))

func _animate_rally(rally: Dictionary) -> void:
	var trace: Array = rally.get("trace", [])
	if trace.is_empty():
		return
	var segment_time: float = 0.78 / float(trace.size() + 1)
	for event: Dictionary in trace:
		if not is_inside_tree():
			return
		var side: int = int(event.get("side", 0))
		var kind: String = str(event.get("t", "recv"))
		var point: Vector2 = _slot_point(side, str(event.get("slot", "")), kind == "serve")
		match kind:
			"set": point.y = _court.size.y * (0.66 if side == 0 else 0.34)
			"attack": point.y = _court.size.y * (0.57 if side == 0 else 0.43)
			"block", "net": point = Vector2(_court.size.x * 0.51, _court.size.y * (0.52 if side == 0 else 0.48))
			"ace": point = Vector2(_court.size.x * 0.66, _court.size.y * (0.82 if side == 0 else 0.18))
			"out": point = Vector2(_court.size.x * 0.96, _court.size.y * (0.24 if side == 0 else 0.76))
		if kind == "serve":
			_ball.position = point - Vector2(11, 11)
			if bool(rally.get("swap_after_serve", false)):
				# サーブを打ったミドルはリベロと交代してコートに入る(リベロはサーブ不可)。
				_apply_layouts(_lay_play, -1, true)
		else:
			await _ball_segment(point, segment_time, 20.0 if kind in ["set", "attack"] else 8.0)
		if kind == "attack":
			await _ball_segment(Vector2(point.x, _court.size.y * (0.28 if side == 0 else 0.72)), segment_time, 10.0)
	if not _auto_play:
		await _live_delay(0.05)

func _ball_segment(point: Vector2, duration: float, arc: float) -> void:
	if _auto_play:
		_ball.position = point - Vector2(11, 11)
		return
	var start: Vector2 = _ball.position
	var end: Vector2 = point - Vector2(11, 11)
	var tween: Tween = create_tween()
	tween.tween_method(_ball_arc.bind(start, end, arc), 0.0, 1.0, maxf(duration, 0.018))
	while is_inside_tree() and tween.is_running():
		tween.set_speed_scale(0.0 if _paused and _pending_action.is_empty() else _animation_speed())
		await get_tree().process_frame

func _ball_arc(value: float, start: Vector2, end: Vector2, height: float) -> void:
	if is_instance_valid(_ball):
		_ball.position = start.lerp(end, value) - Vector2(0, sin(value * PI) * height)

func _jump_tokens(side: int) -> void:
	if _auto_play:
		return
	for key: String in _tokens:
		if key.begins_with("o") != (side == 1):
			continue
		var token: Control = _tokens[key]
		if not token.visible:
			continue
		var base: float = token.position.y
		var tween: Tween = token.create_tween()
		tween.tween_property(token, "position:y", base - 10.0, 0.10 / _speed).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(token, "position:y", base, 0.13 / _speed)

func _show_big(rally: Dictionary) -> void:
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
	for id: String in _popup_faces:
		_popup_faces[id].visible = id == str(rally.actor)
	var title: String = "スパイク決まった！"
	match str(rally.kind):
		"ace": title = "サービスエース！"
		"block": title = "ブロックポイント！"
	if int(rally.winner) == 1:
		title = "相手の" + title
	_popup_label.text = title
	_popup.visible = true
	_popup.modulate.a = 1.0
	if not _auto_play:
		_popup_tween = _popup.create_tween()
		_popup_tween.tween_interval(0.72 / _speed)
		_popup_tween.tween_property(_popup, "modulate:a", 0.0, 0.18 / _speed)
		_popup_tween.tween_callback(_popup.hide)

func _show_set_banner(ended: Dictionary) -> void:
	_flash_banner("セット%s！　%d - %d" % ["獲得" if int(ended.winner) == 0 else "終了", int(ended.score[0]), int(ended.score[1])])

func _flash_banner(text: String) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_label.text = text
	_banner.visible = true
	_banner.modulate.a = 1.0
	if not _auto_play:
		_banner_tween = _banner.create_tween()
		_banner_tween.tween_interval(0.9 / _speed)
		_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.2 / _speed)
		_banner_tween.tween_callback(_banner.hide)

# ---------------------------------------------------------------- 決定モーダル
func _open_modal(title: String, subtitle: String) -> void:
	_modal_open = true
	_modal_answer = ""
	_modal_layer.visible = true
	UI.clear(_modal_layer)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.03, 0.07, 0.16, 0.79)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(dim)
	_modal_card = UI.panel(UI.PAPER, 22, true, Vector4(24, 16, 24, 16))
	_place(_modal_card, _modal_layer, Rect2(60, 28, 1160, 664))
	var column: VBoxContainer = UI.vbox(8)
	_modal_card.add_child(column)
	column.add_child(UI.label(title, 28, UI.SKY_DEEP, true))
	column.add_child(UI.wrap_label(subtitle, 18, UI.INK_SOFT))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_modal_content = UI.vbox(10)
	_modal_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_modal_content)
	_modal_footer = UI.hbox(12)
	column.add_child(_modal_footer)

func _modal_button(text: String, answer: String, primary: bool = true) -> Button:
	var button: Button = UI.button(text, UI.SKY if primary else UI.INK_SOFT, 22, Vector2(0, 50))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(_answer_modal.bind(answer))
	_modal_footer.add_child(button)
	return button

func _answer_modal(answer: String) -> void:
	if not _modal_open or not _modal_answer.is_empty():
		return
	_modal_answer = answer
	host.sfx("confirm")

func _await_modal() -> String:
	while is_inside_tree() and _modal_open and _modal_answer.is_empty():
		await get_tree().process_frame
	return _modal_answer

func _close_modal() -> void:
	_modal_open = false
	_modal_layer.visible = false
	UI.clear(_modal_layer)
	_sub_rows = null
	_sub_title = null
	_sub_candidates = null

func _decision(kind: String) -> void:
	if kind == "clutch" and sim.clutch_used:
		return
	if kind == "clutch":
		await _clutch_picker()
		return
	var title: String = "作戦・選手交代"
	var subtitle: String = "作戦はすぐに反映されます。交代する枠を選び、控えの部員を指名してください。"
	match kind:
		"setbreak":
			title = "セット間ミーティング"
			var previous: Array = sim.set_history.back()
			subtitle = "前のセット %d - %d　作戦とメンバーを見直そう。" % [int(previous[0]), int(previous[1])]
		"timeout":
			title = "相手の連続得点！"
			subtitle = "タイムアウトで流れを変えますか？ 作戦も変更できます。"
	_open_modal(title, subtitle)
	var plan_box: VBoxContainer = UI.vbox(8)
	_modal_content.add_child(plan_box)
	_build_plan_picker(plan_box)
	if kind in ["setbreak", "tactics"]:
		var sub_box: VBoxContainer = UI.vbox(8)
		sub_box.visible = false
		_modal_content.add_child(sub_box)
		_build_substitution(sub_box)
		var tabs: HBoxContainer = UI.hbox(8)
		var tab_group: ButtonGroup = ButtonGroup.new()
		for entry: Array in [["作戦", true], ["選手交代（残り%d回）" % sim.subs_left, false]]:
			var tab: Button = UI.flat_button(str(entry[0]), 20, Vector2(240, 46))
			tab.toggle_mode = true
			tab.button_group = tab_group
			tab.set_pressed_no_signal(bool(entry[1]))
			tab.pressed.connect(_show_modal_tab.bind(plan_box, sub_box, not bool(entry[1])))
			tabs.add_child(tab)
		_modal_content.add_child(tabs)
		_modal_content.move_child(tabs, 0)
	if kind == "timeout":
		_modal_button("タイムアウトを取る（残り%d）" % sim.timeouts, "timeout")
		_modal_button("このまま続ける", "continue", false)
	else:
		_modal_button("次のセットへ" if kind == "setbreak" else "試合に戻る", "continue")
	if _auto_play:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_answer_modal("timeout" if kind == "timeout" else "continue")
	var answer: String = await _await_modal()
	if not is_inside_tree():
		return
	_close_modal()
	if answer == "timeout":
		await _timeout_picker()

func _timeout_picker() -> void:
	_open_modal("誰に声をかける？（タイムアウト30秒）", "絆が高い部員ほど声かけの効果が大きくなります。効果は次の12ラリー続きます。")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_modal_content.add_child(grid)
	for id: String in Chars.ALL_IDS:
		var button: Button = UI.flat_button("", 20, Vector2(350, 92))
		var row: HBoxContainer = UI.hbox(12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_square_face(id, 58, Chars.color_of(id)))
		var info: VBoxContainer = UI.vbox(4)
		info.add_child(UI.label(Chars.display_name(id), 22, UI.INK))
		info.add_child(UI.label("絆Lv %d" % int(game.bond(id)), 18, UI.PINK))
		row.add_child(info)
		var margin: MarginContainer = UI.margin(row, 12, 10, 12, 10)
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(margin)
		button.pressed.connect(_answer_modal.bind(id))
		grid.add_child(button)
	_modal_button("戻る（消費しない）", "cancel", false)
	if _auto_play:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_answer_modal("suzu")
	var target: String = await _await_modal()
	if not is_inside_tree():
		return
	_close_modal()
	if target != "cancel" and not target.is_empty():
		var response: Dictionary = sim.take_timeout(target)
		if not response.is_empty():
			host.sfx("whistle")
			_add_log("%sに声をかけた。チームの気持ちが整った！" % Chars.display_name(target))

func _show_modal_tab(plan_box: Control, sub_box: Control, show_sub: bool) -> void:
	if not is_instance_valid(plan_box) or not is_instance_valid(sub_box):
		return
	plan_box.visible = not show_sub
	sub_box.visible = show_sub
	host.sfx("confirm")

func _build_substitution(parent: Control) -> void:
	_sub_title = UI.label("", 22, UI.SKY_DEEP)
	parent.add_child(_sub_title)
	_sub_rows = UI.vbox(6)
	parent.add_child(_sub_rows)
	_sub_candidates = UI.hbox(8)
	parent.add_child(_sub_candidates)
	_refresh_substitution()

func _refresh_substitution() -> void:
	UI.clear(_sub_rows)
	UI.clear(_sub_candidates)
	_sub_title.text = "選手交代　このセットの残り %d / 6 回" % sim.subs_left
	_sub_rows.add_child(UI.wrap_label("控えは1セットに1回だけ出場でき、下がった先発は元のポジションにだけ戻れます。リベロは後衛のミドルと自動で入れ替わります（交代回数には数えません）。", 16, UI.INK_SOFT))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_sub_rows.add_child(grid)
	for pos: int in range(1, 7):
		var slot: String = sim.slot_at(0, pos)
		var id: String = str(sim.lineup[slot])
		var line: String = "前衛" if pos in [2, 3, 4] else "後衛"
		var button: Button = UI.flat_button("P%d %s　%s　%s" % [pos, str(ROLE_SHORT[slot]), Chars.display_name(id), line], 19, Vector2(360, 48))
		button.disabled = sim.subs_left <= 0
		button.toggle_mode = true
		button.set_pressed_no_signal(_sub_selected == slot)
		button.pressed.connect(_select_sub_slot.bind(slot))
		grid.add_child(button)
	if _sub_selected.is_empty():
		_sub_candidates.add_child(UI.label("交代する枠を選んでください。", 18, UI.INK_SOFT))
		return
	_sub_candidates.add_child(UI.label("%s の交代候補 →" % str(ROLE_SHORT[_sub_selected]), 20, UI.SKY_DEEP))
	for id: String in Chars.PLAYER_IDS:
		if id in sim.our_ids():
			continue
		var reason: String = sim.sub_reason(_sub_selected, id)
		var button: Button = UI.flat_button(Chars.display_name(id) + ("（負傷）" if game.is_injured(id) else " を投入"), 20)
		button.disabled = reason != ""
		button.tooltip_text = reason
		button.pressed.connect(_substitute.bind(_sub_selected, id))
		_sub_candidates.add_child(button)
		if reason != "" and not game.is_injured(id):
			_sub_candidates.add_child(UI.wrap_label(reason, 15, UI.INK_SOFT))

func _select_sub_slot(slot: String) -> void:
	_sub_selected = slot
	host.sfx("confirm")
	_refresh_substitution()

func _substitute(slot: String, id: String) -> void:
	var old: String = str(sim.lineup[slot])
	if not sim.substitute(slot, id):
		host.sfx("cancel")
		return
	if id not in _participants:
		_participants.append(id)
	_sync_tokens(false)
	_add_log("%s → %s　選手交代（残り%d回）" % [Chars.display_name(old), Chars.display_name(id), sim.subs_left])
	host.sfx("confirm")
	_sub_selected = ""
	_refresh_substitution()
	_refresh_live()

func _clutch_picker() -> void:
	_open_modal("ここ一番の指名", "効果は5ラリー。覚醒・共鳴、そして絆が、部員の特技を強くします。指名は各セット1回です。控えのあかりは「ピンチサーバー」として、サーバーと交代で入ります（交代枠を1回使用）。")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_modal_content.add_child(grid)
	var candidates: Array[String] = sim.clutch_candidates()
	for id: String in candidates:
		var button: Button = UI.flat_button("", 20, Vector2(352, 172))
		var contents: VBoxContainer = UI.vbox(4)
		contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var head: HBoxContainer = UI.hbox(8)
		head.add_child(_square_face(id, 48, Chars.color_of(id)))
		var names: VBoxContainer = UI.vbox(2)
		names.add_child(UI.label(Chars.display_name(id), 22, UI.INK, true))
		var level: String = "絆Lv %d" % int(game.bond(id))
		var color: Color = UI.PINK
		if game.flag("awaken_" + id):
			level = "覚醒"
			color = UI.GOLD
		elif game.flag("deep_" + id) or int(game.bond(id)) >= 45:
			level = "共鳴"
			color = UI.MINT
		var level_row: HBoxContainer = UI.hbox(6)
		level_row.add_child(UI.chip(level, color, 16, UI.INK if level == "覚醒" else Color.WHITE))
		level_row.add_child(UI.label("効果 %d%%" % roundi(sim.boost_scale(id) * 100.0), 16, UI.INK_SOFT))
		names.add_child(level_row)
		head.add_child(names)
		contents.add_child(head)
		var info: Dictionary = Chars.info(id)
		contents.add_child(UI.label(str(info.special), 20, UI.SKY_DEEP, true))
		var description: Label = UI.wrap_label(str(info.special_desc), 16, UI.INK_SOFT)
		description.max_lines_visible = 3
		contents.add_child(description)
		var margin: MarginContainer = UI.margin(contents, 10, 8, 10, 8)
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(margin)
		button.pressed.connect(_answer_modal.bind(id))
		grid.add_child(button)
	_modal_button("今回は指名しない", "skip", false)
	if _auto_play:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_answer_modal(candidates[0] if not candidates.is_empty() else "skip")
	var selected: String = await _await_modal()
	if not is_inside_tree():
		return
	_close_modal()
	if selected != "skip" and not selected.is_empty():
			var result: Dictionary = sim.call_clutch(selected)
			if not result.is_empty():
				if selected not in _participants:
					_participants.append(selected)
				await _show_cutin(result)
			if is_inside_tree():
				_add_log(str(result.log))

func _show_cutin(info: Dictionary) -> void:
	_modal_open = true
	_cutin_skip = false
	_cutin = Control.new()
	_cutin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cutin)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.12, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cutin.add_child(dim)
	var awakened: bool = str(info.level) == "awaken"
	var accent: Color = UI.GOLD if awakened else UI.SKY
	var stripe: PanelContainer = UI.panel(accent, 0, false)
	_place(stripe, _cutin, Rect2(-80, 280, 1440, 170))
	stripe.rotation = -0.08
	var sprite: TextureRect = TextureRect.new()
	sprite.texture = UI.tex(Chars.sprite_path(str(info.id), "determined"))
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(sprite, _cutin, Rect2(-400, 100, 520, 700))
	var name_label: Label = UI.label(Chars.display_name(str(info.id)) + ("　覚醒！" if awakened else "　ここ一番！"), 32, Color.WHITE, true)
	name_label.add_theme_color_override("font_outline_color", UI.INK)
	name_label.add_theme_constant_override("outline_size", 3)
	_place(name_label, _cutin, Rect2(560, 214, 680, 62))
	var special: Label = UI.wrap_label(str(info.special), 48, Color.WHITE)
	_place(special, _cutin, Rect2(560, 312, 680, 140))
	var hint: Label = UI.label("タップで試合に戻る", 18, Color.WHITE)
	_place(hint, _cutin, Rect2(880, 650, 320, 44))
	var flash: ColorRect = ColorRect.new()
	flash.color = Color(accent, 0.85 if awakened else 0.35)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin.add_child(flash)
	var tap: Button = Button.new()
	tap.flat = true
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func() -> void: _cutin_skip = true)
	_cutin.add_child(tap)
	host.sfx("cheer")
	var tween: Tween = _cutin.create_tween().set_parallel(true)
	tween.tween_property(sprite, "position", Vector2(120, 20), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(flash, "color:a", 0.0, 0.55)
	var elapsed: float = 0.0
	while is_inside_tree() and elapsed < 1.8 and not _cutin_skip and not _auto_play:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()
	if not is_inside_tree():
		return
	_cutin.queue_free()
	_cutin = null
	_modal_open = false

# ---------------------------------------------------------------- 結果・育成反映
func _apply_rewards() -> void:
	if _rewarded:
		return
	_rewarded = true
	var win: bool = sim.winner == 0
	for id: String in Chars.PLAYER_IDS:
		game.add_fatigue(id, 12.0 if id in _initial_ids else 5.0)
		var stats: Dictionary = sim.pstats[id]
		var targets: Array = [["kills", 6, "ATK"], ["blocks", 3, "BLK"], ["aces", 2, "SRV"], ["digs", 8, "REC"]]
		for item: Array in targets:
			if int(stats[str(item[0])]) >= int(item[1]):
				var key: String = str(item[2])
				game.gain_stat(id, key, 0.8)
				rewards.append("%sの%s +0.8" % [Chars.display_name(id), str(Chars.STAT_NAMES[key])])
	for id: String in _participants:
		game.gain_stat(id, "MEN", 0.6 if win else 0.3)
	rewards.append("出場部員のメンタル +%.1f" % (0.6 if win else 0.3))
	game.add_team(2.5 if win else 1.0)
	rewards.append("チームワーク +%.1f" % (2.5 if win else 1.0))
	var mvp: String = sim.mvp_id()
	game.add_bond(mvp, 2.0)
	rewards.append("MVP・%sとの絆 +2.0" % Chars.display_name(mvp))
	rewards.append("疲労：スタメン +12 / 控え +5")
	game.record_match(sim.result_summary())

func _build_result() -> void:
	phase = "RESULT"
	_apply_rewards()
	UI.clear(_body)
	var win: bool = sim.winner == 0
	host.sfx("win" if win else "lose")
	_header("試合結果")
	var title: VBoxContainer = _section(_body, Rect2(24, 88, 1232, 106), Color("fff2cb") if win else UI.INK)
	title.add_theme_constant_override("separation", 0)
	var banner: Label = UI.label("勝利！" if win else "敗北……", 36, UI.SKY_DEEP if win else Color.WHITE, true)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_child(banner)
	var sets: Label = UI.label("ハルソラ高校　%d - %d　%s" % [sim.sets[0], sim.sets[1], sim.opp_name], 18, UI.INK if win else Color.WHITE)
	sets.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_child(sets)
	var left: VBoxContainer = _section(_body, Rect2(24, 210, 750, 414))
	left.add_theme_constant_override("separation", 6)
	var history: String = ""
	for i: int in sim.set_history.size():
		var points: Array = sim.set_history[i]
		history += "第%dセット %d-%d　" % [i + 1, int(points[0]), int(points[1])]
	left.add_child(UI.label(history, 18, UI.SKY_DEEP))
	left.add_child(UI.label("部員別成績", 22, UI.INK, true))
	var table: GridContainer = GridContainer.new()
	table.columns = 6
	table.add_theme_constant_override("h_separation", 16)
	table.add_theme_constant_override("v_separation", 4)
	left.add_child(table)
	for text: String in ["名前", "決定", "ブロック", "エース", "レシーブ", "ミス"]:
		var label: Label = UI.label(text, 16, UI.SKY_DEEP, true)
		label.custom_minimum_size.x = 128 if text == "名前" else 88
		table.add_child(label)
	for id: String in Chars.PLAYER_IDS:
		var stats: Dictionary = sim.pstats[id]
		table.add_child(UI.label(Chars.display_name(id) + ("　MVP" if id == sim.mvp_id() else ""), 18, UI.PINK if id == sim.mvp_id() else UI.INK))
		for key: String in ["kills", "blocks", "aces", "digs", "errors"]:
			var label: Label = UI.label(str(stats[key]), 18, UI.INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			table.add_child(label)
	left.add_child(UI.label("決定＝スパイクによる得点", 16, UI.INK_SOFT))
	var ts: Array = sim.tstats
	left.add_child(UI.wrap_label("チーム　決定 %d・ブロック %d・エース %d　／　相手のミス %d\n相手　　決定 %d・ブロック %d・エース %d　／　自校のミス %d" % [int(ts[0].kills), int(ts[0].blocks), int(ts[0].aces), int(ts[1].errors), int(ts[1].kills), int(ts[1].blocks), int(ts[1].aces), int(ts[0].errors)], 16, UI.INK))
	var right: VBoxContainer = _section(_body, Rect2(790, 210, 466, 414))
	var mvp: String = sim.mvp_id()
	var star: HBoxContainer = UI.hbox(12)
	star.add_child(_square_face(mvp, 74, UI.GOLD))
	var text_box: VBoxContainer = UI.vbox(4)
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_child(UI.label("MVP　" + Chars.display_name(mvp), 24, UI.ORANGE, true))
	var p: Dictionary = sim.pstats[mvp]
	text_box.add_child(UI.wrap_label("スパイク%d本・ブロック%d本\nエース%d本・レシーブ%d本" % [int(p.kills), int(p.blocks), int(p.aces), int(p.digs)], 18))
	star.add_child(text_box)
	right.add_child(star)
	right.add_child(UI.label("この試合で得たもの", 22, UI.SKY_DEEP, true))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var reward_list: VBoxContainer = UI.vbox(6)
	reward_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(reward_list)
	for text: String in rewards:
		reward_list.add_child(UI.wrap_label(text, 19, UI.INK))
	var note: Label = UI.label("この一本が、次の力になる。", 22, Color.WHITE)
	_place(note, _body, Rect2(32, 650, 690, 46))
	var next: Button = UI.button("次へ　→", UI.PINK, 26, Vector2(0, 60))
	_place(next, _body, Rect2(790, 640, 466, 60))
	next.pressed.connect(_finish_result)

func _finish_result() -> void:
	if phase != "RESULT" or _emitted:
		return
	_emitted = true
	host.sfx("confirm")
	finished.emit({"win": sim.winner == 0, "summary": sim.result_summary(), "rewards": rewards.duplicate()})

func debug_auto_play() -> void:
	## ヘッドレス検証用。表示とモーダル生成も通し、各セットで指名も試す。
	_auto_play = true
	_speed = 4.0
	_paused = false
	if phase == "PREP":
		_start_match()
	elif phase == "RESULT":
		_finish_result()

class CourtView extends Control:
	## 自校(画面下)のポジション番号 → 位置。前列は左からP4,P3,P2、後列は左からP5,P6,P1。
	const OUR_POS: Dictionary = {4: Vector2(0.22, 0.64), 3: Vector2(0.50, 0.64), 2: Vector2(0.78, 0.64), 5: Vector2(0.22, 0.82), 6: Vector2(0.50, 0.82), 1: Vector2(0.78, 0.82)}
	## 相手(画面上)はネットを挟んで向かい合うため左右が逆になる。
	const OPP_POS: Dictionary = {4: Vector2(0.78, 0.36), 3: Vector2(0.50, 0.36), 2: Vector2(0.22, 0.36), 5: Vector2(0.78, 0.18), 6: Vector2(0.50, 0.18), 1: Vector2(0.22, 0.18)}
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func normalized(side: int, pos: int, serving: bool = false) -> Vector2:
		## serving=true のP1はエンドライン後方のサーブ位置に立つ。
		if serving and pos == 1:
			return Vector2(0.80, 0.955) if side == 0 else Vector2(0.20, 0.045)
		var table: Dictionary = OUR_POS if side == 0 else OPP_POS
		return table.get(pos, Vector2(0.5, 0.75 if side == 0 else 0.25))
	func _draw() -> void:
		draw_style_box(UI.box(Color("83c5e9"), 16, Color.TRANSPARENT, 0, false), Rect2(Vector2.ZERO, size))
		var floor_rect: Rect2 = Rect2(size * Vector2(0.10, 0.08), size * Vector2(0.80, 0.84))
		draw_rect(floor_rect, Color("dfb786"))
		for i: int in 18:
			var y: float = floor_rect.position.y + floor_rect.size.y * float(i) / 18.0
			draw_line(Vector2(floor_rect.position.x, y), Vector2(floor_rect.end.x, y), Color(0.63, 0.39, 0.19, 0.16), 1.0)
		draw_rect(floor_rect, Color.WHITE, false, 3.0)
		for fraction: float in [0.36, 0.64]:
			var y: float = size.y * fraction
			draw_line(Vector2(size.x * 0.10, y), Vector2(size.x * 0.90, y), Color.WHITE, 3.0)
		draw_line(Vector2(size.x * 0.07, size.y * 0.50 + 6), Vector2(size.x * 0.93, size.y * 0.50 + 6), Color(0.08, 0.14, 0.22, 0.35), 6.0)
		draw_line(Vector2(size.x * 0.07, size.y * 0.50), Vector2(size.x * 0.93, size.y * 0.50), UI.INK, 4.0)
		draw_line(Vector2(size.x * 0.07, size.y * 0.50 - 4), Vector2(size.x * 0.93, size.y * 0.50 - 4), Color.WHITE, 2.0)
		for x: float in [0.07, 0.93]:
			draw_circle(Vector2(size.x * x, size.y * 0.50), 7, UI.SKY_DEEP)
		var font: Font = ThemeDB.fallback_font
		for pos: int in OUR_POS:
			var p: Vector2 = OUR_POS[pos] * size
			draw_string(font, p + Vector2(-54, -26), "P%d" % pos, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.36, 0.22, 0.10, 0.45))

class BallView extends Control:
	func _draw() -> void:
		draw_circle(Vector2(13, 16), 11, Color(0.05, 0.10, 0.20, 0.26))
		draw_circle(Vector2(11, 11), 10, Color.WHITE)
		draw_arc(Vector2(11, 11), 8, 0.1, 2.8, 16, UI.SKY_DEEP, 3.0, true)
		draw_arc(Vector2(11, 11), 7, 3.1, 5.6, 16, UI.GOLD, 3.0, true)
