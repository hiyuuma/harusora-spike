extends Control
## 部員閲覧とオーダー編成。ゲーム状態の変更は編成操作に限定する。

const Chars = preload("res://scripts/data/chars.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const GameState = preload("res://autoload/game_state.gd")

## 第1ローテーションでのポジション番号表記
const SLOT_POS := {"S": "P1", "OH1": "P2", "MB1": "P3", "OP": "P4", "OH2": "P5", "MB2": "P6", "L": "LIB"}

signal finished

var _host: Node
var _game: GameState
var _mode: String = "roster"
var _tab: String = "roster"
var _member: String = "tsubasa"
var _selected: String = ""
var _closed: bool = false
var _team_delta: float = 0.0
var _notice: String = "カードを選び、交換する相手のカードを選んでください。"
var _body: Control
var _detail: PanelContainer
var _member_buttons: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _list_scroll: ScrollContainer


func setup(host: Node, mode: String = "roster") -> void:
	_host = host
	_game = host.get("game") as GameState
	_mode = "lineup" if mode == "lineup" else "roster"
	_tab = _mode


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	if _game == null:
		push_error("RosterScreen.setup() requires host.game before add_child().")
		return
	_repair_lineup()
	_build_shell()
	_show_tab(_tab, false)
	UI.fade_in(self, 0.18)


func _build_shell() -> void:
	var background: Control = UI.make_bg("res://assets/backgrounds/clubroom.webp", 0.48)
	add_child(background)
	var image: TextureRect = background.get_node("Tex") as TextureRect
	var shader: Shader = Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	vec2 d = vec2(0.0018, 0.0032);
	vec4 c = texture(TEXTURE, UV) * 0.4;
	c += texture(TEXTURE, UV + vec2(d.x, d.y)) * 0.15;
	c += texture(TEXTURE, UV + vec2(-d.x, d.y)) * 0.15;
	c += texture(TEXTURE, UV + vec2(d.x, -d.y)) * 0.15;
	c += texture(TEXTURE, UV - d) * 0.15;
	COLOR = c;
}
"""
	var blur_material: ShaderMaterial = ShaderMaterial.new()
	blur_material.shader = shader
	image.material = blur_material
	var header: PanelContainer = UI.panel(UI.PAPER, 18, true, Vector4(22, 8, 16, 8))
	_place(header, Vector2(24, 18), Vector2(1232, 70))
	add_child(header)
	var head: HBoxContainer = UI.hbox(12)
	header.add_child(head)
	var titles: VBoxContainer = UI.vbox(0)
	titles.add_child(UI.label("オーダー編成" if _mode == "lineup" else "部員データ・オーダー編成", 28, UI.INK, true))
	titles.add_child(UI.label("ハルソラ・スパイク  /  女子バレーボール部", 16, UI.INK_SOFT))
	head.add_child(titles)
	head.add_child(UI.spacer(0, 0, true))
	var back: Button = UI.flat_button("戻る", 20, Vector2(112, 48))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	head.add_child(back)
	if _mode == "roster":
		var tabs: HBoxContainer = UI.hbox(10)
		_place(tabs, Vector2(24, 100), Vector2(1232, 44))
		add_child(tabs)
		for key: String in ["roster", "lineup"]:
			var button: Button = UI.flat_button("部員データ" if key == "roster" else "オーダー編成", 20, Vector2(206, 44))
			button.pressed.connect(_show_tab.bind(key, true))
			tabs.add_child(button)
			_tab_buttons[key] = button
		tabs.add_child(UI.spacer(0, 0, true))
		var caption: Label = UI.label("知ることから、強さはつながる。", 18, Color.WHITE)
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tabs.add_child(caption)
	_body = Control.new()
	_body.set_anchors_preset(Control.PRESET_FULL_RECT)
	_body.offset_left = 24
	_body.offset_right = -24
	_body.offset_top = 156 if _mode == "roster" else 104
	_body.offset_bottom = -20
	add_child(_body)


func _show_tab(tab: String, sound: bool = true) -> void:
	if _closed or (_mode == "lineup" and tab != "lineup"):
		return
	_tab = tab
	_selected = ""
	if sound:
		_host.sfx("confirm")
	for key: String in _tab_buttons:
		var button: Button = _tab_buttons[key] as Button
		UI.style_button(button, UI.SKY_DEEP if key == _tab else Color("edf6ff"), Color.WHITE if key == _tab else UI.INK, 20)
	UI.clear(_body)
	_member_buttons.clear()
	_detail = null
	_list_scroll = null
	if _tab == "roster":
		_build_roster()
	else:
		_build_lineup()


func _build_roster() -> void:
	var columns: HBoxContainer = UI.hbox(16)
	columns.set_anchors_preset(Control.PRESET_FULL_RECT)
	_body.add_child(columns)
	var list_panel: PanelContainer = UI.panel(UI.PAPER, 18, true, Vector4(12, 12, 12, 12))
	list_panel.custom_minimum_size.x = 350
	columns.add_child(list_panel)
	var list: VBoxContainer = UI.vbox(10)
	list_panel.add_child(list)
	var list_head: HBoxContainer = UI.hbox(8)
	list_head.add_child(UI.label("部員一覧", 22, UI.SKY_DEEP, true))
	list_head.add_child(UI.spacer(0, 0, true))
	list_head.add_child(UI.chip("選手8人・支える仲間1人", UI.MINT, 16))
	list.add_child(list_head)
	_list_scroll = _scroll()
	list.add_child(_list_scroll)
	var entries: VBoxContainer = UI.vbox(8)
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(entries)
	for id: String in Chars.PLAYER_IDS:
		var button: Button = _member_card(id)
		entries.add_child(button)
		_member_buttons[id] = button
	entries.add_child(UI.label("チームを支える仲間", 18, UI.MINT))
	var manager: Button = _member_card("suzu")
	entries.add_child(manager)
	_member_buttons["suzu"] = manager
	_detail = UI.panel(UI.PAPER, 18, true, Vector4(18, 16, 18, 16))
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(_detail)
	_update_member_selection()
	_build_detail()


func _member_card(id: String) -> Button:
	var manager: bool = id == "suzu"
	var info: Dictionary = Chars.info(id)
	var button: Button = UI.flat_button("", 20, Vector2(0, 172 if manager else 112))
	_card_style(button, id == _member, Chars.color_of(id))
	button.pressed.connect(_select_member.bind(id))
	var content: VBoxContainer = UI.vbox(5)
	var upper: HBoxContainer = UI.hbox(8)
	upper.add_child(UI.face(id, 52, Chars.color_of(id)))
	var names: VBoxContainer = UI.vbox(2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row: HBoxContainer = UI.hbox(4)
	var member_name: Label = UI.label(str(info.name), 22, UI.INK, true)
	member_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(member_name)
	if not manager:
		var value: float = _game.overall(id)
		var rank: String = Chars.rank_letter(value)
		name_row.add_child(UI.label("%s %.1f" % [rank, value], 18, Chars.rank_color(rank)))
		if _game.is_injured(id):
			name_row.add_child(UI.chip("負傷", UI.PINK, 16))
	names.add_child(name_row)
	var title: Label = UI.label("%d年・%s" % [int(info.grade), str(info.title)], 16, UI.INK_SOFT)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(title)
	upper.add_child(names)
	content.add_child(upper)
	var meters: HBoxContainer = UI.hbox(6)
	if not manager:
		meters.add_child(UI.label("疲労 %d" % _game.fatigue(id), 16, _fatigue_color(id)))
		var fatigue_bar: UI.StatBar = UI.StatBar.new()
		fatigue_bar.value = float(_game.fatigue(id))
		fatigue_bar.color = _fatigue_color(id)
		fatigue_bar.custom_minimum_size = Vector2(40, 8)
		fatigue_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fatigue_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meters.add_child(fatigue_bar)
	meters.add_child(UI.label("絆 %d" % _game.bond(id), 16, UI.PINK))
	var bond_bar: Control = UI.bond_meter(float(_game.bond(id)), 54, 8)
	bond_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meters.add_child(bond_bar)
	content.add_child(meters)
	if manager:
		content.add_child(UI.wrap_label(str(info.blurb), 16, UI.INK_SOFT))
	_button_content(button, content, 10)
	return button


func _select_member(id: String) -> void:
	if _closed:
		return
	_member = id
	_host.sfx("confirm")
	_update_member_selection()
	_build_detail()


func _update_member_selection() -> void:
	for id: String in _member_buttons:
		_card_style(_member_buttons[id] as Button, id == _member, Chars.color_of(id))


func _build_detail() -> void:
	UI.clear(_detail)
	var info: Dictionary = Chars.info(_member)
	var manager: bool = _member == "suzu"
	var columns: HBoxContainer = UI.hbox(18)
	_detail.add_child(columns)
	var portrait_panel: PanelContainer = UI.panel(Chars.color_of(_member).lightened(0.82), 16, false, Vector4(8, 12, 8, 12))
	portrait_panel.custom_minimum_size.x = 224
	columns.add_child(portrait_panel)
	var portrait_column: VBoxContainer = UI.vbox(10)
	portrait_panel.add_child(portrait_column)
	var portrait_title: Label = UI.label("チームの支え" if manager else str(info.title), 18, Chars.color_of(_member))
	portrait_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_column.add_child(portrait_title)
	var expression: String = "normal"
	if _game.is_injured(_member) or _game.fatigue(_member) >= 70:
		expression = "worried"
	elif _game.bond(_member) >= 50:
		expression = "smile"
	var portrait: TextureRect = TextureRect.new()
	portrait.name = "MemberPortrait"
	portrait.texture = UI.tex(Chars.sprite_path(_member, expression))
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(204, 300)
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_column.add_child(portrait)
	if manager:
		portrait_column.add_child(UI.chip("マネージャー", UI.MINT, 18))
	else:
		var overall: float = _game.overall(_member)
		var rank: String = Chars.rank_letter(overall)
		var total: Label = UI.label("総合 %.1f  %s" % [overall, rank], 24, Chars.rank_color(rank), true)
		total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		portrait_column.add_child(total)
		var condition: String = "負傷中・休養が必要です" if _game.is_injured(_member) else ("疲労に注意しましょう" if _game.fatigue(_member) >= 70 else "今日も、一歩ずつ。")
		var condition_label: Label = UI.label(condition, 16, _fatigue_color(_member))
		condition_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		portrait_column.add_child(condition_label)
	var scroll: ScrollContainer = _scroll()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(scroll)
	var data: VBoxContainer = UI.vbox(8)
	data.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(data)
	data.add_child(UI.label(str(info.full), 28, UI.INK, true))
	data.add_child(UI.label(str(info.kana), 16, UI.INK_SOFT))
	var tags: HBoxContainer = UI.hbox(8)
	tags.add_child(UI.chip("%d年生" % int(info.grade), Chars.color_of(_member), 16))
	tags.add_child(UI.chip(str(Chars.POS_NAMES.get(str(info.pos), "")), UI.SKY_DEEP, 16))
	if not manager and _game.is_injured(_member):
		tags.add_child(UI.chip("負傷", UI.PINK, 16))
	data.add_child(tags)
	data.add_child(UI.wrap_label(str(info.blurb), 18, UI.INK_SOFT))
	if not manager:
		var ability_head: HBoxContainer = UI.hbox(6)
		ability_head.add_child(UI.label("能力データ", 20, UI.SKY_DEEP, true))
		ability_head.add_child(UI.spacer(0, 0, true))
		ability_head.add_child(UI.label("開始時からの成長", 16, UI.INK_SOFT))
		data.add_child(ability_head)
		var initial: Dictionary = _game.stat_start.get(_member, {})
		for key: String in Chars.STAT_KEYS:
			var value: float = _game.stat(_member, key)
			var delta: float = value - float(initial.get(key, value))
			var row: HBoxContainer = UI.stat_row(str(Chars.STAT_NAMES[key]), value, Chars.STAT_COLORS[key], 0.0) as HBoxContainer
			for child: Node in row.get_children():
				if child is Label:
					(child as Label).add_theme_font_size_override("font_size", 18)
			var change: Label = UI.label("%+.1f" % delta, 16, UI.PINK if delta > 0.0 else UI.INK_SOFT)
			change.custom_minimum_size.x = 54
			change.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(change)
			data.add_child(row)
		var fatigue_row: HBoxContainer = UI.hbox(12)
		fatigue_row.add_child(UI.label("疲労  %d / 100" % _game.fatigue(_member), 20, _fatigue_color(_member)))
		fatigue_row.add_child(UI.spacer(0, 0, true))
		fatigue_row.add_child(UI.label("コンディション %d%%" % int(round(_game.condition_factor(_member) * 100.0)), 16, UI.INK_SOFT))
		data.add_child(fatigue_row)
	var bond_value: int = _game.bond(_member)
	data.add_child(UI.label("絆  %d / 100" % bond_value, 20, UI.PINK, true))
	var bond_meter: Control = UI.bond_meter(float(bond_value), 200, 12)
	bond_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	data.add_child(bond_meter)
	data.add_child(UI.wrap_label("絆ランク：%s" % _bond_rank(bond_value), 18, UI.PINK))
	var special_panel: PanelContainer = UI.panel(Color("fff6df"), 12, false, Vector4(12, 10, 12, 10))
	var special_data: VBoxContainer = UI.vbox(6)
	special_panel.add_child(special_data)
	var special_title: HBoxContainer = UI.hbox(8)
	special_title.add_child(UI.label("特技  %s" % str(info.special), 20, UI.INK, true))
	if _game.flag("awaken_" + _member):
		special_title.add_child(UI.chip("覚醒", UI.GOLD, 16, UI.INK))
	if _game.flag("deep_" + _member):
		special_title.add_child(UI.chip("共鳴", UI.MINT, 16))
	special_data.add_child(special_title)
	special_data.add_child(UI.wrap_label(str(info.special_desc), 18, UI.INK_SOFT))
	if not _game.flag("awaken_" + _member) and not _game.flag("deep_" + _member):
		special_data.add_child(UI.wrap_label("絆50で目覚める力。個別イベントを進めよう。", 16, UI.ORANGE.darkened(0.25)))
	data.add_child(special_panel)
	data.add_child(UI.wrap_label(_event_hint(_member), 16, UI.SKY_DEEP))
	if manager:
		data.add_child(UI.wrap_label("選手の能力値は持ちません。絆を深め、ベンチからチームを支えます。", 18, UI.INK_SOFT))


func _event_hint(id: String) -> String:
	var event: Dictionary = _game.char_event_state(id)
	var reason: String = str(event.get("reason", ""))
	var index: int = int(event.get("index", 1))
	if reason == "done":
		return "個別イベント：すべての物語を見届けました。"
	if reason == "bond":
		return "次のイベント：絆%d以上で解放" % int(event.get("need", 0))
	if reason == "turn":
		var need: int = int(GameState.EVENT_MIN_BOND.get(index, 0))
		return "次のイベント：物語の進行を待とう（絆%d以上）" % need
	return "次のイベント：解放済み。交流で会いに行こう。"


func _build_lineup() -> void:
	var layout: VBoxContainer = UI.vbox(12)
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_body.add_child(layout)
	var summary: PanelContainer = UI.panel(UI.PAPER, 16, true, Vector4(18, 10, 18, 10))
	layout.add_child(summary)
	var summary_content: VBoxContainer = UI.vbox(4)
	summary.add_child(summary_content)
	var top: HBoxContainer = UI.hbox(12)
	summary_content.add_child(top)
	top.add_child(UI.label("チーム総合  %.1f" % _game.team_rating(), 26, UI.SKY_DEEP, true))
	top.add_child(UI.label("%+.1f" % _team_delta, 20, UI.MINT if _team_delta >= 0.0 else UI.PINK))
	top.add_child(UI.spacer(0, 0, true))
	var auto_button: Button = UI.button("おまかせ編成", UI.SKY, 20, Vector2(180, 46))
	auto_button.pressed.connect(_on_auto_pressed)
	top.add_child(auto_button)
	var restore_button: Button = UI.flat_button("初期配置に戻す", 20, Vector2(190, 46))
	restore_button.pressed.connect(_on_restore_pressed)
	top.add_child(restore_button)
	var instruction: String = "入れ替える相手を選んでください。同じカードで選択解除。" if _selected != "" else _notice
	var instruction_label: Label = UI.label(instruction, 18, UI.ORANGE.darkened(0.2) if _selected != "" else UI.INK_SOFT)
	instruction_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summary_content.add_child(instruction_label)
	var main: HBoxContainer = UI.hbox(14)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(main)
	var court: PanelContainer = UI.panel(Color("d3ede8"), 18, true, Vector4(16, 10, 16, 12))
	court.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	court.add_theme_stylebox_override("panel", UI.box(Color("d3ede8"), 18, Color.WHITE, 3, true, Vector4(16, 10, 16, 12)))
	main.add_child(court)
	var court_content: VBoxContainer = UI.vbox(6)
	court.add_child(court_content)
	var net: PanelContainer = UI.panel(UI.SKY_DEEP, 6, false, Vector4(0, 1, 0, 1))
	var net_label: Label = UI.label("ネット　（第1ローテーションの並び・サイドアウトごとに時計回りに交代）", 16, Color.WHITE)
	net_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	net.add_child(net_label)
	court_content.add_child(net)
	court_content.add_child(UI.label("前衛　P4・P3・P2", 16, UI.SKY_DEEP))
	_add_court_row(court_content, ["OP", "MB1", "OH1"])
	court_content.add_child(UI.label("後衛　P5・P6・P1（P1がサーブ）", 16, UI.SKY_DEEP))
	_add_court_row(court_content, ["OH2", "MB2", "S"])
	var bench: PanelContainer = UI.panel(UI.PAPER, 18, true, Vector4(12, 12, 12, 12))
	bench.custom_minimum_size.x = 256
	main.add_child(bench)
	var bench_content: VBoxContainer = UI.vbox(10)
	bench.add_child(bench_content)
	bench_content.add_child(UI.label("リベロ（コート外の7人目）", 20, UI.SKY_DEEP, true))
	bench_content.add_child(UI.wrap_label("後衛のミドルと自動で交代。サーブ・ブロックはできません。", 15, UI.INK_SOFT))
	bench_content.add_child(_lineup_card(str(_game.lineup["L"]), "L", "L"))
	bench_content.add_child(UI.label("ベンチ", 22, UI.SKY_DEEP, true))
	bench_content.add_child(UI.wrap_label("控えの選手も、カードを選んで交代できます。", 16, UI.INK_SOFT))
	var bench_scroll: ScrollContainer = _scroll()
	bench_content.add_child(bench_scroll)
	var bench_list: VBoxContainer = UI.vbox(8)
	bench_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench_scroll.add_child(bench_list)
	for id: String in _game.bench_ids():
		bench_list.add_child(_lineup_card(id, "", id))
	bench_list.add_child(UI.wrap_label("適性値は、ポジションと疲労を反映した値です。負傷中の選手は新たに出場させられません。", 16, UI.INK_SOFT))
	var injured_count: int = 0
	for slot: String in GameState.SLOT_KEYS:
		if _game.is_injured(str(_game.lineup[slot])):
			injured_count += 1
	if injured_count > 0:
		bench_list.add_child(UI.wrap_label("負傷中の先発が%d人います。健康な控えと交代してください。" % injured_count, 16, UI.PINK))


func _add_court_row(parent: VBoxContainer, slots: Array[String]) -> void:
	var row: HBoxContainer = UI.hbox(10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	for slot: String in slots:
		var card: Button = _lineup_card(str(_game.lineup[slot]), slot, slot)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)


func _lineup_card(id: String, slot: String, token: String) -> Button:
	var card: Button = UI.flat_button("", 20, Vector2(0, 164 if slot == "" else 152))
	_card_style(card, _selected == token, UI.GOLD)
	card.pressed.connect(_select_card.bind(token))
	var content: VBoxContainer = UI.vbox(1)
	var slot_label: Label = UI.label("控え / %s" % str(Chars.POS_NAMES[str(Chars.info(id).pos)]) if slot == "" else "%s  %s" % [str(SLOT_POS.get(slot, slot)), _slot_name(slot)], 16, UI.SKY_DEEP)
	slot_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(slot_label)
	var identity: HBoxContainer = UI.hbox(8)
	identity.add_child(UI.face(id, 44, Chars.color_of(id)))
	var names: VBoxContainer = UI.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UI.label(Chars.display_name(id), 20, UI.INK, true))
	var value: float = _score(slot, id) if slot != "" else _game.overall(id) * _game.condition_factor(id)
	var rank: String = Chars.rank_letter(value)
	names.add_child(UI.label("%s %.1f  %s" % ["適性" if slot != "" else "総合", value, rank], 18, Chars.rank_color(rank)))
	identity.add_child(names)
	content.add_child(identity)
	var condition: HBoxContainer = UI.hbox(6)
	condition.add_child(UI.label("疲労 %d" % _game.fatigue(id), 16, _fatigue_color(id)))
	if _game.is_injured(id):
		condition.add_child(UI.label("負傷", 16, UI.PINK))
	else:
		condition.add_child(UI.label("出場可", 16, UI.MINT.darkened(0.2)))
	content.add_child(condition)
	var preview: String = _swap_preview(token)
	var preview_label: Label = UI.label(preview if preview != "" else ("選択中" if _selected == token else "タップして選択"), 16, UI.ORANGE.darkened(0.25) if _selected != "" else UI.INK_SOFT)
	preview_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(preview_label)
	_button_content(card, content, 9)
	return card


func _select_card(token: String) -> void:
	if _closed or _token_id(token) == "":
		return
	if _selected == token:
		_selected = ""
		_host.sfx("cancel")
	elif _selected == "":
		_selected = token
		_host.sfx("confirm")
	else:
		var first: String = _selected
		if debug_swap(first, token):
			return
	_refresh_lineup()


## テスト用。スロット名または現在の控えのID（bench:IDも可）を渡す。
func debug_swap(a: String, b: String) -> bool:
	if _closed:
		return false
	var first: String = a.trim_prefix("bench:")
	var second: String = b.trim_prefix("bench:")
	var first_id: String = _token_id(first)
	var second_id: String = _token_id(second)
	if first == second or first_id == "" or second_id == "":
		return false
	var first_slot: bool = first in GameState.SLOT_KEYS
	var second_slot: bool = second in GameState.SLOT_KEYS
	if not first_slot and not second_slot:
		_host.toast("先発のカードを選んでから、控えと交換してください。", UI.ORANGE)
		return false
	if (first_slot and _game.is_injured(second_id)) or (second_slot and _game.is_injured(first_id)):
		_host.sfx("cancel")
		_host.toast("負傷中の選手はスタメンに入れられません。休養を優先しましょう。", UI.PINK)
		return false
	var proposal: Dictionary = _game.lineup.duplicate()
	if first_slot:
		proposal[first] = second_id
	if second_slot:
		proposal[second] = first_id
	var message: String = "%sと%sを入れ替えました。" % [Chars.display_name(first_id), Chars.display_name(second_id)]
	return _commit_lineup(proposal, message, false)


func _swap_preview(token: String) -> String:
	if _selected == "" or _selected == token:
		return ""
	var incoming: String = _token_id(_selected)
	var candidate: String = _token_id(token)
	if incoming == "" or candidate == "":
		return ""
	if token in GameState.SLOT_KEYS:
		if _game.is_injured(incoming):
			return "負傷中・交代できません"
		return "交換後の適性 %+.1f" % (_score(token, incoming) - _score(token, candidate))
	if _selected in GameState.SLOT_KEYS:
		if _game.is_injured(candidate):
			return "負傷中・交代できません"
		return "%sで %+.1f" % [_selected, _score(_selected, candidate) - _score(_selected, incoming)]
	return "先発のカードを選択"


func _token_id(token: String) -> String:
	var key: String = token.trim_prefix("bench:")
	if key in GameState.SLOT_KEYS:
		return str(_game.lineup.get(key, ""))
	if key in _game.bench_ids():
		return key
	return ""


func _on_auto_pressed() -> void:
	auto_lineup()


func _on_restore_pressed() -> void:
	restore_lineup()


## 8人・7枠の部分集合DP。全順列と同じ最大値を、少ない計算量で求める。
func auto_lineup() -> bool:
	if _closed:
		return false
	var available: Array[String] = _healthy_ids()
	if available.size() < GameState.SLOT_KEYS.size():
		_warn_shortage()
		return false
	var proposal: Dictionary = _optimal_assignment(GameState.SLOT_KEYS, available)
	return _commit_lineup(proposal, "適性とコンディションを合わせて、おまかせ編成しました。")


func restore_lineup() -> bool:
	if _closed:
		return false
	var available: Array[String] = _healthy_ids()
	if available.size() < GameState.SLOT_KEYS.size():
		_warn_shortage()
		return false
	var proposal: Dictionary = {}
	var missing: Array[String] = []
	for slot: String in GameState.SLOT_KEYS:
		var id: String = str(GameState.DEFAULT_LINEUP[slot])
		if id in available:
			proposal[slot] = id
			available.erase(id)
		else:
			missing.append(slot)
	proposal.merge(_optimal_assignment(missing, available))
	return _commit_lineup(proposal, "初期配置に戻しました。負傷中の選手は健康な部員で補います。")


func _optimal_assignment(slots: Array[String], available: Array[String]) -> Dictionary:
	if slots.is_empty():
		return {}
	var scores: Dictionary = {0: 0.0}
	var paths: Dictionary = {0: []}
	for slot: String in slots:
		var next_scores: Dictionary = {}
		var next_paths: Dictionary = {}
		for mask: int in scores:
			for index: int in available.size():
				var bit: int = 1 << index
				if (mask & bit) != 0:
					continue
				var next_mask: int = mask | bit
				var value: float = float(scores[mask]) + _score(slot, available[index])
				if not next_scores.has(next_mask) or value > float(next_scores[next_mask]) + 0.00001:
					next_scores[next_mask] = value
					var path: Array = (paths[mask] as Array).duplicate()
					path.append(available[index])
					next_paths[next_mask] = path
		scores = next_scores
		paths = next_paths
	var best_mask: int = -1
	var best_score: float = -INF
	for mask: int in scores:
		if float(scores[mask]) > best_score:
			best_score = float(scores[mask])
			best_mask = mask
	if best_mask < 0:
		return {}
	var result: Dictionary = {}
	var best_path: Array = paths[best_mask]
	for index: int in slots.size():
		result[slots[index]] = str(best_path[index])
	return result


func _commit_lineup(proposal: Dictionary, message: String, reject_injured: bool = true) -> bool:
	var used: Array[String] = []
	for slot: String in GameState.SLOT_KEYS:
		var id: String = str(proposal.get(slot, ""))
		if id not in Chars.PLAYER_IDS or id in used:
			_host.toast("編成を変更できませんでした。重複や空欄を確認してください。", UI.PINK)
			return false
		# 手動交換では、交換と無関係の既存負傷者をそのまま表示できる。
		if reject_injured and _game.is_injured(id):
			return false
		used.append(id)
	var previous: float = _game.team_rating()
	_game.lineup = proposal.duplicate()
	_team_delta = _game.team_rating() - previous
	_notice = message
	_selected = ""
	_host.sfx("confirm")
	_host.toast(message, UI.MINT)
	_refresh_lineup()
	return true


func _refresh_lineup() -> void:
	if _tab != "lineup" or not is_instance_valid(_body):
		return
	UI.clear(_body)
	_build_lineup()


func _healthy_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in Chars.PLAYER_IDS:
		if not _game.is_injured(id):
			ids.append(id)
	return ids


func _warn_shortage() -> void:
	_host.sfx("cancel")
	_host.toast("出場できる部員がスタメン6人＋リベロの7人に足りません。編成は変更せず、負傷者の休養を待ちます。", UI.PINK)


## 不正な読込状態でも、全枠を異なる既存選手で埋めてから描画する。
## 健康な選手がスタメン6人＋リベロに満たない場合だけ、既存の負傷者を残す（自動投入はしない）。
func _repair_lineup() -> void:
	var repaired: Dictionary = {}
	var used: Array[String] = []
	var missing: Array[String] = []
	for slot: String in GameState.SLOT_KEYS:
		var id: String = str(_game.lineup.get(slot, ""))
		if id in Chars.PLAYER_IDS and id not in used:
			repaired[slot] = id
			used.append(id)
		else:
			missing.append(slot)
	for slot: String in missing:
		var best: String = ""
		var value: float = -INF
		for id: String in Chars.PLAYER_IDS:
			if id in used:
				continue
			var candidate: float = _score(slot, id) - (1000.0 if _game.is_injured(id) else 0.0)
			if candidate > value:
				value = candidate
				best = id
		repaired[slot] = best
		used.append(best)
	if _game.lineup != repaired:
		_game.lineup = repaired
		_host.toast("編成の重複・空欄を修正しました。", UI.ORANGE)


func close() -> void:
	if _closed:
		return
	_closed = true
	_repair_lineup()
	var changes: Array[String] = _game.fix_lineup()
	for message: String in changes:
		_host.toast(message, UI.ORANGE)
	if _healthy_ids().size() < GameState.SLOT_KEYS.size():
		_host.toast("出場できる部員がスタメン6人＋リベロに足りないため、交代しきれない負傷者がいます。", UI.PINK)
	_host.sfx("cancel")
	finished.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if _closed or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _selected != "":
			_selected = ""
			_host.sfx("cancel")
			_refresh_lineup()
		else:
			close()


func _score(slot: String, id: String) -> float:
	return _game.slot_rating(slot, id) * _game.condition_factor(id)


func _slot_name(slot: String) -> String:
	return str(GameState.SLOT_NAMES[slot]).replace("1", "1").replace("2", "2")


func _fatigue_color(id: String) -> Color:
	if _game.is_injured(id) or _game.fatigue(id) >= 70:
		return UI.PINK.darkened(0.15)
	if _game.fatigue(id) >= 40:
		return UI.ORANGE.darkened(0.2)
	return UI.MINT.darkened(0.2)


func _bond_rank(value: int) -> String:
	if value >= 75:
		return "かけがえのない存在"
	if value >= 50:
		return "親友"
	if value >= 30:
		return "信頼"
	if value >= 15:
		return "仲間"
	return "顔見知り"


func _scroll() -> ScrollContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	return scroll


func _card_style(button: Button, selected: bool, accent: Color) -> void:
	button.add_theme_stylebox_override("normal", UI.box(Color("fff9e7") if selected else Color("ffffff"), 12, accent if selected else Color("cbdfee"), 3 if selected else 1, false, Vector4(8, 8, 8, 8)))
	button.add_theme_stylebox_override("hover", UI.box(Color("eaf5ff"), 12, accent, 2, false, Vector4(8, 8, 8, 8)))
	button.add_theme_stylebox_override("pressed", UI.box(Color("dceeff"), 12, accent, 3, false, Vector4(8, 8, 8, 8)))
	button.add_theme_stylebox_override("focus", UI.box(Color(0, 0, 0, 0), 12, UI.SKY_DEEP, 2, false, Vector4(0, 0, 0, 0)))


func _button_content(button: Button, content: Control, padding: int) -> void:
	var margin: MarginContainer = UI.margin(content, padding, padding, padding, padding)
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ignore_mouse(margin)


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_ignore_mouse(child)


func _place(control: Control, position_value: Vector2, size_value: Vector2) -> void:
	control.position = position_value
	control.size = size_value
