extends Node
## 日本語のみのカタログ。キー未定義の場合はキー文字列をそのまま返す。

signal locale_changed(locale: String)

const CATALOG_PATH := "res://localization/ja.json"

var _catalog: Dictionary = {}

func _ready() -> void:
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		push_error("I18n: missing catalog " + CATALOG_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		_catalog = parsed

func text(key: String, replacements: Dictionary = {}) -> String:
	var result := str(_catalog.get(key, key))
	for token: Variant in replacements:
		result = result.replace("{%s}" % str(token), str(replacements[token]))
	return result

func t(key: String, replacements: Dictionary = {}) -> String:
	return text(key, replacements)

func get_locale() -> String:
	return "ja"

func catalog_keys(_locale: String = "ja") -> Array:
	return _catalog.keys()
