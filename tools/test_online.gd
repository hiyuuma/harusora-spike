extends SceneTree
## クラウド同期・ランキング送信のクライアント側ロジックを、疑似サーバー（GDScript）で検証する。
## 実行: godot --headless -s tools/test_online.gd

var _cloud: Dictionary = {}
var _runs: Dictionary = {}
var _best := 0
var _calls: Array = []
var _fail_next_put := false
var _failed := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failed += 1
		print("  FAIL ", label)

func _fake(kind: String, proc: String, input: Variant) -> Dictionary:
	await process_frame
	_calls.append(proc)
	match proc:
		"cloud.all":
			var rows: Array = []
			for slot: String in _cloud:
				rows.append({"slot": slot, "payload": _cloud[slot].payload, "summary": "", "savedAt": _cloud[slot].savedAt})
			return {"ok": true, "data": rows}
		"cloud.put":
			if _fail_next_put:
				_fail_next_put = false
				return {"ok": false, "code": "TIMEOUT", "message": "x"}
			var d: Dictionary = input
			if _cloud.has(d.slot) and int(_cloud[d.slot].savedAt) > int(d.savedAt):
				return {"ok": true, "data": {"stored": false, "reason": "newer_exists"}}
			_cloud[d.slot] = {"payload": d.payload, "savedAt": int(d.savedAt)}
			return {"ok": true, "data": {"stored": true}}
		"profile.me":
			return {"ok": true, "data": {"nickname": "ななしの顧問", "named": false}}
		"profile.setName":
			return {"ok": true, "data": {"nickname": str(input.nickname)}}
		"leaderboard.beginRun":
			var id := "run%d" % _runs.size()
			_runs[id] = true
			return {"ok": true, "data": {"runId": id}}
		"leaderboard.submitRun":
			if not _runs.has(input.runId):
				return {"ok": false, "code": "NOT_FOUND", "message": "run_not_found"}
			_best = maxi(_best, int(input.score))
			return {"ok": true, "data": {"accepted": true}}
		"leaderboard.list":
			return {"ok": true, "data": {"entries": [{"rank": 1, "displayName": "テスト", "score": _best}], "myRank": {"rank": 1, "score": _best}}}
	return {"ok": false, "code": "NOT_FOUND", "message": proc}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var online: Node = root.get_node("Online")
	var store: Node = root.get_node("SaveStore")
	online.debug_api = _fake
	online.status = "authenticated"
	print("== 同期テスト")
	# ローカルにスロット1だけある
	var g := {"turn": 5}
	store.write_slot("1", g, {"label": "local"})
	var local1: Dictionary = store.read_slot("1")
	# クラウドには、より新しいスロット2と、新しいスロット1が無い
	var cloud2 := {"game": {"turn": 9}, "summary": {"label": "cloud2"}, "saved_at": int(Time.get_unix_time_from_system()) + 100}
	_cloud["2"] = {"payload": JSON.stringify(cloud2), "savedAt": cloud2.saved_at}
	_cloud["profile"] = {"payload": JSON.stringify({"tutorial_done": true, "endings": {"champion": 2}, "cgs": {"cg_victory": true}, "best_rank": "S"}), "savedAt": 1}
	await online.sync_cloud()
	_check(not online.syncing, "同期が終了する")
	_check(int(store.read_slot("2").get("saved_at", 0)) == cloud2.saved_at, "クラウドの新しいスロット2を取り込む")
	_check(_cloud.has("1") and int(_cloud["1"].savedAt) == int(local1.saved_at), "ローカルのスロット1をクラウドへ送る")
	_check(store.best_rank() == "S", "最高ランクが和集合でマージされる")
	_check(int(store.export_profile().endings.get("champion", 0)) == 2, "エンディング回数がマージされる")
	_check(bool(store.export_profile().cgs.get("cg_victory", false)), "CG解放がマージされる")
	var puts := _calls.count("cloud.put")
	_check(puts >= 1 and _cloud.has("1"), "slot1 が送られた（%d回。変化の無い profile は送らない）" % puts)
	# 2回目の同期では何も送らない
	_calls.clear()
	await online.sync_cloud()
	_check(_calls.count("cloud.put") == 0, "変化が無ければ再送しない")
	# ローカルが古いなら上書きしない
	var old_local: Dictionary = store.read_slot("2")
	var newer_cloud := {"game": {"turn": 11}, "summary": {}, "saved_at": int(old_local.saved_at) + 50}
	_cloud["2"] = {"payload": JSON.stringify(newer_cloud), "savedAt": newer_cloud.saved_at}
	await online.sync_cloud()
	_check(int(store.read_slot("2").game.turn) == 11, "さらに新しいクラウドのデータで更新される")
	print("== 自動アップロード")
	_calls.clear()
	store.write_slot("3", {"turn": 1}, {})
	await create_timer(2.2).timeout
	_check(_cloud.has("3"), "セーブ後に自動でアップロードされる")
	_fail_next_put = true
	store.write_slot("auto", {"turn": 2}, {})
	await create_timer(2.2).timeout
	_check(not online.last_sync_ok, "アップロード失敗が記録される")
	print("== ランキング")
	await online.submit_final_score(87.456)
	_check(online.submission.state == "done", "送信が完了する")
	_check(int(online.submission.score) == 8746, "スコアは合計点×100の四捨五入")
	_check(int(online.submission.rank) == 1, "順位が取得される")
	await online.submit_final_score(250.0)
	_check(int(online.submission.score) == 20000, "上限でクランプされる")
	online.status = "logged_out"
	await online.submit_final_score(50.0)
	_check(online.submission.state == "idle", "未ログインでは送信しない")
	_check(online.friendly_error({"code": "PRECONDITION_FAILED", "message": "client_upgrade_required"}).contains("再読み込み"), "更新要求のエラー文")
	print("== 結果: ", "OK" if _failed == 0 else "NG(%d)" % _failed)
	quit(1 if _failed > 0 else 0)
