extends Node
## 1周分のゲーム状態と育成ルール。UIには依存しない。

const Chars = preload("res://scripts/data/chars.gd")
const Sched = preload("res://scripts/data/schedule.gd")

signal state_changed

const SLOT_KEYS: Array[String] = ["S", "OH1", "OH2", "MB1", "MB2", "OP", "L"]
const SLOT_POS := {"S": "S", "OH1": "OH", "OH2": "OH", "MB1": "MB", "MB2": "MB", "OP": "OP", "L": "L"}
const SLOT_NAMES := {"S": "セッター", "OH1": "ウイング1", "OH2": "ウイング2", "MB1": "ミドル1", "MB2": "ミドル2", "OP": "オポジット", "L": "リベロ"}
const DEFAULT_LINEUP := {"S": "tsubasa", "OH1": "hinata", "OH2": "aoi", "MB1": "kotone", "MB2": "chihaya", "OP": "rei", "L": "maya"}
const GROWTH_SCALE := 1.3
const COACH_GAIN := 5.0
const EVENT_MIN_TURN := {1: 1, 2: 6, 3: 15, 4: 21}
const EVENT_MIN_BOND := {1: 0, 2: 12, 3: 30, 4: 50}

var rng := RandomNumberGenerator.new()
var active := false
var turn := 0
var players: Dictionary = {}
var team := 15.0
var scout := 0.0
var flags: Dictionary = {}
var seen: Dictionary = {}
var lineup: Dictionary = {}
var tactics: Dictionary = {"o": "balanced", "d": "balanced", "v": "safe"}
var history: Array = []
var match_log: Array = []
var tour: Dictionary = {}
var phase := "turn_start"
var eliminated := false
var stat_start: Dictionary = {}
var mvp_count: Dictionary = {}
var toasts: Array[String] = []
var turn_done: Dictionary = {"train": false, "after": false}

func _ready() -> void:
	rng.randomize()

# ------------------------------------------------------------------ 開始/シリアライズ
func new_game(seed_value: int = 0) -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	active = true
	turn = 0
	team = 15.0
	scout = 0.0
	flags = {}
	seen = {}
	history = []
	match_log = []
	tour = {}
	phase = "turn_start"
	turn_done = {"train": false, "after": false}
	eliminated = false
	mvp_count = {}
	players = {}
	for id: String in Chars.PLAYER_IDS:
		var info: Dictionary = Chars.info(id)
		var stats := {}
		for key: String in Chars.STAT_KEYS:
			stats[key] = float(info.stats[key])
		players[id] = {"stats": stats, "fatigue": 10.0, "bond": 8.0, "injured": 0}
	players["suzu"] = {"stats": {"MEN": 70.0}, "fatigue": 0.0, "bond": 8.0, "injured": 0}
	lineup = DEFAULT_LINEUP.duplicate()
	tactics = {"o": "balanced", "d": "balanced", "v": "safe"}
	stat_start = snapshot_stats()
	if TuningStore != null:
		TuningStore.begin_run(false)
	state_changed.emit()

func snapshot_stats() -> Dictionary:
	var out := {}
	for id: String in Chars.PLAYER_IDS:
		out[id] = (players[id].stats as Dictionary).duplicate()
	return out

func to_dict() -> Dictionary:
	return {
		"v": 1, "turn": turn, "players": players, "team": team, "scout": scout, "flags": flags, "seen": seen,
		"lineup": lineup, "tactics": tactics, "history": history, "match_log": match_log, "tour": tour,
		"phase": phase, "turn_done": turn_done, "eliminated": eliminated, "stat_start": stat_start, "mvp": mvp_count,
	}

func from_dict(d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 1 or not d.get("players") is Dictionary:
		return false
	active = true
	turn = clampi(int(d.get("turn", 0)), 0, Sched.TOTAL_TURNS - 1)
	players = (d.players as Dictionary).duplicate(true)
	for id: String in Chars.ALL_IDS:
		if not players.has(id):
			return false
	team = float(d.get("team", 15.0))
	scout = float(d.get("scout", 0.0))
	flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	seen = (d.get("seen", {}) as Dictionary).duplicate(true)
	lineup = (d.get("lineup", DEFAULT_LINEUP) as Dictionary).duplicate(true)
	tactics = (d.get("tactics", {"o": "balanced", "d": "balanced", "v": "safe"}) as Dictionary).duplicate(true)
	history = (d.get("history", []) as Array).duplicate(true)
	match_log = (d.get("match_log", []) as Array).duplicate(true)
	tour = (d.get("tour", {}) as Dictionary).duplicate(true)
	phase = str(d.get("phase", "turn_start"))
	eliminated = bool(d.get("eliminated", false))
	turn_done = (d.get("turn_done", {"train": false, "after": false}) as Dictionary).duplicate()
	stat_start = (d.get("stat_start", {}) as Dictionary).duplicate(true)
	mvp_count = (d.get("mvp", {}) as Dictionary).duplicate(true)
	rng.randomize()
	if TuningStore != null:
		TuningStore.begin_run(false)
	state_changed.emit()
	return true

# ------------------------------------------------------------------ 取得系
func tune(id: String, fallback: float = 1.0) -> float:
	if TuningStore == null:
		return fallback
	return float(TuningStore.get_active_value(id, fallback))

func stat(id: String, key: String) -> float:
	return float((players[id].stats as Dictionary).get(key, 0.0))

func bond(id: String) -> int:
	return int(floor(float(players[id].bond)))

func fatigue(id: String) -> int:
	return int(round(float(players[id].fatigue)))

func is_injured(id: String) -> bool:
	return int(players[id].injured) > 0

func overall(id: String) -> float:
	if id == "suzu":
		return 0.0
	var pos: String = str(Chars.info(id).pos)
	return Chars.position_rating(pos, players[id].stats)

func condition_factor(id: String) -> float:
	var f: float = float(players[id].fatigue)
	var base: float = clampf(1.0 - maxf(0.0, f - 30.0) * 0.0032, 0.7, 1.0)
	if players[id].injured > 0:
		base *= 0.82
	return base

func flag(name: String) -> bool:
	return bool(flags.get(name, false))

func set_flag(name: String, value: bool = true) -> void:
	flags[name] = value

func slot_rating(slot: String, id: String) -> float:
	return Chars.position_rating(str(SLOT_POS[slot]), players[id].stats)

func lineup_ids() -> Array[String]:
	var out: Array[String] = []
	for slot: String in SLOT_KEYS:
		out.append(str(lineup.get(slot, "")))
	return out

func bench_ids() -> Array[String]:
	var on := lineup_ids()
	var out: Array[String] = []
	for id: String in Chars.PLAYER_IDS:
		if id not in on:
			out.append(id)
	return out

## 負傷者がスタメンにいる場合、控えと自動で入れ替える
func fix_lineup() -> Array[String]:
	var changes: Array[String] = []
	for slot: String in SLOT_KEYS:
		var id: String = str(lineup.get(slot, ""))
		if id == "" or is_injured(id):
			var best := ""
			var best_val := -1.0
			for cand: String in bench_ids():
				if is_injured(cand):
					continue
				var v: float = slot_rating(slot, cand)
				if v > best_val:
					best_val = v
					best = cand
			if best != "":
				if id != "":
					changes.append("%sが負傷のため、%sと交代しました。" % [Chars.display_name(id), Chars.display_name(best)])
				lineup[slot] = best
	return changes

func team_rating() -> float:
	var total := 0.0
	for slot: String in SLOT_KEYS:
		var id: String = str(lineup.get(slot, ""))
		if id != "":
			total += slot_rating(slot, id) * condition_factor(id)
	return total / float(SLOT_KEYS.size())

func clamp_stat(v: float) -> float:
	return clampf(v, 0.0, 99.0)

# ------------------------------------------------------------------ 育成
func gain_stat(id: String, key: String, amount: float, use_growth: bool = true) -> float:
	if not players.has(id) or not players[id].stats.has(key):
		return 0.0
	var cur: float = float(players[id].stats[key])
	var growth: float = 1.0
	if use_growth:
		growth = float((Chars.info(id).growth as Dictionary).get(key, 1.0))
	var cap: float = clampf((100.0 - cur) / 55.0, 0.35, 1.0) if amount > 0.0 else 1.0
	var delta: float = amount * growth * cap if amount > 0.0 else amount
	var nv: float = clamp_stat(cur + delta)
	players[id].stats[key] = nv
	return nv - cur

func add_bond(id: String, amount: float) -> void:
	if not players.has(id):
		return
	var mult: float = tune("gameplay.bond.gain_multiplier", 1.0) if amount > 0.0 else 1.0
	players[id].bond = clampf(float(players[id].bond) + amount * mult, 0.0, 100.0)

func add_fatigue(id: String, amount: float) -> void:
	if not players.has(id):
		return
	players[id].fatigue = clampf(float(players[id].fatigue) + amount, 0.0, 100.0)

func add_team(amount: float) -> void:
	team = clampf(team + amount, 0.0, 100.0)

func add_scout(amount: float) -> void:
	scout = clampf(scout + amount, 0.0, 100.0)

## 全体練習。結果をプレイヤー別に返す。
func do_training(menu_id: String, intensity_id: String) -> Dictionary:
	TuningStore.apply_boundary("NEXT_ACTION")
	var menu: Dictionary = Sched.menu_by_id(menu_id)
	var inten: Dictionary = Sched.intensity_by_id(intensity_id)
	var is_rest: bool = menu_id == "rest"
	var camp: bool = bool(Sched.turn_info(turn).get("camp", false))
	var gain_mult: float = tune("gameplay.training.gain_multiplier", 1.0)
	var fat_mult: float = tune("gameplay.training.fatigue_multiplier", 1.0)
	var result := {"menu": menu_id, "intensity": intensity_id, "players": {}, "team": 0.0, "camp": camp, "injuries": []}
	for id: String in Chars.PLAYER_IDS:
		var pr: Dictionary = {"gains": {}, "fatigue": 0.0, "injured": false}
		var injured: bool = is_injured(id)
		var cond: float = 1.0
		var f: float = float(players[id].fatigue)
		if f >= 70.0: cond = 0.7
		elif f >= 40.0: cond = 0.9
		if injured: cond = 0.25
		if camp: cond *= 1.35
		var team_bonus: float = 1.0 + team / 450.0
		for key: String in menu.gains:
			var base: float = float(menu.gains[key])
			var variance: float = rng.randf_range(0.88, 1.12)
			var amount: float = base * (1.0 if is_rest else float(inten.gain)) * cond * gain_mult * team_bonus * variance * GROWTH_SCALE
			var got: float = gain_stat(id, key, amount, true)
			if got > 0.001:
				pr.gains[key] = got
		var fat: float = float(menu.fatigue)
		if fat > 0.0:
			fat *= float(inten.fatigue) * fat_mult
			if camp: fat *= 1.2
		if injured and fat > 0.0:
			fat = 0.0
		var before: float = float(players[id].fatigue)
		add_fatigue(id, fat)
		pr.fatigue = float(players[id].fatigue) - before
		if not is_rest and not injured and float(players[id].fatigue) >= 85.0:
			var chance: float = 0.10 + (float(players[id].fatigue) - 85.0) * 0.01
			if intensity_id == "hard":
				chance += 0.06
			if rng.randf() < minf(chance, 0.35):
				players[id].injured = 2
				pr.injured = true
				result.injuries.append(id)
		result.players[id] = pr
	var tgain: float = float(menu.team) * float(inten.gain) * gain_mult if not is_rest else float(menu.team)
	add_team(tgain)
	result.team = tgain
	state_changed.emit()
	return result

## 個別指導：キーを指定して集中的に伸ばす
func do_coaching(id: String, key: String) -> Dictionary:
	TuningStore.apply_boundary("NEXT_ACTION")
	var gain_mult: float = tune("gameplay.training.gain_multiplier", 1.0)
	var cond: float = 0.4 if is_injured(id) else 1.0
	var got: float = gain_stat(id, key, COACH_GAIN * gain_mult * condition_factor(id) * cond * rng.randf_range(0.9, 1.15), true)
	var secondary := ""
	add_bond(id, 3.0)
	add_fatigue(id, 5.0 * tune("gameplay.training.fatigue_multiplier", 1.0) * (0.0 if is_injured(id) else 1.0))
	state_changed.emit()
	return {"id": id, "key": key, "gain": got, "bond": 3, "secondary": secondary}

func do_care(id: String) -> Dictionary:
	var before: float = float(players[id].fatigue)
	add_fatigue(id, -38.0)
	add_bond(id, 2.0)
	if is_injured(id):
		players[id].injured = maxi(0, int(players[id].injured) - 1)
	state_changed.emit()
	return {"id": id, "recovered": before - float(players[id].fatigue)}

func do_team_building() -> Dictionary:
	for id: String in Chars.PLAYER_IDS:
		add_fatigue(id, -6.0)
	add_team(3.0)
	state_changed.emit()
	return {"team": 3.0}

## 旬の終わりの処理（自然回復・絆の自然増・ケガの経過）
func end_turn() -> void:
	for id: String in Chars.ALL_IDS:
		add_fatigue(id, -7.0 * tune("player.recovery.multiplier", 1.0))
		add_bond(id, 0.8)
		if int(players[id].injured) > 0:
			players[id].injured = int(players[id].injured) - 1
	turn += 1
	phase = "turn_start"
	turn_done = {"train": false, "after": false}
	state_changed.emit()

# ------------------------------------------------------------------ イベント
func event_seen(id: String) -> bool:
	return bool(seen.get(id, false))

func char_event_state(id: String) -> Dictionary:
	## 次の個別イベント: {"event": id|"", "index": n, "reason": 条件不足の理由}
	var n := 1
	while n <= 4 and event_seen("%s_%d" % [id, n]):
		n += 1
	if n > 4:
		return {"event": "", "index": 5, "reason": "done"}
	if turn < int(EVENT_MIN_TURN[n]):
		return {"event": "", "index": n, "reason": "turn"}
	if bond(id) < int(EVENT_MIN_BOND[n]):
		return {"event": "", "index": n, "reason": "bond", "need": int(EVENT_MIN_BOND[n])}
	return {"event": "%s_%d" % [id, n], "index": n, "reason": ""}

func next_chat(id: String) -> String:
	for n in range(1, 4):
		var e := "chat_%s_%d" % [id, n]
		if not event_seen(e):
			return e
	return ""

func next_team_event() -> String:
	for n in range(1, 7):
		if not event_seen("team_%d" % n):
			return "team_%d" % n
	return ""

func next_study_event() -> String:
	for n in range(1, 5):
		if not event_seen("study_%d" % n):
			return "study_%d" % n
	return ""

func finish_event(eid: String) -> void:
	seen[eid] = true
	var parts := eid.rsplit("_", true, 1)
	if parts.size() == 2 and Chars.has(parts[0]) and parts[1].is_valid_int() and not eid.begins_with("chat_"):
		add_bond(parts[0], 5.0)
	state_changed.emit()

## 台本の効果命令を適用し、通知用の文を返す
func apply_effect(fx: Array) -> String:
	var kind: String = str(fx[0])
	match kind:
		"bond":
			var id: String = str(fx[1])
			var amount: int = int(fx[2])
			add_bond(id, float(amount))
			return "%sとの絆 %s%d" % [Chars.display_name(id), "+" if amount >= 0 else "", amount]
		"stat":
			var id2: String = str(fx[1])
			var key: String = str(fx[2])
			var amt: int = int(fx[3])
			if players.has(id2) and (players[id2].stats as Dictionary).has(key):
				var cur: float = float(players[id2].stats[key])
				players[id2].stats[key] = clamp_stat(cur + float(amt))
			return "%sの%s %s%d" % [Chars.display_name(id2), Chars.STAT_NAMES.get(key, key), "+" if amt >= 0 else "", amt]
		"team":
			add_team(float(int(fx[1])))
			return "チームワーク %s%d" % ["+" if int(fx[1]) >= 0 else "", int(fx[1])]
		"scout":
			add_scout(float(int(fx[1])))
			return "戦術研究度 %s%d" % ["+" if int(fx[1]) >= 0 else "", int(fx[1])]
		"fatigue":
			add_fatigue(str(fx[1]), float(int(fx[2])))
			return ""
		"flag":
			set_flag(str(fx[1]))
			if str(fx[1]).begins_with("awaken_"):
				return "%sが覚醒の力を手に入れた！" % Chars.display_name(str(fx[1]).substr(7))
			if str(fx[1]).begins_with("deep_"):
				return ""
			return ""
	return ""

func check_cond(c: Array) -> bool:
	match str(c[0]):
		"bond": return bond(str(c[1])) >= int(c[2])
		"team": return int(team) >= int(c[1])
		"stat": return int(stat(str(c[1]), str(c[2]))) >= int(c[3])
		"flag":
			var v: bool = flag(str(c[1]))
			return (not v) if bool(c[2]) else v
	return false

# ------------------------------------------------------------------ 大会・結果
func start_tournament(tid: String) -> void:
	tour = {"id": tid, "round": 0, "results": [], "alive": true}

func record_match(info: Dictionary) -> void:
	match_log.append(info)
	if not mvp_count.has(str(info.get("mvp", ""))):
		mvp_count[str(info.get("mvp", ""))] = 0
	mvp_count[str(info.get("mvp", ""))] = int(mvp_count[str(info.get("mvp", ""))]) + 1

## 最終結果: champion / final / nat / pref
func final_result() -> String:
	if flag("haru_champion"):
		return "champion"
	if flag("haru_final"):
		return "final"
	if flag("haru_nat_entered"):
		return "nat"
	return "pref"

func bond_ranking() -> Array:
	var rows: Array = []
	for id: String in Chars.ALL_IDS:
		rows.append({"id": id, "bond": bond(id)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.bond > b.bond)
	return rows

func awakened_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in Chars.ALL_IDS:
		if flag("awaken_" + id):
			out.append(id)
	return out

## 最終評価。{score, rank, rows:[[項目,点]...]}
func final_score() -> Dictionary:
	var rows: Array = []
	var total := 0.0
	var pts_table := {"champion": 60.0, "final": 40.0, "nat": 28.0, "pref": 14.0}
	var res_pts: float = float(pts_table.get(final_result(), 14.0))
	rows.append(["春高の結果", res_pts])
	total += res_pts
	var ih := 0.0
	if flag("ih_champion"):
		ih = 12.0
	elif flag("ih_nat_entered"):
		ih = 5.0
	elif flag("ih_pref_won"):
		ih = 3.0
	rows.append(["インターハイ", ih])
	total += ih
	var bsum := 0.0
	for id: String in Chars.ALL_IDS:
		bsum += float(bond(id))
	var bpts: float = bsum / float(Chars.ALL_IDS.size()) / 100.0 * 18.0
	rows.append(["部員との絆", bpts])
	total += bpts
	var growth := 0.0
	for id: String in Chars.PLAYER_IDS:
		var start: Dictionary = stat_start.get(id, {})
		for key: String in Chars.STAT_KEYS:
			growth += stat(id, key) - float(start.get(key, stat(id, key)))
	var gpts: float = clampf(growth / 300.0 * 10.0, 0.0, 10.0)
	rows.append(["チームの成長", gpts])
	total += gpts
	var apts: float = float(awakened_ids().size())
	rows.append(["覚醒した仲間", apts])
	total += apts
	var rank := "D"
	if total >= 88.0:
		rank = "S"
	elif total >= 72.0:
		rank = "A"
	elif total >= 56.0:
		rank = "B"
	elif total >= 40.0:
		rank = "C"
	return {"score": total, "rank": rank, "rows": rows}
