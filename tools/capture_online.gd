extends SceneTree
## オンライン関連画面（ログイン状態別のタイトル／ランキング／ニックネーム／結果）を /tmp/oshots に保存する。
## 疑似サーバー（Online.debug_api）を使うので、ネット接続は不要。

var main: Control
var _step := 0
var _t := 0.0

func _fake(kind: String, proc: String, input: Variant) -> Dictionary:
	await process_frame
	match proc:
		"leaderboard.list":
			var names := ["はるかぜ監督", "ミモザ先生", "コーチK", "ななしの顧問", "春空マスター", "ブロック王", "リベロ命", "サーブの魔術師", "ゆきのコーチ", "あおぞら"]
			var entries: Array = []
			for i in names.size():
				entries.append({"rank": i + 1, "displayName": names[i], "score": 9420 - i * 187, "playerId": "x%d" % i})
			return {"ok": true, "data": {"entries": entries, "myRank": {"rank": 4, "score": 8859}}}
		"leaderboard.beginRun":
			return {"ok": true, "data": {"runId": "r1"}}
		"leaderboard.submitRun":
			return {"ok": true, "data": {"accepted": true}}
	return {"ok": true, "data": null}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/oshots")
	var online: Node = root.get_node("Online")
	online.debug_api = _fake
	online.status = "logged_out"
	var scene: PackedScene = load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)

func _shot(name_id: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/oshots/%s.png" % name_id)
	print("saved ", name_id)

func _process(delta: float) -> bool:
	_t += delta
	if _t < 1.6:
		return false
	_t = 0.0
	var online: Node = root.get_node("Online")
	match _step:
		0:
			_shot("1_title_loggedout")
			online.status = "authenticated"
			online.nickname = "はるかぜ監督"
			online.nickname_set = true
			online.last_sync_message = "クラウドセーブと同期しました（取り込み1件／送信2件）"
			online.status_changed.emit()
		1:
			_shot("2_title_authed")
			online.status = "offline"
			online.status_changed.emit()
		2:
			_shot("3_title_offline")
			online.status = "authenticated"
			online.status_changed.emit()
			main.current_screen._on_ranking()
		3:
			_shot("4_ranking")
			main.overlay_layer.get_child(0).finished.emit()
		4:
			main.current_screen._open_nickname()
		5:
			_shot("5_nickname")
			main.overlay_layer.get_child(0).closed.emit(false)
		6:
			var G: Node = main.game
			G.new_game(7)
			G.set_flag("haru_nat_entered")
			G.set_flag("haru_final")
			var Sm = load("res://scripts/ui/summary_screen.gd")
			var su = Sm.new()
			su.setup(main, G.final_score())
			main.set_screen(su)
		7:
			_shot("6_summary_authed")
			online.status = "logged_out"
			online.status_changed.emit()
		8:
			_shot("7_summary_loggedout")
			quit(0)
	_step += 1
	return false
