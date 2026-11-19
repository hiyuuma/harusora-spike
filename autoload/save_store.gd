extends Node
## セーブデータ: 自動セーブ1 + 手動3スロット、到達エンディング・CGギャラリー記録。

const SAVE_PATH := "user://harusora_save.json"
const TEMP_PATH := "user://harusora_save.tmp"
const SAVE_VERSION := 1
const SLOT_IDS: Array[String] = ["auto", "1", "2", "3"]
const RANK_ORDER: Array[String] = ["", "D", "C", "B", "A", "S"]

## スロット保存・プロフィール更新を通知する（クラウド同期が購読）。
signal slot_written(slot_id: String)
signal profile_changed

var _data: Dictionary = {}

func _ready() -> void:
	_load()

func _default_data() -> Dictionary:
	return {"version": SAVE_VERSION, "tutorial_done": false, "slots": {}, "endings": {}, "cgs": {}, "best_rank": ""}

func _load() -> void:
	_data = _default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or int((parsed as Dictionary).get("version", 0)) != SAVE_VERSION:
		return
	var d: Dictionary = parsed
	_data.tutorial_done = bool(d.get("tutorial_done", false))
	if d.get("slots") is Dictionary:
		for sid: String in SLOT_IDS:
			if (d.slots as Dictionary).get(sid) is Dictionary:
				_data.slots[sid] = (d.slots as Dictionary)[sid]
	if d.get("endings") is Dictionary:
		_data.endings = (d.endings as Dictionary).duplicate()
	if d.get("cgs") is Dictionary:
		_data.cgs = (d.cgs as Dictionary).duplicate()
	_data.best_rank = str(d.get("best_rank", ""))

func save() -> bool:
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(_data))
	file.close()
	var temporary := ProjectSettings.globalize_path(TEMP_PATH)
	var destination := ProjectSettings.globalize_path(SAVE_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		if DirAccess.remove_absolute(destination) != OK:
			return false
	return DirAccess.rename_absolute(temporary, destination) == OK

func is_tutorial_done() -> bool:
	return bool(_data.get("tutorial_done", false))

func set_tutorial_done(done: bool = true) -> void:
	_data.tutorial_done = done
	if save():
		profile_changed.emit()

func write_slot(slot_id: String, game_dict: Dictionary, summary: Dictionary) -> bool:
	if slot_id not in SLOT_IDS:
		return false
	_data.slots[slot_id] = {"game": game_dict, "summary": summary, "saved_at": int(Time.get_unix_time_from_system())}
	var ok := save()
	if ok:
		slot_written.emit(slot_id)
	return ok

func read_slot(slot_id: String) -> Dictionary:
	var s: Variant = (_data.slots as Dictionary).get(slot_id)
	if s is Dictionary and (s as Dictionary).get("game") is Dictionary:
		return (s as Dictionary).duplicate(true)
	return {}

func slot_summary(slot_id: String) -> Dictionary:
	var s := read_slot(slot_id)
	if s.is_empty():
		return {}
	var summary: Dictionary = (s.get("summary", {}) as Dictionary).duplicate()
	summary["saved_at"] = int(s.get("saved_at", 0))
	return summary

func has_any_save() -> bool:
	for sid: String in SLOT_IDS:
		if not read_slot(sid).is_empty():
			return true
	return false

func latest_slot() -> String:
	var best := ""
	var best_t := -1
	for sid: String in SLOT_IDS:
		var s := read_slot(sid)
		if not s.is_empty() and int(s.get("saved_at", 0)) > best_t:
			best_t = int(s.get("saved_at", 0))
			best = sid
	return best

func record_ending(ending_id: String, rank: String) -> void:
	_data.endings[ending_id] = int((_data.endings as Dictionary).get(ending_id, 0)) + 1
	var order := ["", "D", "C", "B", "A", "S"]
	if order.find(rank) > order.find(str(_data.best_rank)):
		_data.best_rank = rank
	if save():
		profile_changed.emit()

func ending_count(ending_id: String) -> int:
	return int((_data.endings as Dictionary).get(ending_id, 0))

func best_rank() -> String:
	return str(_data.get("best_rank", ""))

func unlock_cg(cg_id: String) -> void:
	if not bool((_data.cgs as Dictionary).get(cg_id, false)):
		_data.cgs[cg_id] = true
		if save():
			profile_changed.emit()

func cg_unlocked(cg_id: String) -> bool:
	return bool((_data.cgs as Dictionary).get(cg_id, false))


# ---------------------------------------------------------------- クラウド同期用
## クラウドへ送るスロットの中身（game / summary / saved_at）。
func export_slot(slot_id: String) -> Dictionary:
	return read_slot(slot_id)

## クラウドから取り込む。saved_at をそのまま保持し、slot_written は発行しない（再アップロード防止）。
func import_slot(slot_id: String, d: Dictionary) -> bool:
	if slot_id not in SLOT_IDS or not d.get("game") is Dictionary:
		return false
	var summary: Variant = d.get("summary", {})
	_data.slots[slot_id] = {"game": d.game, "summary": summary if summary is Dictionary else {}, "saved_at": int(d.get("saved_at", 0))}
	return save()

## エンディング・CG・最高ランクなど、端末をまたいで共有する記録。
func export_profile() -> Dictionary:
	return {
		"tutorial_done": bool(_data.get("tutorial_done", false)),
		"endings": (_data.endings as Dictionary).duplicate(),
		"cgs": (_data.cgs as Dictionary).duplicate(),
		"best_rank": str(_data.get("best_rank", "")),
	}

## 別端末の記録を和集合で取り込む（減らさない）。ローカルが変わったら true。
func merge_profile(p: Dictionary) -> bool:
	var changed := false
	if bool(p.get("tutorial_done", false)) and not bool(_data.get("tutorial_done", false)):
		_data.tutorial_done = true
		changed = true
	if p.get("endings") is Dictionary:
		for key: Variant in (p.endings as Dictionary).keys():
			var n := int((p.endings as Dictionary)[key])
			if n > 0 and n > int((_data.endings as Dictionary).get(str(key), 0)):
				_data.endings[str(key)] = n
				changed = true
	if p.get("cgs") is Dictionary:
		for key: Variant in (p.cgs as Dictionary).keys():
			if bool((p.cgs as Dictionary)[key]) and not bool((_data.cgs as Dictionary).get(str(key), false)):
				_data.cgs[str(key)] = true
				changed = true
	var remote_rank := str(p.get("best_rank", ""))
	if RANK_ORDER.find(remote_rank) > RANK_ORDER.find(str(_data.get("best_rank", ""))):
		_data.best_rank = remote_rank
		changed = true
	if changed:
		save()
	return changed
