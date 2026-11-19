extends RefCounted
## 部員のマスターデータ（静的）。
## stats: ATK=アタック REC=レシーブ SRV=サーブ BLK=ブロック SET=トス MEN=メンタル

const STAT_KEYS: Array[String] = ["ATK", "REC", "SRV", "BLK", "SET", "MEN"]
const STAT_NAMES := {
	"ATK": "アタック", "REC": "レシーブ", "SRV": "サーブ",
	"BLK": "ブロック", "SET": "トス", "MEN": "メンタル",
}
const STAT_COLORS := {
	"ATK": Color("ff7a59"), "REC": Color("3fb8af"), "SRV": Color("f4b942"),
	"BLK": Color("7a8cf0"), "SET": Color("5bbf6a"), "MEN": Color("e57bb3"),
}
const PLAYER_IDS: Array[String] = ["tsubasa", "hinata", "kotone", "rei", "maya", "aoi", "chihaya", "akari"]
const ALL_IDS: Array[String] = ["tsubasa", "hinata", "kotone", "rei", "maya", "aoi", "chihaya", "akari", "suzu"]
const POS_NAMES := {"S": "セッター", "OH": "ウイング", "MB": "ミドル", "OP": "オポジット", "L": "リベロ", "M": "マネージャー"}
## ポジション別の総合値の重み
const POS_WEIGHTS := {
	"S": {"SET": 0.40, "REC": 0.12, "SRV": 0.12, "MEN": 0.18, "BLK": 0.10, "ATK": 0.08},
	"OH": {"ATK": 0.32, "REC": 0.20, "SRV": 0.14, "BLK": 0.10, "MEN": 0.14, "SET": 0.10},
	"MB": {"BLK": 0.34, "ATK": 0.26, "SRV": 0.10, "REC": 0.06, "MEN": 0.14, "SET": 0.10},
	"OP": {"ATK": 0.42, "SRV": 0.14, "BLK": 0.14, "REC": 0.06, "MEN": 0.16, "SET": 0.08},
	"L": {"REC": 0.46, "MEN": 0.20, "SRV": 0.08, "SET": 0.12, "ATK": 0.04, "BLK": 0.10},
}

const DATA := {
	"tsubasa": {
		"name": "つばさ", "full": "白石 つばさ", "kana": "しらいし つばさ", "grade": 3, "pos": "S",
		"title": "主将・セッター", "color": Color("4f7fd9"),
		"stats": {"ATK": 34, "REC": 48, "SRV": 50, "BLK": 38, "SET": 66, "MEN": 62},
		"growth": {"ATK": 0.9, "REC": 1.0, "SRV": 1.0, "BLK": 0.9, "SET": 1.3, "MEN": 1.1},
		"blurb": "頼れる主将。責任感が強く、ひとりで背負い込みがち。",
		"special": "ゼロ距離トス",
		"special_desc": "どんな乱れたレシーブからでも最高のトスを上げ、チーム全体の攻撃力を高める。",
		"talk": ["今日の練習、みんな声が出ていましたね。", "先生、トスの間合い、見てもらえますか？", "最後の春高……絶対に、あきらめません。", "後輩たちに、いい景色を見せてあげたいんです。"],
	},
	"hinata": {
		"name": "ひなた", "full": "朝霧 ひなた", "kana": "あさぎり ひなた", "grade": 2, "pos": "OH",
		"title": "エース", "color": Color("ff9a3c"),
		"stats": {"ATK": 60, "REC": 44, "SRV": 48, "BLK": 38, "SET": 25, "MEN": 38},
		"growth": {"ATK": 1.25, "REC": 1.0, "SRV": 1.0, "BLK": 1.0, "SET": 0.9, "MEN": 1.1},
		"blurb": "元気いっぱいの負けず嫌い。ブロックに止められ、実は少し自信を失っている。",
		"special": "天駆けスパイク",
		"special_desc": "ブロックの上を越える高い打点の一撃。アタックが爆発的に伸びる。",
		"talk": ["先生！ 見ててください、今日こそ決めます！", "くぅ〜悔しい！ もう一本お願いします！", "レイには、ぜったい負けませんから！", "お腹すきました……先生、購買行きません？"],
	},
	"kotone": {
		"name": "ことね", "full": "七瀬 ことね", "kana": "ななせ ことね", "grade": 1, "pos": "MB",
		"title": "ミドルブロッカー", "color": Color("9a7be0"),
		"stats": {"ATK": 44, "REC": 28, "SRV": 28, "BLK": 62, "SET": 20, "MEN": 26},
		"growth": {"ATK": 1.1, "REC": 1.0, "SRV": 1.0, "BLK": 1.35, "SET": 1.0, "MEN": 1.25},
		"blurb": "182cmの内気な新入生。跳躍とリーチは天性の才能。",
		"special": "天蓋ブロック",
		"special_desc": "相手エースの一撃を叩き落とす壁。ブロックが極端に強化される。",
		"talk": ["あ、あの……せ、先生、今日もよろしくお願いします。", "背中、のばして……のばして……よしっ。", "ブロック、すこし楽しくなってきました。", "す、すみません……あ、いえ、ありがとうございます！"],
	},
	"rei": {
		"name": "レイ", "full": "鷹宮 レイ", "kana": "たかみや レイ", "grade": 2, "pos": "OP",
		"title": "オポジット", "color": Color("5aa7b8"),
		"stats": {"ATK": 66, "REC": 42, "SRV": 55, "BLK": 45, "SET": 36, "MEN": 46},
		"growth": {"ATK": 1.15, "REC": 1.0, "SRV": 1.1, "BLK": 1.0, "SET": 1.0, "MEN": 1.2},
		"blurb": "転校してきた元強豪クラブの左利き。技術は随一だが他人に期待しない。",
		"special": "左腕の閃光",
		"special_desc": "左腕から放つ最速のバックアタック。ブロックをほぼ無視して決める。",
		"talk": ["……別に。必要ない。", "朝霧には、負けない。", "……そう。先生が言うなら、やってみる。", "今日のトス、悪くなかった。……つばさ先輩に言っておいて。"],
	},
	"maya": {
		"name": "まや", "full": "小鳥遊 まや", "kana": "たかなし まや", "grade": 2, "pos": "L",
		"title": "リベロ", "color": Color("ff7fb0"),
		"stats": {"ATK": 18, "REC": 64, "SRV": 44, "BLK": 18, "SET": 40, "MEN": 56},
		"growth": {"ATK": 0.8, "REC": 1.3, "SRV": 1.0, "BLK": 0.8, "SET": 1.1, "MEN": 1.1},
		"blurb": "チームのムードメーカー。守備の要だが、自分の役割に密かに悩んでいる。",
		"special": "不屈のレシーブ",
		"special_desc": "どんな強打も拾い上げて繋ぐ。レシーブ力が跳ね上がる。",
		"talk": ["せんせー！ ひなたんがまた先生のこと探してたよ！", "えへへ、今日もボール拾いまくるのだ！", "ことねっち、背が高くてうらやましいなぁ。", "守備はね、みんなの心臓なんだよ！"],
	},
	"aoi": {
		"name": "あおい", "full": "柊 あおい", "kana": "ひいらぎ あおい", "grade": 3, "pos": "OH",
		"title": "ウイング", "color": Color("3f6fb5"),
		"stats": {"ATK": 50, "REC": 56, "SRV": 62, "BLK": 42, "SET": 30, "MEN": 60},
		"growth": {"ATK": 1.0, "REC": 1.05, "SRV": 1.25, "BLK": 1.0, "SET": 1.0, "MEN": 1.1},
		"blurb": "穏やかな姉御肌。堅実なプレーと、ここ一番のサーブが武器。",
		"special": "冷静沈着の時間差",
		"special_desc": "相手の読みを外す時間差攻撃。攻撃力が上がり、ブロックが外れる。",
		"talk": ["ふふ、先生、今日は顔色いいね。", "受験勉強とバレー、どっちも欲張るよ。", "後輩たちの成長、見てると嬉しいんだ。", "サーブの前の深呼吸、教えてあげよっか。"],
	},
	"chihaya": {
		"name": "ちはや", "full": "氷室 ちはや", "kana": "ひむろ ちはや", "grade": 3, "pos": "MB",
		"title": "ミドルブロッカー", "color": Color("c2384f"),
		"stats": {"ATK": 52, "REC": 38, "SRV": 40, "BLK": 58, "SET": 32, "MEN": 50},
		"growth": {"ATK": 1.05, "REC": 1.0, "SRV": 1.0, "BLK": 1.15, "SET": 1.15, "MEN": 1.0},
		"blurb": "ドライな皮肉屋。相手を分析する観察ノートの持ち主。",
		"special": "静寂のクイック",
		"special_desc": "音もなく決まる速攻。ミドルの攻撃が止められなくなる。",
		"talk": ["別に心配してないよ。……ただのデータ確認。", "…ふん。先生も、案外見る目あるね。", "このノート、勝手に見たら怒るから。", "うちの後輩、手がかかるけど……悪くないよ。"],
	},
	"akari": {
		"name": "あかり", "full": "一ノ瀬 あかり", "kana": "いちのせ あかり", "grade": 1, "pos": "OH",
		"title": "ウイング（初心者）", "color": Color("f2a23c"),
		"stats": {"ATK": 20, "REC": 16, "SRV": 24, "BLK": 18, "SET": 14, "MEN": 44},
		"growth": {"ATK": 1.5, "REC": 1.6, "SRV": 1.6, "BLK": 1.4, "SET": 1.4, "MEN": 1.2},
		"blurb": "春高中継に憧れて入部した完全な初心者。努力量なら誰にも負けない。",
		"special": "ひたむきサーブ",
		"special_desc": "練習の積み重ねが生む必中のサーブ。連続でサービスエースを狙える。",
		"talk": ["はいっ！ 先生、がんばります！", "えっと、えっと……サーブ、入りました！", "先輩たちみたいに、なれるでしょうか……？", "今日も自主練してから帰ります！"],
	},
	"suzu": {
		"name": "すず", "full": "夏目 すず", "kana": "なつめ すず", "grade": 2, "pos": "M",
		"title": "マネージャー", "color": Color("4fb38a"),
		"stats": {"ATK": 0, "REC": 0, "SRV": 0, "BLK": 0, "SET": 0, "MEN": 70},
		"growth": {},
		"blurb": "データ分析が得意なマネージャー。元選手で、今は指導者を志している。",
		"special": "ベンチの頭脳",
		"special_desc": "タイムアウトの質が上がり、チーム全員の気持ちを立て直す。",
		"talk": ["先生、今週の練習データをまとめておきました。", "相手の傾向は、数字に出ますから。", "私も、いつか誰かを支えられる人になりたいです。", "このスコアシート、ちょっと自信作なんです。"],
	},
	"sumire": {
		"name": "すみれ", "full": "神楽坂 すみれ", "kana": "かぐらざか すみれ", "grade": 3, "pos": "OH",
		"title": "鳳翔学園・主将", "color": Color("b8243c"),
		"stats": {"ATK": 90, "REC": 80, "SRV": 80, "BLK": 80, "SET": 80, "MEN": 90},
		"growth": {}, "blurb": "全国屈指の王者・鳳翔学園の主将。", "special": "", "special_desc": "", "talk": [],
	},
}

const SPEAKER_NAMES := {
	"narr": "", "you": "あなた", "principal": "校長", "announcer": "アナウンス", "all": "みんな", "unknown": "？？？",
}
const SPEAKER_COLORS := {
	"you": Color("4a5d7a"), "principal": Color("8a6f4d"), "announcer": Color("6b7280"), "all": Color("e08a3c"), "unknown": Color("6b7280"),
}

static func has(id: String) -> bool:
	return DATA.has(id)

static func info(id: String) -> Dictionary:
	return DATA.get(id, {})

static func display_name(id: String) -> String:
	if DATA.has(id):
		return str(DATA[id].name)
	return str(SPEAKER_NAMES.get(id, ""))

static func color_of(id: String) -> Color:
	if DATA.has(id):
		return DATA[id].color
	return SPEAKER_COLORS.get(id, Color("4a5d7a"))

static func face_path(id: String) -> String:
	return "res://assets/characters/%s/%s_face.webp" % [id, id]

static func sprite_path(id: String, expr: String) -> String:
	var e := expr
	if id == "sumire" and e not in ["normal", "determined"]:
		e = "normal"
	if e not in ["normal", "smile", "worried", "determined"]:
		e = "normal"
	return "res://assets/characters/%s/%s_%s.webp" % [id, id, e]

static func position_rating(pos: String, stats: Dictionary) -> float:
	var weights: Dictionary = POS_WEIGHTS.get(pos, POS_WEIGHTS["OH"])
	var total := 0.0
	for key: String in weights:
		total += float(weights[key]) * float(stats.get(key, 0))
	return total

static func rank_letter(value: float) -> String:
	if value >= 90.0: return "S"
	if value >= 80.0: return "A"
	if value >= 70.0: return "B"
	if value >= 60.0: return "C"
	if value >= 50.0: return "D"
	if value >= 40.0: return "E"
	if value >= 30.0: return "F"
	return "G"

static func rank_color(letter: String) -> Color:
	match letter:
		"S": return Color("ff5a7a")
		"A": return Color("ff8a3c")
		"B": return Color("f2b62c")
		"C": return Color("5bbf6a")
		"D": return Color("3fb8af")
		"E": return Color("4f9de0")
		_: return Color("8a94a6")
