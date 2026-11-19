extends SceneTree
## 書き出した PCK で、本作の同梱物・除外物・起動を確認する。

var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	_check(str(ProjectSettings.get_setting("application/config/name")).begins_with("ハルソラ"), "exported identity")
	for path: String in [
		"res://config/story.json", "res://config/tuning.json", "res://localization/ja.json",
		"res://assets/fonts/NotoSansJP-VF.subset.woff2", "res://assets/icon.png",
		"res://assets/audio/title.mp3", "res://assets/audio/home.mp3", "res://assets/audio/match.mp3", "res://assets/audio/story.mp3",
		"res://assets/backgrounds/title_bg.webp", "res://assets/backgrounds/gym_day.webp",
		"res://assets/cg/cg_victory.webp", "res://assets/characters/hinata/hinata_smile.webp",
		"res://assets/characters/suzu/suzu_face.webp",
	]:
		_check(ResourceLoader.exists(path), "pack resource: " + path)
	_check(not ResourceLoader.exists("res://tools/bot_playthrough.gd"), "tools excluded")
	_check(not ResourceLoader.exists("res://tools/capture_screens.gd"), "capture tool excluded")
	_check(not FileAccess.file_exists("res://data_src/story_common_a.txt"), "story sources excluded")
	var story: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://config/story.json"))
	_check(story is Dictionary and (story as Dictionary).has("events"), "story json parses")
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "exported main scene")
	if packed != null:
		var main := packed.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame
		_check(main.get("current_screen") != null, "pack boots to a screen")
		main.queue_free()
		await process_frame
	if _failures.is_empty():
		print("[exported-pack] PASS: identity, resources, story data, exclusions, boot")
		quit(0)
	else:
		for failure: String in _failures:
			push_error("[exported-pack] " + failure)
		quit(1)

func _check(condition: bool, context: String) -> void:
	if not condition and context not in _failures:
		_failures.append(context)
