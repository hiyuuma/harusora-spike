extends Control
## 1年間の総決算。finished

const Chars = preload("res://scripts/data/chars.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const RankingScreen = preload("res://scripts/ui/ranking_screen.gd")

signal finished

const TITLES := {
	"champion": {"title": "春高 優勝！ 日本一", "sub": "全国の頂点に立った最高の一年。", "cg": "cg_victory", "col": Color("f4b942")},
	"final": {"title": "春高 準優勝", "sub": "あと一歩届かなかった、でも誇れる銀の景色。", "cg": "cg_defeat", "col": Color("7a8cf0")},
	"nat": {"title": "全国大会 出場", "sub": "最高の舞台で戦い抜いた、一年の記録。", "cg": "cg_huddle", "col": Color("3fb8af")},
	"pref": {"title": "県予選 敗退", "sub": "悔しさを胸に、物語はまだ続いていく。", "cg": "cg_graduation", "col": Color("ff6fa3")},
}
const RANK_COMMENT := {
	"S": "完璧な指導者。みんなが一生忘れない一年になった。",
	"A": "素晴らしい顧問でした。チームは確かに強く、絆は深く。",
	"B": "よく導いた一年。次の世代にも想いは受け継がれる。",
	"C": "手探りの一年。それでも確かに何かが残った。",
	"D": "道のりは遠かった。でも、また春は来る。",
}

var host: Node
var score: Dictionary
var _net_label: Label
var _retry: Button
var _overlay_open := false

func setup(h: Node, s: Dictionary) -> void:
	host = h
	score = s

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var G: Node = host.game
	var res: String = G.final_result()
	var t: Dictionary = TITLES[res]
	add_child(UI.make_bg("res://assets/cg/%s.webp" % str(t.cg), 0.42))
	host.music("ending")
	if res == "champion":
		host.sfx("win")
	var p := UI.panel(Color(1, 1, 1, 0.93), 26, true, Vector4(34, 22, 34, 22))
	p.position = Vector2(50, 28)
	p.size = Vector2(1180, 664)
	add_child(p)
	var v := UI.vbox(10)
	p.add_child(v)
	var head := UI.hbox(20)
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tl := UI.label(str(t.title), 52, t.col)
	tl.add_theme_constant_override("outline_size", 4)
	tl.add_theme_color_override("font_outline_color", Color.WHITE)
	tv.add_child(tl)
	tv.add_child(UI.label(str(t.sub), 22, UI.INK_SOFT))
	head.add_child(tv)
	var rk := PanelContainer.new()
	rk.add_theme_stylebox_override("panel", UI.box(Chars.rank_color(str(score.rank)).darkened(0.1), 26, Color.WHITE, 4, true, Vector4(30, 4, 30, 10)))
	var rv := UI.vbox(0)
	rv.add_child(UI.label("顧問ランク", 18, Color.WHITE))
	var rl := UI.label(str(score.rank), 84, Color.WHITE)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rl)
	rk.add_child(rv)
	head.add_child(rk)
	v.add_child(head)
	v.add_child(UI.wrap_label(str(RANK_COMMENT.get(str(score.rank), "")), 22, UI.INK))
	var cols := UI.hbox(24)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	# 採点内訳
	var sc := UI.vbox(6)
	sc.custom_minimum_size = Vector2(520, 0)
	cols.add_child(sc)
	sc.add_child(UI.label("採点の内訳", 22, UI.SKY_DEEP))
	var idx := 0
	for row: Array in score.rows:
		var r := PanelContainer.new()
		r.add_theme_stylebox_override("panel", UI.box(Color("eef6ff"), 12, Color(0, 0, 0, 0), 0, false, Vector4(14, 6, 14, 6)))
		var h := UI.hbox(10)
		h.add_child(UI.label(str(row[0]), 21, UI.INK))
		h.add_child(UI.spacer(0, 0, true))
		h.add_child(UI.label("%.1f点" % float(row[1]), 21, Color("e0457b")))
		r.add_child(h)
		sc.add_child(r)
		r.modulate.a = 0.0
		var tw := r.create_tween()
		tw.tween_interval(0.25 * float(idx))
		tw.tween_property(r, "modulate:a", 1.0, 0.3)
		idx += 1
	sc.add_child(UI.label("合計 %.1f 点" % float(score.score), 26, UI.INK))
	# 全国ランキング（ログイン中のみ自動送信）
	var net_row := UI.hbox(8)
	_net_label = UI.wrap_label("", 17, UI.INK_SOFT)
	net_row.add_child(_net_label)
	_retry = UI.flat_button("再送信", 16, Vector2(96, 34))
	_retry.visible = false
	_retry.pressed.connect(func() -> void:
		host.sfx("confirm")
		Online.submit_final_score(float(score.score)))
	net_row.add_child(_retry)
	sc.add_child(net_row)
	# 絆ランキング
	var br := UI.vbox(6)
	br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(br)
	br.add_child(UI.label("絆ランキング", 22, UI.SKY_DEEP))
	var ranking: Array = G.bond_ranking()
	for i in mini(5, ranking.size()):
		var e: Dictionary = ranking[i]
		var rr := PanelContainer.new()
		rr.add_theme_stylebox_override("panel", UI.box(Color("fff0f6") if i == 0 else Color("f5f8fc"), 12, Color(0, 0, 0, 0), 0, false, Vector4(12, 4, 12, 4)))
		var h2 := UI.hbox(10)
		h2.add_child(UI.label("%d位" % (i + 1), 20, UI.INK_SOFT))
		h2.add_child(UI.face(str(e.id), 44, Chars.color_of(str(e.id))))
		h2.add_child(UI.label(Chars.display_name(str(e.id)), 22, UI.INK))
		h2.add_child(UI.spacer(0, 0, true))
		var bm := UI.bond_meter(float(e.bond), 120, 10)
		bm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h2.add_child(bm)
		h2.add_child(UI.label("%d" % int(e.bond), 20, UI.INK))
		rr.add_child(h2)
		br.add_child(rr)
	var aw: Array = G.awakened_ids()
	if aw.size() > 0:
		var names: Array[String] = []
		for a: String in aw:
			names.append(Chars.display_name(a))
		br.add_child(UI.wrap_label("覚醒した仲間：%s" % "、".join(names), 19, Color("b07a00")))
	var foot := UI.hbox(14)
	var b_rank := UI.flat_button("全国ランキング", 24, Vector2(300, 62))
	b_rank.pressed.connect(_on_ranking)
	foot.add_child(b_rank)
	var btn := UI.button("タイトルへ戻る", UI.ORANGE, 28, Vector2(0, 62))
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(func() -> void:
		host.sfx("confirm")
		finished.emit())
	foot.add_child(btn)
	v.add_child(foot)
	Online.status_changed.connect(_refresh_net)
	Online.submission = {"state": "idle"}
	Online.submit_final_score(float(score.score))
	_refresh_net()

func _exit_tree() -> void:
	if Online.status_changed.is_connected(_refresh_net):
		Online.status_changed.disconnect(_refresh_net)

func _refresh_net() -> void:
	if _net_label == null or not is_instance_valid(_net_label):
		return
	var sub: Dictionary = Online.submission
	_retry.visible = false
	if not Online.is_available():
		_net_label.text = "オンライン機能は公開版で使えます。"
		return
	if not Online.is_logged_in():
		_net_label.text = "ログインして遊ぶと全国ランキングに参加できます。"
		return
	match str(sub.get("state", "idle")):
		"sending":
			_net_label.text = "ランキングに送信中…"
		"done":
			var rank := int(sub.get("rank", 0))
			_net_label.text = "ランキング送信済み %s（自己ベスト%d位）" % [Online.format_score(int(sub.get("score", 0))), rank] if rank > 0 else "ランキングに送信しました"
		"failed":
			_net_label.text = "送信失敗：%s" % str(sub.get("message", ""))
			_retry.visible = true
		_:
			_net_label.text = ""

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
