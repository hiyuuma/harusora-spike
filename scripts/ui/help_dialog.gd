extends Control
## 遊び方（ページ送り）。

const UI = preload("res://scripts/ui/ui_kit.gd")

signal finished

const PAGES := [
	{"title": "ゲームの目的", "body": "あなたは女子バレーボール部の新任顧問。4月から翌年1月までの全29旬（上旬・中旬・下旬）で、部員9名を育て、絆を深めながら『春の高校バレー』全国優勝を目指します。\n\n途中にはインターハイ県予選・全国、春高県予選があります。結果はその後の物語にも影響します。"},
	{"title": "毎旬の流れ", "body": "1旬ごとに、次の2つを行います。\n\n1. 練習：9種類のメニューと強度（軽め・標準・ハード）を選びます。\n2. 放課後：部員との交流、個別指導、戦術研究、チーム親睦、ケアから1つ選びます。\n\n両方を終えると次の旬に進みます。ホーム画面では、いつでも部員データの確認やオーダー編成、セーブができます。"},
	{"title": "能力・疲労・絆", "body": "部員の能力はアタック・レシーブ・サーブ・ブロック・トス・メンタルの6つ。練習で伸びますが、疲労がたまると効果が落ち、限界を超えるとケガをします。休養日やケアも上手に使いましょう。\n\n絆は、会話や個別指導で深まります。絆が高くなると個別イベントが起き、特別な力『覚醒』が目覚めることもあります。ホーム画面で名前の横に『！』が出ているときは、イベントが起きる合図です。"},
	{"title": "試合のしかた", "body": "試合前に、コートに立つ6人（セッター・ウイング2・ミドル2・オポジット）とリベロ1人、そして作戦（攻撃・守備・サーブ）を決めます。相手の特徴は『戦術研究』を重ねるほど詳しく分かり、研究度が高いと『おすすめ作戦』も表示されます。\n\n試合中は自動でラリーが進み、ピンチではタイムアウトや『ここ一番』の指名が選べます。指名した部員との絆が深いほど、特別な力が強く発揮されます。"},
	{"title": "試合のルール（6人制）", "body": "・25点先取（24-24からは2点差がつくまで）の3セットマッチ。2セット先取で勝利。第3セットも25点で、13点でコートチェンジ。\n・サーブ権のあるチームが得点すれば同じ選手が連続サーブ。相手に得点されるとサーブ権が移り、時計回りに1つローテーション。\n・リベロは後衛のミドルと自動で交代。サーブ・ブロック・攻撃はできません。\n・タイムアウトは各セット2回、選手交代は各セット6回まで。控えは1セットに1回だけ出場でき、下がった先発は元の位置にだけ戻れます。"},
	{"title": "ヒント", "body": "・大会の前は疲労を残さないように。\n・全員に目を配って、バランス良く絆を育てよう。\n・相手の戦型に合う作戦が勝負を分ける。\n・会話中は画面タップで次へ。オートやスキップ、ログも使えます。\n・育成の記録は旬のはじめに自動保存されます。"},
]

var host: Node
var page := 0
var _title: Label
var _body: Label
var _dots: HBoxContainer
var _prev: Button
var _next: Button

func setup(h: Node) -> void:
	host = h

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.14, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := UI.panel(Color(1, 1, 1, 0.97), 24, true, Vector4(36, 26, 36, 26))
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -440
	p.offset_right = 440
	p.offset_top = -300
	p.offset_bottom = 300
	add_child(p)
	var v := UI.vbox(14)
	p.add_child(v)
	var head := UI.hbox(10)
	head.add_child(UI.label("遊び方", 30, UI.SKY_DEEP))
	head.add_child(UI.spacer(0, 0, true))
	var close := UI.flat_button("閉じる", 20, Vector2(110, 44))
	close.pressed.connect(func() -> void:
		host.sfx("cancel")
		finished.emit())
	head.add_child(close)
	v.add_child(head)
	_title = UI.label("", 34, UI.INK)
	v.add_child(_title)
	_body = UI.wrap_label("", 23, UI.INK)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_body)
	_dots = UI.hbox(8)
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_dots)
	var nav := UI.hbox(12)
	_prev = UI.flat_button("前へ", 22, Vector2(0, 52))
	_prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prev.pressed.connect(func() -> void: _go(-1))
	_next = UI.button("次へ", UI.SKY, 22, Vector2(0, 52))
	_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next.pressed.connect(func() -> void: _go(1))
	nav.add_child(_prev)
	nav.add_child(_next)
	v.add_child(nav)
	_refresh()

func _go(d: int) -> void:
	host.sfx("select")
	if page + d >= PAGES.size():
		finished.emit()
		return
	page = clampi(page + d, 0, PAGES.size() - 1)
	_refresh()

func _refresh() -> void:
	var pg: Dictionary = PAGES[page]
	_title.text = "%d / %d   %s" % [page + 1, PAGES.size(), str(pg.title)]
	_body.text = str(pg.body)
	_prev.disabled = page == 0
	_next.text = "はじめる" if page == PAGES.size() - 1 else "次へ"
	UI.clear(_dots)
	for i in PAGES.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(12, 12)
		d.color = UI.SKY if i == page else Color("c9d8ea")
		_dots.add_child(d)
