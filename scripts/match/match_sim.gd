extends RefCounted
## 6人制バレーボール(JVA競技規則に準拠)のラリー単位シミュレーション。UI非依存。
## 25点(24-24以降は2点差・上限なし)・3セットマッチ(2セット先取)・コート上は6人＋リベロの入れ替え。
## ローテーション(サイドアウトで時計回り)・前衛3/後衛3・バックアタック・交代6回/セット・タイムアウト2回/セット。
## 側: 0 = 自チーム(ハルソラ), 1 = 相手チーム。相手の選手スロットは "o1".."o6"(役割はROT_ORDER順)と "oL"(リベロ)。

const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")

const SET_POINTS := 25
const SETS_TO_WIN := 2
const DECIDER_SET := 3
const COURT_CHANGE_POINT := 13
const TIMEOUTS_PER_SET := 2
const SUBS_PER_SET := 6
## 25点制では実力差が結果に出やすいため、相手の基礎能力を全体に補正して難易度を合わせる(開発時のバランス調整値)
const OPP_SHIFT := -4.0
## P1,P2,...,P6 の初期配置(ローテ0)。P1=サーバー。S(P1)とOP(P4)、OH1(P2)とOH2(P5)、MB1(P3)とMB2(P6)が対角。
const ROT_ORDER: Array[String] = ["S", "OH1", "MB1", "OP", "OH2", "MB2"]
const ROLE := {"S": "S", "OH1": "OH", "OH2": "OH", "MB1": "MB", "MB2": "MB", "OP": "OP", "L": "L"}
const FRONT_POS: Array[int] = [2, 3, 4]
const BACK_POS: Array[int] = [1, 5, 6]
const PLAN_O := {
	"balanced": {"name": "バランス攻撃", "desc": "全員を均等に使う基本の攻め。", "icon": "○"},
	"ace": {"name": "エース集中", "desc": "最も攻撃力の高い選手に託す。ハマれば強いが読まれやすい。", "icon": "★"},
	"quick": {"name": "速攻・コンビ", "desc": "ミドルの速攻を軸に揺さぶる。トスの精度が鍵。", "icon": "◆"},
	"backrow": {"name": "バックアタック", "desc": "後衛からのバックアタックを多用。ブロックを外しやすい。", "icon": "▲"},
}
const PLAN_D := {
	"balanced": {"name": "バランス守備", "desc": "ブロックとレシーブを均等に。", "icon": "○"},
	"block": {"name": "ブロック重視", "desc": "ネット際で止めにいく。レシーブはやや手薄に。", "icon": "■"},
	"dig": {"name": "レシーブ重視", "desc": "後衛で拾って繋ぐ。ブロックはやや手薄に。", "icon": "◎"},
}
const PLAN_V := {
	"safe": {"name": "安定サーブ", "desc": "ミスを減らして確実に入れる。", "icon": "○"},
	"attack": {"name": "強打サーブ", "desc": "強く攻めてエースを狙う。ミスも増える。", "icon": "◆"},
	"target": {"name": "狙いサーブ", "desc": "弱いレシーバーを狙い、相手の攻撃を乱す。", "icon": "◎"},
}
## 覚醒/指名時の効果。A=攻撃, B=ブロック, D=守備 の加算。focus=その選手の攻撃を強化。
const BOOSTS := {
	"tsubasa": {"A": 10.0, "free_attack": true, "log": "つばさの「ゼロ距離トス」が全員の攻撃を研ぎ澄ます！"},
	"hinata": {"focus": "hinata", "focus_mult": 1.38, "A": 2.0, "log": "ひなたの「天駆けスパイク」がブロックの上を越える！"},
	"kotone": {"B": 32.0, "log": "ことねの「天蓋ブロック」が相手の前に立ちはだかる！"},
	"rei": {"focus": "rei", "focus_mult": 1.32, "pe_mult": 0.4, "log": "レイの「左腕の閃光」が走る！"},
	"maya": {"D": 32.0, "log": "まやの「不屈のレシーブ」がすべてを拾い上げる！"},
	"aoi": {"A": 9.0, "pe_mult": 0.4, "log": "あおいの「冷静沈着の時間差」が相手の読みを外す！"},
	"chihaya": {"focus": "chihaya", "focus_mult": 1.4, "pe_mult": 0.4, "A": 3.0, "log": "ちはやの「静寂のクイック」が音もなく決まる！"},
	"akari": {"serve_boost": true, "log": "あかりの「ひたむきサーブ」が相手コートを襲う！"},
	"suzu": {"A": 6.0, "B": 6.0, "D": 6.0, "reset": true, "log": "すずの的確な指示でチームが落ち着きを取り戻す！"},
}
## 作戦×相手スタイルの相性(攻撃/守備のレーティング加算)
const O_MATRIX := {
	"balanced": {"balanced": 1.0, "power": 1.0, "speed": 1.0, "serve": 1.0, "defense": 1.0},
	"ace": {"balanced": 1.0, "power": -3.0, "speed": 3.0, "serve": 2.0, "defense": -3.0},
	"quick": {"balanced": 0.0, "power": 3.0, "speed": -3.0, "serve": -2.0, "defense": 3.0},
	"backrow": {"balanced": 0.0, "power": 1.0, "speed": 2.0, "serve": 4.0, "defense": 2.0},
}
const D_MATRIX := {
	"balanced": {"balanced": 1.0, "power": 1.0, "speed": 1.0, "serve": 1.0, "defense": 1.0},
	"block": {"balanced": 0.0, "power": -1.0, "speed": -3.0, "serve": 2.0, "defense": 4.0},
	"dig": {"balanced": 0.0, "power": 4.0, "speed": 2.0, "serve": 3.0, "defense": -2.0},
}
## 相手チームの役割ごとの能力補正(チーム全体の能力を役割に割り振る)
const OPP_ROLE_MOD := {
	"S": {"SET": 9.0, "ATK": -9.0, "BLK": -3.0, "REC": -2.0, "SRV": 0.0},
	"OH": {"ATK": 2.0, "REC": 5.0, "BLK": -1.0, "SRV": 0.0, "SET": -6.0},
	"MB": {"ATK": 1.0, "BLK": 7.0, "REC": -9.0, "SRV": 0.0, "SET": -8.0},
	"OP": {"ATK": 6.0, "BLK": 1.0, "REC": -10.0, "SRV": 2.0, "SET": -6.0},
	"L": {"REC": 14.0, "ATK": -30.0, "BLK": -30.0, "SRV": -30.0, "SET": 0.0},
}

var g: Node
var rng: RandomNumberGenerator
var tour_id := ""
var round_def: Dictionary = {}
var opp_name := ""
var opp_style := "balanced"
var opp_stats: Dictionary = {}
var opp_mod: Dictionary = {}
var is_rival := false

var base_lineup: Dictionary = {}
var lineup: Dictionary = {}
var plan: Dictionary = {"o": "balanced", "d": "balanced", "v": "safe"}
var sets: Array[int] = [0, 0]
var set_no := 1
var score: Array[int] = [0, 0]
var serving := 0
var rot := 0
var opp_rot := 0
var mom: Array[int] = [0, 0]
var streak: Array[int] = [0, 0]
var timeouts := TIMEOUTS_PER_SET
var opp_timeouts := TIMEOUTS_PER_SET
var subs_left := SUBS_PER_SET
var boost: Dictionary = {}
var morale: Dictionary = {}
var clutch_used := false
var pstats: Dictionary = {}
var tstats: Array = []
var set_history: Array = []
var finished := false
var winner := -1
var rally_count := 0
var court_changed := false
var first_server := 0
var sub_info: Dictionary = {}
var pinch: Dictionary = {}
var _sub_entered: Array[String] = []
var _need_setbreak := false
var _to_offered := false
var _clutch_offered := false
var scout_bonus := 0.0
var opp_offset := 0.0
var form: Array[float] = [0.0, 0.0]
var match_form: Array[float] = [0.0, 0.0]
var opp_rot_bias: Array = []

func _init(game: Node, tournament_id: String, round_definition: Dictionary, rand: RandomNumberGenerator = null) -> void:
	g = game
	rng = rand if rand != null else RandomNumberGenerator.new()
	if rand == null:
		rng.randomize()
	tour_id = tournament_id
	round_def = round_definition
	opp_name = str(round_definition.opp)
	opp_style = str(round_definition.style)
	is_rival = bool(round_definition.get("rival", false))
	opp_offset = g.tune("gameplay.match.opponent_offset", 0.0) + OPP_SHIFT
	if OS.has_environment("OPP_SHIFT"):
		opp_offset = float(OS.get_environment("OPP_SHIFT"))
	opp_stats = Sched.opponent_stats(round_definition)
	for key: String in opp_stats:
		opp_stats[key] = clampf(float(opp_stats[key]) + opp_offset, 5.0, 99.0)
	base_lineup = (g.lineup as Dictionary).duplicate()
	lineup = base_lineup.duplicate()
	plan = (g.tactics as Dictionary).duplicate()
	scout_bonus = clampf(g.scout / 20.0, 0.0, 5.0)
	for id: String in Chars.PLAYER_IDS:
		pstats[id] = {"kills": 0, "blocks": 0, "aces": 0, "digs": 0, "errors": 0}
	tstats = [_new_tstat(), _new_tstat()]
	for slot: String in ["o1", "o2", "o3", "o4", "o5", "o6", "oL"]:
		var role: String = _role(slot)
		var mod: Dictionary = (OPP_ROLE_MOD[role] as Dictionary).duplicate()
		for key: String in mod:
			if role != "L":
				mod[key] = float(mod[key]) + rng.randfn(0.0, 2.2)
		opp_mod[slot] = mod
	for i in 6:
		opp_rot_bias.append({"A": rng.randfn(0.0, 1.5), "B": rng.randfn(0.0, 1.5), "D": rng.randfn(0.0, 1.3), "S": rng.randfn(0.0, 3.0)})
	match_form = [rng.randfn(0.0, 1.5), rng.randfn(0.0, 1.5)]
	first_server = rng.randi() % 2
	_begin_set()

func _new_tstat() -> Dictionary:
	return {"kills": 0, "blocks": 0, "aces": 0, "errors": 0, "points": 0}

func _begin_set() -> void:
	## セット開始時の初期化。ローテーションと交代の記録をリセットする。
	score = [0, 0]
	mom = [0, 0]
	streak = [0, 0]
	timeouts = TIMEOUTS_PER_SET
	opp_timeouts = TIMEOUTS_PER_SET
	subs_left = SUBS_PER_SET
	boost = {}
	morale = {}
	clutch_used = false
	_clutch_offered = false
	_to_offered = false
	sub_info = {}
	pinch = {}
	_sub_entered = []
	court_changed = false
	lineup = base_lineup.duplicate()
	rot = 0
	opp_rot = rng.randi() % 6
	if set_no == 1:
		serving = first_server
	elif set_no == 2:
		serving = 1 - first_server
	else:
		serving = rng.randi() % 2
	_roll_form()

func _roll_form() -> void:
	form = [match_form[0] + rng.randfn(0.0, 2.2), match_form[1] + rng.randfn(0.0, 2.2)]

# ---------------------------------------------------------------- 取得
func our_ids() -> Array[String]:
	var out: Array[String] = []
	for slot: String in g.SLOT_KEYS:
		out.append(str(lineup[slot]))
	return out

func _s(id: String, key: String) -> float:
	return float(g.stat(id, key)) * float(g.condition_factor(id))

func _role(slot: String) -> String:
	if slot.begins_with("o"):
		if slot == "oL":
			return "L"
		return str(ROLE[ROT_ORDER[clampi(int(slot.substr(1)) - 1, 0, 5)]])
	return str(ROLE.get(slot, "OH"))

func _id_of(side: int, slot: String) -> String:
	return str(lineup.get(slot, "")) if side == 0 else slot

func _st(side: int, slot: String, key: String) -> float:
	## 選手(スロット)の能力値。相手は全体能力＋役割補正。
	if side == 0:
		return _s(str(lineup[slot]), key)
	return clampf(float(opp_stats[key]) + float((opp_mod[slot] as Dictionary).get(key, 0.0)), 3.0, 99.0)

func _flag_level(id: String) -> String:
	if g.flag("awaken_" + id):
		return "awaken"
	if g.flag("deep_" + id) or g.bond(id) >= 45:
		return "deep"
	return "normal"

func boost_scale(id: String) -> float:
	match _flag_level(id):
		"awaken": return 1.0
		"deep": return 0.55
	return clampf(0.12 + float(g.bond(id)) / 220.0, 0.12, 0.35)

# ---------------------------------------------------------------- コート配置・ローテーション
func slot_at(side: int, pos: int) -> String:
	## ローテーション上のポジション(1..6)にいる選手スロット(リベロ交代前)。
	var idx: int = ((pos - 1) + (rot if side == 0 else opp_rot)) % 6
	return ROT_ORDER[idx] if side == 0 else "o%d" % (idx + 1)

func layout(side: int, for_serve: bool = false) -> Dictionary:
	## 実際にコートにいる6人の {スロット: ポジション}。後衛のミドルはリベロと交代する(サーブを打つP1のミドルを除く)。
	var out := {}
	var lib: String = "L" if side == 0 else "oL"
	for pos in range(1, 7):
		var slot: String = slot_at(side, pos)
		if _role(slot) == "MB" and pos in BACK_POS and not (for_serve and pos == 1):
			out[lib] = pos
		else:
			out[slot] = pos
	return out

func libero_replaces(side: int, for_serve: bool = false) -> String:
	## 現在リベロと交代しているミドルのスロット。いなければ空文字。
	var lay: Dictionary = layout(side, for_serve)
	var lib: String = "L" if side == 0 else "oL"
	if not lay.has(lib):
		return ""
	return slot_at(side, int(lay[lib]))

func is_front(side: int, slot: String) -> bool:
	return int(layout(side).get(slot, 0)) in FRONT_POS

func setter_front(side: int) -> bool:
	return int(layout(side)["S" if side == 0 else "o1"]) in FRONT_POS

func rotation_number(side: int) -> int:
	return (rot if side == 0 else opp_rot) + 1

func opp_rot_power(index: int) -> float:
	var b: Dictionary = opp_rot_bias[index]
	return float(b.A) + float(b.B) + float(b.D)

func opp_rot_is_weak() -> bool:
	## 相手の6つのローテーションのうち、弱い下位2つか。
	var mine: float = opp_rot_power(opp_rot)
	var lower := 0
	for i in 6:
		if opp_rot_power(i) < mine:
			lower += 1
	return lower < 2

func opp_rot_note() -> String:
	var text: String = "セッター前衛(攻撃2枚)" if setter_front(1) else "セッター後衛(前衛3枚攻撃)"
	if float(g.scout) >= 40.0 and opp_rot_is_weak():
		text += "　弱いローテ！"
	return text

func our_rot_note() -> String:
	return "セッター前衛(攻撃2枚＋後衛攻撃)" if setter_front(0) else "セッター後衛(前衛3枚攻撃)"

# ---------------------------------------------------------------- 戦力ビュー
func _extra(side: int) -> float:
	if side == 0:
		var mor: float = 0.0
		if not morale.is_empty():
			mor = float(morale.bonus)
		var pressure := 0.0
		if score[0] >= 20 and score[1] >= 20:
			var men := 0.0
			for slot: String in g.SLOT_KEYS:
				men += _s(str(lineup[slot]), "MEN")
			men /= float(g.SLOT_KEYS.size())
			pressure = (men - 50.0) * 0.08
		return float(mom[0]) * 1.2 + mor + scout_bonus + pressure + float(g.team) * 0.03 + form[0]
	var pressure1 := 0.0
	if score[0] >= 20 and score[1] >= 20:
		pressure1 = (float(opp_stats.MEN) - 50.0) * 0.08
	return float(mom[1]) * 1.2 + pressure1 + form[1]

func _boost_add(side: int, key: String) -> float:
	if side != 0 or boost.is_empty():
		return 0.0
	return float(boost.get(key, 0.0)) * float(boost.scale)

func _atk_bonus(side: int) -> float:
	var v: float = _extra(side) + _boost_add(side, "A")
	if side == 0:
		v += float((O_MATRIX[plan.o] as Dictionary).get(opp_style, 0.0))
	else:
		v += float((opp_rot_bias[opp_rot] as Dictionary).A)
	return v

func _block_val(side: int, lay: Dictionary) -> float:
	var wsum := 0.0
	var total := 0.0
	for slot: String in lay:
		if int(lay[slot]) not in FRONT_POS:
			continue
		var role: String = _role(slot)
		var w: float = float({"MB": 0.42, "OH": 0.30, "OP": 0.30, "S": 0.20}.get(role, 0.2))
		total += _st(side, slot, "BLK") * w
		wsum += w
	var v: float = total / maxf(wsum, 0.01)
	if side == 0:
		match str(plan.d):
			"block": v *= 1.12
			"dig": v *= 0.93
		v += float((D_MATRIX[plan.d] as Dictionary).get(opp_style, 0.0)) * 0.5
	else:
		v += float((opp_rot_bias[opp_rot] as Dictionary).B)
	return v + _extra(side) + _boost_add(side, "B")

func _dig_val(side: int, lay: Dictionary) -> float:
	var wsum := 0.0
	var total := 0.0
	var fsum := 0.0
	var fcount := 0
	for slot: String in lay:
		var role: String = _role(slot)
		if int(lay[slot]) in BACK_POS:
			var w: float = float({"L": 0.46, "OH": 0.30, "OP": 0.16, "S": 0.22, "MB": 0.16}.get(role, 0.2))
			total += _st(side, slot, "REC") * w
			wsum += w
		else:
			fsum += _st(side, slot, "REC")
			fcount += 1
	var v: float = total / maxf(wsum, 0.01)
	if fcount > 0:
		v = v * 0.88 + (fsum / float(fcount)) * 0.12
	if side == 0:
		match str(plan.d):
			"block": v *= 0.93
			"dig": v *= 1.12
		v += float((D_MATRIX[plan.d] as Dictionary).get(opp_style, 0.0)) * 0.5
	else:
		v += float((opp_rot_bias[opp_rot] as Dictionary).D)
		if opp_style == "defense" and str(plan.v) == "target":
			v -= 3.0
	return v + _extra(side) + _boost_add(side, "D")

func _recv_val(side: int) -> float:
	## サーブレシーブ(リベロ＋ウイング2人の3枚)。
	var slots: Array = ["L", "OH1", "OH2"] if side == 0 else ["oL", "o2", "o5"]
	var weights := [0.38, 0.31, 0.31]
	var v := 0.0
	for i in 3:
		v += _st(side, str(slots[i]), "REC") * float(weights[i])
	return v + _extra(side)

func _attackers(side: int, lay: Dictionary, out_of_system: bool) -> Array:
	## 攻撃に参加できる選手(前衛のウイング/ミドル/オポジット、後衛のバックアタッカー、前衛セッターのツー)。
	var setter_slot: String = "S" if side == 0 else "o1"
	var set_factor: float = clampf(0.8 + 0.2 * _st(side, setter_slot, "SET") / 60.0, 0.85, 1.15)
	var o_plan: String = str(plan.o) if side == 0 else "balanced"
	var list: Array = []
	for slot: String in lay:
		var role: String = _role(slot)
		if role == "L":
			continue
		var pos: int = int(lay[slot])
		var front: bool = pos in FRONT_POS
		var w := 1.0
		var kind := "wing"
		match role:
			"OH":
				w = 1.0 if front else 0.35
				kind = "wing" if front else ("pipe" if pos == 6 else "back")
			"OP":
				w = 1.05 if front else 0.62
				kind = "wing" if front else "back"
			"MB":
				w = 0.75
				kind = "quick"
			"S":
				if not front:
					continue
				w = 0.07
				kind = "dump"
		var a: float = _st(side, slot, "ATK") * set_factor
		if kind == "dump":
			a *= 0.82
		elif kind == "back" or kind == "pipe":
			a *= 0.94
		elif kind == "quick":
			if side == 0:
				a *= clampf(1.0 + (_st(0, "S", "SET") - 50.0) * 0.004, 0.9, 1.15)
			if out_of_system:
				a -= 4.0
				w *= 0.35
		if out_of_system and (kind == "wing" or kind == "back" or kind == "pipe"):
			w *= 1.15
		if side == 1:
			if opp_style == "power" and (role == "OH" or role == "OP"):
				w *= 1.3
			elif opp_style == "speed" and role == "MB":
				w *= 1.9
		list.append({"slot": slot, "id": _id_of(side, slot), "A": a, "w": w, "front": front, "kind": kind, "pos": pos})
	if side == 0:
		match o_plan:
			"quick":
				for a: Dictionary in list:
					if a.kind == "quick":
						a.w = float(a.w) * 2.4
					elif a.kind == "wing":
						a.w = float(a.w) * 0.85
			"backrow":
				for a: Dictionary in list:
					if a.kind == "back" or a.kind == "pipe":
						a.w = float(a.w) * 2.6
			"ace":
				var best: Dictionary = {}
				for a: Dictionary in list:
					if (a.kind == "wing" or a.kind == "back" or a.kind == "pipe") and (best.is_empty() or float(a.A) > float(best.A)):
						best = a
				for a: Dictionary in list:
					if a == best:
						a.w = float(a.w) * 3.0
		if boost.has("focus"):
			var total_w := 0.0
			for a: Dictionary in list:
				total_w += float(a.w)
			for a: Dictionary in list:
				if str(a.id) == str(boost.focus):
					a.w = maxf(float(a.w), total_w * 0.45)
					a.A = float(a.A) * (1.0 + (float(boost.focus_mult) - 1.0) * float(boost.scale))
	return list

# ---------------------------------------------------------------- 決定ポイント
func next_decision() -> Dictionary:
	if finished:
		return {}
	if _need_setbreak:
		_need_setbreak = false
		return {"kind": "setbreak"}
	if streak[1] < 4:
		_to_offered = false
	if streak[1] >= 4 and timeouts > 0 and not _to_offered:
		_to_offered = true
		return {"kind": "timeout"}
	if not clutch_used and not _clutch_offered and _is_clutch_time():
		_clutch_offered = true
		return {"kind": "clutch"}
	return {}

func _is_clutch_time() -> bool:
	var hi: int = maxi(score[0], score[1])
	var lo: int = mini(score[0], score[1])
	return hi >= 17 and hi - lo <= 5

func point_status() -> Dictionary:
	## 次の1点でセット/試合が決まる場面か。{kind: set_point|match_point|deuce|"", side}
	for s in 2:
		if score[s] >= SET_POINTS - 1 and score[s] - score[1 - s] >= 1:
			return {"kind": "match_point" if sets[s] + 1 >= SETS_TO_WIN else "set_point", "side": s}
	if score[0] >= SET_POINTS - 1 and score[0] == score[1]:
		return {"kind": "deuce", "side": -1}
	return {"kind": "", "side": -1}

func take_timeout(target_id: String) -> Dictionary:
	if timeouts <= 0:
		return {}
	timeouts -= 1
	streak[1] = 0
	mom[1] = 0
	mom[0] = maxi(mom[0], 1)
	var base: float = 2.0
	var info := {"target": target_id, "bonus": 0.0}
	var b: float = float(g.bond(target_id))
	base += b / 28.0
	if target_id == "suzu" and g.flag("awaken_suzu"):
		base += 3.0
	morale = {"bonus": base, "left": 12, "target": target_id}
	info.bonus = base
	return info

func set_plan(o: String, d: String, v: String) -> void:
	plan = {"o": o, "d": d, "v": v}
	g.tactics = plan.duplicate()

# ---------------------------------------------------------------- 選手交代(競技規則15.6)
func sub_reason(slot: String, new_id: String) -> String:
	## 交代できない理由。空文字なら交代可能。
	if finished:
		return "試合は終了しています。"
	if slot == "L":
		return "リベロは後衛のミドルと自動で入れ替わります。"
	if not lineup.has(slot):
		return "その枠はありません。"
	if subs_left <= 0:
		return "このセットの交代回数(6回)を使い切りました。"
	if g.is_injured(new_id):
		return "負傷中のため出場できません。"
	if new_id in our_ids():
		return "すでにコートにいます。"
	var info: Variant = sub_info.get(slot, null)
	if info == null:
		if new_id in _sub_entered:
			return "控えは1セットに1回しか出場できません。"
		for k: String in sub_info:
			if str((sub_info[k] as Dictionary).starter) == new_id:
				return "下がった先発は、元のポジションにしか戻れません。"
		return ""
	var rec: Dictionary = info
	if int(rec.stage) == 1:
		if new_id == str(rec.starter):
			return ""
		return "この枠は元の選手としか交代できません。"
	return "この枠は今セットの交代を終えています。"

func substitute(slot: String, new_id: String) -> bool:
	if sub_reason(slot, new_id) != "":
		return false
	var current: String = str(lineup[slot])
	var info: Variant = sub_info.get(slot, null)
	if info == null:
		sub_info[slot] = {"starter": current, "sub": new_id, "stage": 1}
		_sub_entered.append(new_id)
	else:
		(sub_info[slot] as Dictionary).stage = 2
	lineup[slot] = new_id
	subs_left -= 1
	return true

func _can_pinch(id: String) -> bool:
	var slot: String = slot_at(0, 1)
	if str(lineup[slot]) == id:
		return true
	return sub_reason(slot, id) == ""

func _end_pinch(r: Dictionary) -> void:
	if pinch.is_empty():
		return
	var slot: String = str(pinch.slot)
	var starter: String = str(pinch.starter)
	var sub_id: String = str(lineup[slot])
	pinch = {}
	if boost.has("serve_boost"):
		boost = {}
	if sub_id != starter and substitute(slot, starter):
		r.extra.append("%sがベンチへ。%sがコートに戻った。" % [Chars.display_name(sub_id), Chars.display_name(starter)])

func clutch_candidates() -> Array[String]:
	var out: Array[String] = []
	for slot: String in g.SLOT_KEYS:
		out.append(str(lineup[slot]))
	for id: String in g.bench_ids():
		if g.is_injured(id) or id in out:
			continue
		if id == "akari" and not _can_pinch(id):
			continue
		out.append(id)
	if "suzu" not in out:
		out.append("suzu")
	return out

func call_clutch(id: String) -> Dictionary:
	if clutch_used or not BOOSTS.has(id):
		return {}
	clutch_used = true
	var def: Dictionary = (BOOSTS[id] as Dictionary).duplicate(true)
	var level := _flag_level(id)
	def["scale"] = boost_scale(id)
	def["id"] = id
	def["left"] = 5
	def["level"] = level
	var log_text: String = str(def.get("log", ""))
	if bool(def.get("serve_boost", false)):
		var slot: String = slot_at(0, 1)
		if str(lineup[slot]) != id:
			var starter: String = str(lineup[slot])
			if substitute(slot, id):
				pinch = {"slot": slot, "starter": starter}
				log_text = "ピンチサーバー！ %s　%s" % [Chars.display_name(id), log_text]
		def["left"] = 4
	boost = def
	if bool(def.get("reset", false)):
		mom[0] = maxi(mom[0], 1)
		mom[1] = 0
		streak[1] = 0
	var name: String = str(Chars.info(id).special)
	return {"id": id, "special": name, "level": level, "scale": def.scale, "log": log_text}

# ---------------------------------------------------------------- ラリー
func _pick_weighted(items: Array, weights: Array) -> int:
	var total := 0.0
	for w: Variant in weights:
		total += maxf(0.0001, float(w))
	var r := rng.randf() * total
	var acc := 0.0
	for i in items.size():
		acc += maxf(0.0001, float(weights[i]))
		if r <= acc:
			return i
	return items.size() - 1

func _pick(arr: Array) -> String:
	return str(arr[rng.randi() % arr.size()])

func _opp_label(slot: String) -> String:
	match _role(slot):
		"OH": return "相手のレフト"
		"OP": return "相手のライト"
		"MB": return "相手のミドル"
		"S": return "相手のセッター"
	return "相手のリベロ"

func _pick_receiver(side: int) -> String:
	var slots: Array = ["L", "OH1", "OH2"] if side == 0 else ["oL", "o2", "o5"]
	var ws: Array = []
	for s: String in slots:
		ws.append(_st(side, s, "REC") * (1.25 if s == "L" or s == "oL" else 1.0))
	return str(slots[_pick_weighted(slots, ws)])

func _pick_blocker(side: int, lay: Dictionary) -> String:
	var slots: Array = []
	var ws: Array = []
	for slot: String in lay:
		if int(lay[slot]) in FRONT_POS:
			slots.append(slot)
			ws.append(_st(side, slot, "BLK") * (1.6 if _role(slot) == "MB" else 1.0))
	return str(slots[_pick_weighted(slots, ws)])

func _pick_digger(side: int, lay: Dictionary) -> String:
	var slots: Array = []
	var ws: Array = []
	for slot: String in lay:
		if int(lay[slot]) in BACK_POS:
			var role: String = _role(slot)
			var k: float = float({"L": 2.0, "OH": 1.1, "OP": 0.7, "S": 0.9, "MB": 0.8}.get(role, 1.0))
			slots.append(slot)
			ws.append(_st(side, slot, "REC") * k)
	return str(slots[_pick_weighted(slots, ws)])

func step_rally() -> Dictionary:
	var r := {"trace": [], "text": "", "kind": "", "winner": -1, "actor": "", "big": false, "chain": 0, "extra": [],
		"server_side": serving, "server_slot": "", "rotated": -1, "court_change": false, "swap_after_serve": false}
	var srv: int = serving
	var rcv: int = 1 - srv
	var server_slot: String = slot_at(srv, 1)
	var server_id: String = _id_of(srv, server_slot)
	r.server_slot = server_slot
	r.swap_after_serve = _role(server_slot) == "MB"
	# --- サーブ
	var srv_val: float = _st(srv, server_slot, "SRV")
	var rec_val: float = _recv_val(rcv)
	var ace_p: float
	var err_p: float
	if srv == 0:
		var is_boost_serve: bool = not boost.is_empty() and bool(boost.get("serve_boost", false)) and server_id == str(boost.id)
		if is_boost_serve:
			srv_val *= 1.0 + 0.5 * float(boost.scale)
		ace_p = 0.035 + (srv_val - rec_val) * 0.0022
		err_p = 0.075 - (_s(server_id, "MEN") - 50.0) * 0.0006
		match str(plan.v):
			"attack":
				ace_p += 0.035
				err_p += 0.045
			"safe":
				ace_p -= 0.02
				err_p -= 0.03
			"target":
				ace_p += 0.012
		if is_boost_serve:
			err_p = lerpf(err_p, 0.01, float(boost.scale))
			ace_p += 0.12 * float(boost.scale)
		r.actor = server_id
	else:
		srv_val *= rng.randf_range(0.94, 1.06)
		srv_val += float((opp_rot_bias[opp_rot] as Dictionary).S)
		ace_p = 0.035 + (srv_val - rec_val) * 0.0022
		err_p = 0.075 - (float(opp_stats.MEN) - 50.0) * 0.0006
		if opp_style == "serve":
			ace_p += 0.02
	ace_p = clampf(ace_p, 0.01, 0.17)
	err_p = clampf(err_p, 0.02, 0.2)
	r.trace.append({"t": "serve", "side": srv, "slot": server_slot})
	var roll: float = rng.randf()
	var winner := -1
	if roll < err_p:
		winner = rcv
		r.kind = "serve_error"
		tstats[srv].errors += 1
		if srv == 0:
			pstats[server_id].errors += 1
			r.text = _pick(["%sのサーブはネットにかかってしまった……", "%sのサーブはアウト！ 惜しい……", "%sのサーブが乱れた。サービスミス……"]) % Chars.display_name(server_id)
		else:
			r.text = _pick(["相手のサーブミス！ ラッキー！", "相手のサーブがネットイン！ こちらの得点！"])
		r.trace.append({"t": "net", "side": srv})
	elif roll < err_p + ace_p:
		winner = srv
		r.kind = "ace"
		r.big = true
		tstats[srv].aces += 1
		if srv == 0:
			pstats[server_id].aces += 1
			r.text = _pick(["%sのサーブが鋭く決まった！ サービスエース！", "%sのサーブがコートを撃ち抜く！ エース！", "%sのサーブ、誰も触れない！ サービスエース！"]) % Chars.display_name(server_id)
		else:
			r.text = _pick(["相手のサーブが決まった……サービスエースを奪われた。", "相手のサーブにレシーブが乱れ、そのまま失点……"])
		r.trace.append({"t": "ace", "side": rcv})
	else:
		var attacking: int = rcv
		var first := true
		var chain := 0
		var out_of_system := false
		var recv_slot: String = _pick_receiver(attacking)
		r.trace.append({"t": "recv", "side": attacking, "slot": recv_slot})
		var recv_bonus: float = clampf((rec_val - srv_val) * 0.12, -6.0, 6.0)
		if srv == 0 and str(plan.v) == "target":
			recv_bonus -= 2.5
		if recv_bonus < -2.5:
			out_of_system = true
		while chain < 7:
			var lay_a: Dictionary = layout(attacking, false)
			var lay_d: Dictionary = layout(1 - attacking, false)
			var atts: Array = _attackers(attacking, lay_a, out_of_system)
			var idx: int = _pick_weighted(atts, atts.map(func(x: Dictionary) -> float: return x.w))
			var att: Dictionary = atts[idx]
			var att_slot: String = str(att.slot)
			var att_id: String = str(att.id)
			var a_val: float = float(att.A) + _atk_bonus(attacking)
			var d_b: float = _block_val(1 - attacking, lay_d)
			var d_d: float = _dig_val(1 - attacking, lay_d)
			if att.kind == "back" or att.kind == "pipe":
				d_b *= 0.6
			elif att.kind == "quick":
				d_b *= 0.92
			if first:
				a_val += recv_bonus
			if out_of_system and not (attacking == 0 and bool(boost.get("free_attack", false))):
				a_val -= 3.0
			if opp_style == "speed" and first and srv == 0 and str(plan.v) == "attack" and attacking == 1:
				a_val -= 4.0
			var adv: float = a_val - (0.5 * d_b + 0.5 * d_d)
			var pk: float = clampf(0.45 + 0.0045 * adv, 0.15, 0.78)
			var pe: float = clampf(0.14 - 0.002 * adv, 0.05, 0.26)
			if attacking == 0 and boost.has("pe_mult"):
				pe *= 1.0 - (1.0 - float(boost.pe_mult)) * float(boost.scale)
			r.trace.append({"t": "set", "side": attacking, "slot": "S" if attacking == 0 else "o1"})
			r.trace.append({"t": "attack", "side": attacking, "slot": att_slot})
			var x: float = rng.randf()
			if x < pk:
				winner = attacking
				r.kind = "kill"
				r.actor = att_id if attacking == 0 else ""
				tstats[attacking].kills += 1
				if attacking == 0:
					pstats[att_id].kills += 1
					r.text = _kill_text(att_id, att_slot, att)
					r.big = true
				else:
					r.text = _opp_kill_text(att_slot, att)
				break
			elif x < pk + pe:
				winner = 1 - attacking
				if rng.randf() < 0.65 and att.kind != "dump":
					r.kind = "block"
					tstats[1 - attacking].blocks += 1
					var blocker: String = _pick_blocker(1 - attacking, lay_d)
					if attacking == 0:
						pstats[att_id].errors += 1
						r.text = _pick(["%sのスパイクは相手ブロックに止められた！", "%sの強打がシャットアウト！ 相手の壁が高い……", "%sの攻撃は相手のブロックに捕まった……"]) % Chars.display_name(att_id)
					else:
						var bid: String = str(lineup[blocker])
						pstats[bid].blocks += 1
						r.actor = bid
						r.big = true
						r.text = _pick(["%sのブロックが決まった！", "%sがシャットアウト！ 完璧なブロック！", "%sの壁が相手のスパイクを叩き落とした！"]) % Chars.display_name(bid)
					r.trace.append({"t": "block", "side": 1 - attacking, "slot": blocker})
				else:
					r.kind = "att_error"
					tstats[attacking].errors += 1
					if attacking == 0:
						pstats[att_id].errors += 1
						r.text = _pick(["%sのスパイクはアウトになってしまった……", "%sの打球がネットにかかった……", "%sのスパイクミス。次、切り替えよう！"]) % Chars.display_name(att_id)
					else:
						r.text = _pick(["相手のスパイクがアウト！ ラッキー！", "相手の攻撃がネットにかかった！ 助かった！"])
					r.trace.append({"t": "out", "side": attacking})
				break
			else:
				# 拾われて続く
				var defender: int = 1 - attacking
				chain += 1
				first = false
				out_of_system = true
				var dg_slot: String = _pick_digger(defender, lay_d)
				if defender == 0:
					var dg: String = str(lineup[dg_slot])
					pstats[dg].digs += 1
					r.extra.append(_pick(["%sがレシーブ！ ボールを繋ぐ！", "%sのファインプレー！ 拾った！", "%sが飛び込んで拾い上げた！"]) % Chars.display_name(dg))
					r.actor = dg
				else:
					r.extra.append(_pick(["相手に拾われた！ ラリーが続く！", "相手がレシーブ！ 粘られた！"]))
				r.trace.append({"t": "dig", "side": defender, "slot": dg_slot})
				attacking = defender
		if winner == -1:
			winner = attacking if rng.randf() < 0.5 else 1 - attacking
			r.kind = "kill"
			r.text = "長いラリーを制した！" if winner == 0 else "長いラリーを落としてしまった……"
		r.chain = chain
		if chain >= 3 and winner == 0:
			r.big = true
			r.text = "%d本続いたラリーを制した！ " % (chain + 1) + str(r.text)
	r.winner = winner
	_apply_point(winner, r)
	return r

func _kill_text(id: String, slot: String, att: Dictionary) -> String:
	var n := Chars.display_name(id)
	match str(att.kind):
		"pipe": return _pick(["%sのパイプ攻撃！ 後ろから決めた！", "%sが中央後方から打ち込む！ パイプ炸裂！"]) % n
		"back": return _pick(["後衛の%sがバックアタック！ 決まった！", "%sが後ろから踏み切って強打！ ブロックの外を抜いた！"]) % n
		"quick": return _pick(["%sのクイックが決まった！", "%sの速攻！ ブロックが間に合わない！", "%sが中央から鋭く打ち抜く！"]) % n
		"dump": return _pick(["セッター%sのツーアタック！ 意表を突いた！", "%sが前衛からツーで押し込んだ！"]) % n
	if slot == "OP":
		return _pick(["%sが右から強烈なスパイクを叩き込む！", "%sの一撃！ ライトから決まった！", "%sがブロックを弾き飛ばした！"]) % n
	return _pick(["%sのスパイクが決まった！", "%sが豪快に打ち抜く！", "%sのスパイク、ブロックの上を越えた！", "%sがコースを突いた！ ナイスキル！"]) % n

func _opp_kill_text(slot: String, att: Dictionary) -> String:
	var label: String = _opp_label(slot)
	if att.kind == "pipe" or att.kind == "back":
		label = "相手のバックアタック"
	elif att.kind == "dump":
		label = "相手のセッター"
	return _pick(["%sの強打が決まった……！", "%sに決められてしまった！", "%sのスパイクが突き刺さる……！"]) % label

func _apply_point(w: int, r: Dictionary) -> void:
	score[w] += 1
	tstats[w].points += 1
	rally_count += 1
	streak[w] += 1
	streak[1 - w] = 0
	if w == 0:
		mom[0] = mini(mom[0] + 1, 3)
		mom[1] = maxi(mom[1] - 1, -2) if mom[1] > 0 else 0
	else:
		mom[1] = mini(mom[1] + 1, 3)
		mom[0] = maxi(mom[0] - 1, 0)
	# サーブ権移動(サイドアウト)とローテーション
	if w != serving:
		serving = w
		if w == 0:
			rot = (rot + 1) % 6
			r.rotated = 0
		else:
			opp_rot = (opp_rot + 1) % 6
			r.rotated = 1
			_end_pinch(r)
	else:
		if w == 0 and not boost.is_empty() and bool(boost.get("serve_boost", false)):
			boost.left = int(boost.left) - 1
	if streak[w] in [3, 5, 7, 9]:
		r.extra.append("%sが%d連続得点！" % ["ハルソラ" if w == 0 else "相手", streak[w]])
	# 効果の持続
	if not boost.is_empty():
		if not bool(boost.get("serve_boost", false)):
			boost.left = int(boost.left) - 1
		if int(boost.left) <= 0:
			boost = {}
	if not morale.is_empty():
		morale.left = int(morale.left) - 1
		if int(morale.left) <= 0:
			morale = {}
	# 第3セットのコートチェンジ
	if set_no == DECIDER_SET and not court_changed and maxi(score[0], score[1]) >= COURT_CHANGE_POINT:
		court_changed = true
		r.court_change = true
	# 相手のタイムアウト（こちらの連続得点）
	if streak[0] >= 5 and opp_timeouts > 0 and rng.randf() < 0.6:
		opp_timeouts -= 1
		streak[0] = 0
		mom[0] = 0
		r.extra.append("相手がタイムアウトを取った。流れが切れた……")
	_check_set_end(r)

func _check_set_end(r: Dictionary) -> void:
	var hi: int = maxi(score[0], score[1])
	var lo: int = mini(score[0], score[1])
	if not (hi >= SET_POINTS and hi - lo >= 2):
		return
	var win: int = 0 if score[0] > score[1] else 1
	sets[win] += 1
	set_history.append([score[0], score[1]])
	r["set_end"] = {"winner": win, "score": [score[0], score[1]], "sets": [sets[0], sets[1]]}
	if sets[win] >= SETS_TO_WIN:
		finished = true
		winner = win
		return
	set_no += 1
	_begin_set()
	_need_setbreak = true

# ---------------------------------------------------------------- 結果
func player_points(id: String) -> float:
	var p: Dictionary = pstats[id]
	return float(p.kills) + float(p.blocks) * 1.2 + float(p.aces) * 1.3 + float(p.digs) * 0.25 - float(p.errors) * 0.3

func mvp_id() -> String:
	var best := ""
	var best_val := -999.0
	for id: String in Chars.PLAYER_IDS:
		var v: float = player_points(id)
		if v > best_val:
			best_val = v
			best = id
	return best

func result_summary() -> Dictionary:
	return {
		"tour": tour_id, "label": str(round_def.label), "opp": opp_name, "win": winner == 0,
		"sets": [sets[0], sets[1]], "set_scores": set_history.duplicate(true), "mvp": mvp_id(),
	}
