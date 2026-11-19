extends RefCounted
## 1年間の日程、練習メニュー、大会、対戦校の静的データ。

const PERIODS: Array[String] = ["上旬", "中旬", "下旬"]
const TOTAL_TURNS := 29
const FINAL_TURN := 28
## 各ターンに固定のストーリーイベント。tournament は大会ターン。
const TURNS := [
	{"month": 4, "p": 0, "event": "prologue"},
	{"month": 4, "p": 1, "event": "entrance"},
	{"month": 4, "p": 2},
	{"month": 5, "p": 0, "event": "gw_camp"},
	{"month": 5, "p": 1},
	{"month": 5, "p": 2},
	{"month": 6, "p": 0},
	{"month": 6, "p": 1},
	{"month": 6, "p": 2, "tournament": "ih_pref"},
	{"month": 7, "p": 0, "event": "exam"},
	{"month": 7, "p": 1},
	{"month": 7, "p": 2, "event": "summer_camp", "camp": true},
	{"month": 8, "p": 0, "tournament": "ih_nat"},
	{"month": 8, "p": 1},
	{"month": 8, "p": 2},
	{"month": 9, "p": 0},
	{"month": 9, "p": 1, "event": "autumn_3rd"},
	{"month": 9, "p": 2},
	{"month": 10, "p": 0},
	{"month": 10, "p": 1, "event": "culture_fest"},
	{"month": 10, "p": 2},
	{"month": 11, "p": 0},
	{"month": 11, "p": 1, "tournament": "haru_pref"},
	{"month": 11, "p": 2},
	{"month": 12, "p": 0},
	{"month": 12, "p": 1},
	{"month": 12, "p": 2, "event": "xmas"},
	{"month": 1, "p": 0, "event": "newyear"},
	{"month": 1, "p": 1, "tournament": "haru_nat"},
]

static func turn_info(turn: int) -> Dictionary:
	return TURNS[clampi(turn, 0, TURNS.size() - 1)]

static func turn_label(turn: int) -> String:
	var t: Dictionary = turn_info(turn)
	return "%d月%s" % [int(t.month), PERIODS[int(t.p)]]

## ゴール(春高全国)までの残りターン数
static func turns_left(turn: int) -> int:
	return maxi(0, FINAL_TURN - turn)

## 季節の背景キー
static func season_of(turn: int) -> String:
	var m: int = int(turn_info(turn).month)
	if m in [4, 5]: return "spring"
	if m in [6, 7, 8, 9]: return "summer"
	if m in [10, 11]: return "autumn"
	return "winter"

# ---------------------------------------------------------------- 練習メニュー
## gains: 能力値の基本上昇(標準強度)。fatigue: 標準強度の疲労。team: チームワーク。
const MENUS := [
	{"id": "serve", "name": "サーブ練習", "icon": "SRV", "color": Color("f4b942"),
	 "desc": "狙ったコースに打ち分ける反復練習。サーブが伸びる。",
	 "gains": {"SRV": 3.2, "MEN": 0.4}, "fatigue": 8, "team": 0.0},
	{"id": "receive", "name": "レシーブ練習", "icon": "REC", "color": Color("3fb8af"),
	 "desc": "回転レシーブと対人パス。レシーブが伸びる。",
	 "gains": {"REC": 3.2, "SET": 0.4}, "fatigue": 9, "team": 0.0},
	{"id": "spike", "name": "スパイク練習", "icon": "ATK", "color": Color("ff7a59"),
	 "desc": "助走から打点まで。アタックが伸びる。",
	 "gains": {"ATK": 3.2, "SET": 0.3}, "fatigue": 10, "team": 0.0},
	{"id": "block", "name": "ブロック練習", "icon": "BLK", "color": Color("7a8cf0"),
	 "desc": "ステップとリード・ブロックのタイミング合わせ。",
	 "gains": {"BLK": 3.2, "REC": 0.3}, "fatigue": 9, "team": 0.0},
	{"id": "combo", "name": "トス・コンビ練習", "icon": "SET", "color": Color("5bbf6a"),
	 "desc": "セッターとアタッカーの呼吸を合わせる。トスとチームワークが伸びる。",
	 "gains": {"SET": 2.6, "ATK": 0.8}, "fatigue": 8, "team": 1.2},
	{"id": "mental", "name": "メンタル・ミーティング", "icon": "MEN", "color": Color("e57bb3"),
	 "desc": "ビデオ視聴と話し合い。メンタルとチームワークが伸びる。疲労は少なめ。",
	 "gains": {"MEN": 3.0}, "fatigue": 2, "team": 1.8},
	{"id": "match", "name": "紅白戦", "icon": "ALL", "color": Color("ff6f61"),
	 "desc": "試合形式で総合力アップ。全能力が少しずつ伸びるが疲労が大きい。",
	 "gains": {"ATK": 1.1, "REC": 1.1, "SRV": 1.0, "BLK": 1.1, "SET": 1.0, "MEN": 1.2}, "fatigue": 15, "team": 1.5},
	{"id": "physical", "name": "フィジカル強化", "icon": "ALL", "color": Color("8c6bd1"),
	 "desc": "ジャンプ力と体幹を鍛える。攻撃・守備の土台が伸びる。",
	 "gains": {"ATK": 1.3, "BLK": 1.3, "REC": 1.3}, "fatigue": 11, "team": 0.0},
	{"id": "rest", "name": "休養日", "icon": "REST", "color": Color("6bb7e8"),
	 "desc": "ストレッチとオフ。全員の疲労を大きく回復する。",
	 "gains": {"MEN": 0.5}, "fatigue": -34, "team": 0.6},
]

const INTENSITIES := [
	{"id": "light", "name": "軽め", "gain": 0.65, "fatigue": 0.5, "desc": "疲労を抑えて堅実に"},
	{"id": "normal", "name": "標準", "gain": 1.0, "fatigue": 1.0, "desc": "バランスの良い強度"},
	{"id": "hard", "name": "ハード", "gain": 1.45, "fatigue": 1.8, "desc": "大きく伸びるが疲労も大きい"},
]

static func menu_by_id(id: String) -> Dictionary:
	for m: Dictionary in MENUS:
		if m.id == id:
			return m
	return {}

static func intensity_by_id(id: String) -> Dictionary:
	for m: Dictionary in INTENSITIES:
		if m.id == id:
			return m
	return INTENSITIES[1]

# ---------------------------------------------------------------- 大会
## style: balanced / power / speed / serve / defense
const STYLES := {
	"balanced": {"name": "オールラウンド型", "hint": "弱点の少ない総合力型。突出した作戦はなく、地力勝負になる。",
		"best_o": "", "best_d": "", "best_v": "target"},
	"power": {"name": "パワー型", "hint": "強打で押してくる。レシーブで拾い、速攻で返そう。",
		"best_o": "quick", "best_d": "dig", "best_v": "target"},
	"speed": {"name": "速攻型", "hint": "テンポの速い攻撃。強いサーブで崩し、ブロックより守備を固めよう。",
		"best_o": "ace", "best_d": "dig", "best_v": "attack"},
	"serve": {"name": "サーブ攻撃型", "hint": "強烈なサーブで崩してくる。レシーブを固め、バックアタックで返そう。",
		"best_o": "backrow", "best_d": "dig", "best_v": "safe"},
	"defense": {"name": "堅守型", "hint": "ブロックもレシーブも固い。速攻で揺さぶり、ブロックで対抗しよう。",
		"best_o": "quick", "best_d": "block", "best_v": "target"},
}

const TOURNAMENTS := {
	"ih_pref": {
		"name": "インターハイ県予選", "short": "IH県予選", "venue": "gym_day", "pre": "pre_ih_pref",
		"win": "post_ih_pref_win", "lose": "post_ih_pref_lose", "flag_win": "ih_pref_won", "sets": 3,
		"rounds": [
			{"label": "1回戦", "opp": "桜台高校", "r": 33, "style": "balanced", "note": "地元の公立校。基本に忠実だが粗さが残る。"},
			{"label": "準決勝", "opp": "南浜商業高校", "r": 39, "style": "speed", "note": "テンポの速い攻めが持ち味の商業高校。"},
			{"label": "決勝", "opp": "西城学園", "r": 46, "style": "power", "note": "県内の強豪。エースの強打は要注意。"},
		],
	},
	"ih_nat": {
		"name": "インターハイ全国大会", "short": "IH全国", "venue": "arena", "pre": "pre_ih_nat",
		"win": "post_ih_nat_champion", "lose": "post_ih_nat_out", "flag_win": "ih_champion", "sets": 3,
		"rounds": [
			{"label": "1回戦", "opp": "北斗学院", "r": 42, "style": "serve", "note": "北海道代表。強烈なサーブが武器。"},
			{"label": "2回戦", "opp": "湘南海風高校", "r": 48, "style": "defense", "note": "どんなボールも拾う堅守のチーム。"},
			{"label": "準々決勝", "opp": "洛陽女子", "r": 53, "style": "speed", "note": "全国常連。高速コンビネーション。"},
			{"label": "準決勝", "opp": "玄海館高校", "r": 59, "style": "power", "note": "パワフルな大型チーム。"},
			{"label": "決勝", "opp": "鳳翔学園", "r": 67, "style": "balanced", "note": "全国屈指の王者。主将・神楽坂すみれ擁する絶対王者。", "rival": true},
		],
	},
	"haru_pref": {
		"name": "春高バレー県予選", "short": "春高県予選", "venue": "gym_day", "pre": "pre_haru_pref",
		"win": "post_haru_pref_win", "lose": "post_haru_pref_lose", "flag_win": "haru_pref_won", "sets": 3,
		"rounds": [
			{"label": "準々決勝", "opp": "緑ヶ丘女子", "r": 45, "style": "defense", "note": "粘り強いレシーブが持ち味。"},
			{"label": "準決勝", "opp": "商大附属高校", "r": 51, "style": "serve", "note": "サーブで流れを作るチーム。"},
			{"label": "決勝", "opp": "聖ミカエル女学院", "r": 57, "style": "balanced", "note": "県の絶対女王。総合力が高い。"},
		],
	},
	"haru_nat": {
		"name": "春の高校バレー全国大会", "short": "春高全国", "venue": "arena", "pre": "pre_haru_nat",
		"win": "", "lose": "", "flag_win": "haru_champion", "sets": 3,
		"rounds": [
			{"label": "1回戦", "opp": "北陵学院", "r": 52, "style": "balanced", "note": "伝統校。穴のないバレーをしてくる。"},
			{"label": "2回戦", "opp": "瀬戸内学園", "r": 58, "style": "serve", "note": "ジャンプサーブの連打で崩しにくる。"},
			{"label": "準々決勝", "opp": "九州玄海館", "r": 63, "style": "power", "note": "高さとパワーの九州王者。"},
			{"label": "準決勝", "opp": "洛陽女子", "r": 69, "style": "speed", "note": "秋に力をつけた速攻の名門。"},
			{"label": "決勝", "opp": "鳳翔学園", "r": 75, "style": "balanced", "note": "宿敵・鳳翔学園。すみれが最後の舞台に立つ。", "rival": true},
		],
	},
}

static func tournament(id: String) -> Dictionary:
	return TOURNAMENTS.get(id, {})

## スタイル別の相手能力値補正
const STYLE_OFFSETS := {
	"balanced": {"ATK": 0, "REC": 0, "SRV": 0, "BLK": 0, "SET": 0, "MEN": 0},
	"power": {"ATK": 9, "REC": -6, "SRV": 0, "BLK": 3, "SET": -3, "MEN": 0},
	"speed": {"ATK": 3, "REC": 0, "SRV": 0, "BLK": -6, "SET": 9, "MEN": 0},
	"serve": {"ATK": -4, "REC": -2, "SRV": 12, "BLK": 0, "SET": 0, "MEN": 0},
	"defense": {"ATK": -8, "REC": 10, "SRV": 0, "BLK": 6, "SET": 0, "MEN": 2},
}

static func opponent_stats(round_def: Dictionary) -> Dictionary:
	var r: float = float(round_def.r)
	var off: Dictionary = STYLE_OFFSETS.get(str(round_def.style), STYLE_OFFSETS["balanced"])
	var out := {}
	for key: String in ["ATK", "REC", "SRV", "BLK", "SET", "MEN"]:
		out[key] = clampf(r + float(off[key]), 5.0, 99.0)
	return out

# ---------------------------------------------------------------- 放課後行動
const AFTER_ACTIONS := [
	{"id": "talk", "name": "部員と交流", "icon": "交", "color": Color("ff7fb0"),
	 "desc": "部員をひとり選んで話す。絆が深まり、特別なイベントが起きることも。"},
	{"id": "coach", "name": "個別指導", "icon": "指", "color": Color("ff9a3c"),
	 "desc": "部員をひとり選んで能力をマンツーマンで鍛える。絆も少し上がる。"},
	{"id": "study", "name": "戦術研究", "icon": "研", "color": Color("4f7fd9"),
	 "desc": "すず・ちはやと映像を分析。相手の情報精度（戦術研究度）が上がる。"},
	{"id": "team", "name": "チーム親睦", "icon": "和", "color": Color("5bbf6a"),
	 "desc": "みんなで過ごす。チームワークが上がり、全員の疲労が少し回復。"},
	{"id": "care", "name": "ケア・休養", "icon": "癒", "color": Color("6bb7e8"),
	 "desc": "部員をひとり選んで体のケア。その子の疲労を大きく回復する。"},
]

static func after_action_by_id(id: String) -> Dictionary:
	for a: Dictionary in AFTER_ACTIONS:
		if a.id == id:
			return a
	return {}

# ---------------------------------------------------------------- 背景
const BACKGROUND_FOR_MENU := {
	"serve": "gym_day", "receive": "gym_day", "spike": "gym_day", "block": "gym_day", "combo": "gym_day",
	"mental": "clubroom", "match": "gym_evening", "physical": "riverbank", "rest": "classroom",
}
