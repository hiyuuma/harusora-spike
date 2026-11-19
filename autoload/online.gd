extends Node
## オンライン機能: Manusログイン・クラウドセーブ・全国ランキング。
## 公開版／チェックポイントのプレビューだけで有効。ローカルプレビューや非Webでは常にオフラインで遊べる。
## 通信は ManusAuth（ブラウザのtRPCクライアント）経由。トークンやCookieはGodotに渡らない。

signal status_changed
signal sync_finished(message: String, ok: bool)
signal nickname_needed

const BOARD_ID := "haru-score-v1"
const RULES_VERSION := "v1"
const PROTOCOL_VERSION := 1
const API_TIMEOUT := 40.0
const MAX_PAYLOAD := 290000
const SCORE_MAX := 20000
const SYNC_SLOTS: Array[String] = ["auto", "1", "2", "3", "profile"]

const GLUE := "window.__haruCall = function(kind, proc, inputJson, cb) { try { var input = inputJson === '' ? undefined : JSON.parse(inputJson); window.ManusAuth[kind](proc, input).then(function(r) { cb(JSON.stringify({ok: true, data: (r === undefined ? null : r)})); }, function(e) { cb(JSON.stringify({ok: false, code: String((e && e.data && e.data.code) || ''), message: String((e && e.message) || e)})); }); } catch (e) { cb(JSON.stringify({ok: false, code: '', message: String((e && e.message) || e)})); } };"

## unavailable（Web以外）／ offline（ローカルプレビュー）／ logged_out ／ authenticated
var status := "unavailable"
var nickname := ""
var nickname_set := false
var syncing := false
var last_sync_message := ""
var last_sync_ok := true
## 結果画面の送信状態: {state: idle|sending|done|failed, score, rank, message}
var submission: Dictionary = {"state": "idle"}

## テスト専用: 設定するとサーバー呼び出しの代わりに使われる（本番では未使用）。
var debug_api: Callable
var _window: JavaScriptObject
var _queue: Array[String] = []
var _profile_dirty := false
var _uploading := false
var _nickname_prompted := false
var _pending_run: Dictionary = {}
## ゲームの更新が必要なとき true。再読み込みするまでランキングへ書き込まない。
var ranked_blocked := false

class _Req extends RefCounted:
	signal done(result: Dictionary)
	var cb: JavaScriptObject
	var finished := false
	func finish(result: Dictionary) -> void:
		if finished:
			return
		finished = true
		cb = null
		done.emit(result)

func _ready() -> void:
	SaveStore.slot_written.connect(_on_slot_written)
	SaveStore.profile_changed.connect(_on_profile_changed)
	if not OS.has_feature("web"):
		return
	_window = JavaScriptBridge.get_interface("window")
	if _window == null or JavaScriptBridge.get_interface("ManusAuth") == null:
		return
	JavaScriptBridge.eval(GLUE, true)
	ManusAuth.auth_state_changed.connect(_on_auth_state)
	_on_auth_state(ManusAuth.get_session())

## オンラインの機能を使える状態か（ローカルプレビューや非Webでは false）。
func is_available() -> bool:
	return status == "logged_out" or status == "authenticated"

func is_logged_in() -> bool:
	return status == "authenticated"

func status_text() -> String:
	match status:
		"authenticated":
			return "ログイン中"
		"logged_out":
			return "未ログイン"
		"offline":
			return "このプレビューではオフライン"
		_:
			return "オンライン非対応"

func offline_reason() -> String:
	if status == "offline" or status == "unavailable":
		return "オンライン機能は、公開されたゲームでご利用いただけます。"
	return ""

# ---------------------------------------------------------------- ログイン
## ボタン押下のハンドラから直接呼ぶこと（ブラウザのユーザー操作が必要）。
func login() -> void:
	if status == "logged_out":
		ManusAuth.login()

func logout() -> void:
	if status == "authenticated":
		ManusAuth.logout()

func _on_auth_state(state: Dictionary) -> void:
	var s := str(state.get("status", "unavailable"))
	var previous := status
	status = s if s in ["offline", "logged_out", "authenticated"] else "unavailable"
	if status != "authenticated":
		nickname = ""
		nickname_set = false
		_queue.clear()
		_profile_dirty = false
	status_changed.emit()
	if status == "authenticated" and previous != "authenticated":
		call_deferred("_after_login")

func _after_login() -> void:
	await load_profile()
	await sync_cloud()
	if not nickname_set and not _nickname_prompted:
		_nickname_prompted = true
		nickname_needed.emit()

# ---------------------------------------------------------------- API
func api(kind: String, proc: String, input: Variant = null) -> Dictionary:
	if not is_available():
		return {"ok": false, "code": "offline", "message": offline_reason()}
	if debug_api.is_valid():
		var fake: Dictionary = await debug_api.call(kind, proc, input)
		return fake
	if _window == null:
		return {"ok": false, "code": "offline", "message": offline_reason()}
	var req := _Req.new()
	req.cb = JavaScriptBridge.create_callback(func(args: Array) -> void:
		var parsed: Variant = JSON.parse_string(str(args[0]) if args.size() > 0 else "")
		req.finish(parsed if parsed is Dictionary else {"ok": false, "code": "bad_response", "message": ""}))
	get_tree().create_timer(API_TIMEOUT).timeout.connect(func() -> void:
		req.finish({"ok": false, "code": "TIMEOUT", "message": "timeout"}))
	_window.__haruCall(kind, proc, "" if input == null else JSON.stringify(input), req.cb)
	var result: Dictionary = await req.done
	_note_upgrade(result)
	return result

func _note_upgrade(res: Dictionary) -> void:
	if str(res.get("message", "")) == "client_upgrade_required" or str(res.get("code", "")) == "PRECONDITION_FAILED":
		ranked_blocked = true

func friendly_error(res: Dictionary) -> String:
	var code := str(res.get("code", ""))
	var message := str(res.get("message", ""))
	if code == "offline":
		return offline_reason()
	if code == "UNAUTHORIZED":
		return "ログインが切れました。タイトル画面からログインし直してください。"
	if code == "PRECONDITION_FAILED" or message == "client_upgrade_required":
		return "ゲームが更新されました。ページを再読み込みしてください。"
	if code == "TOO_MANY_REQUESTS":
		return "アクセスが集中しています。少し待ってからお試しください。"
	if code == "TIMEOUT":
		return "通信がタイムアウトしました。"
	if code == "SERVICE_UNAVAILABLE":
		return "サーバーが混み合っています。しばらくしてからお試しください。"
	return "通信に失敗しました。"

# ---------------------------------------------------------------- ニックネーム
func load_profile() -> void:
	var res := await api("query", "profile.me")
	if bool(res.get("ok")) and res.get("data") is Dictionary:
		nickname = str((res.data as Dictionary).get("nickname", ""))
		nickname_set = bool((res.data as Dictionary).get("named", false))
		status_changed.emit()

## 成功なら空文字、失敗なら表示用のエラーを返す。
func set_nickname(value: String) -> String:
	var cleaned := value.strip_edges()
	if cleaned.length() < 1 or cleaned.length() > 12:
		return "ニックネームは1〜12文字で入力してください。"
	var res := await api("mutation", "profile.setName", {"nickname": cleaned})
	if bool(res.get("ok")) and res.get("data") is Dictionary:
		nickname = str((res.data as Dictionary).get("nickname", cleaned))
		nickname_set = true
		status_changed.emit()
		return ""
	if str(res.get("code", "")) == "BAD_REQUEST":
		return "使えない文字が含まれています。"
	return friendly_error(res)

# ---------------------------------------------------------------- クラウドセーブ
func sync_cloud() -> void:
	if status != "authenticated" or syncing:
		return
	syncing = true
	status_changed.emit()
	var res := await api("query", "cloud.all")
	if not bool(res.get("ok")) or not res.get("data") is Array:
		syncing = false
		_finish_sync("クラウドセーブに接続できませんでした。", false)
		return
	var cloud: Dictionary = {}
	for row: Variant in res.data as Array:
		if row is Dictionary and str((row as Dictionary).get("slot", "")) in SYNC_SLOTS:
			cloud[str((row as Dictionary).slot)] = row
	var pulled := 0
	var pushed := 0
	# クラウドのほうが新しいスロットを取り込む
	for sid: String in SaveStore.SLOT_IDS:
		if not cloud.has(sid):
			continue
		var parsed: Variant = JSON.parse_string(str((cloud[sid] as Dictionary).get("payload", "")))
		if parsed is Dictionary and (parsed as Dictionary).get("game") is Dictionary:
			var cloud_t := int((cloud[sid] as Dictionary).get("savedAt", 0))
			var local_t := int(SaveStore.read_slot(sid).get("saved_at", 0))
			if cloud_t > local_t:
				(parsed as Dictionary)["saved_at"] = cloud_t
				if SaveStore.import_slot(sid, parsed):
					pulled += 1
	var cloud_profile := ""
	if cloud.has("profile"):
		cloud_profile = str((cloud.profile as Dictionary).get("payload", ""))
		var pp: Variant = JSON.parse_string(cloud_profile)
		if pp is Dictionary:
			SaveStore.merge_profile(pp)
	# ローカルのほうが新しい（またはクラウドに無い）スロットを送る
	var failed := false
	for sid: String in SaveStore.SLOT_IDS:
		var local := SaveStore.read_slot(sid)
		if local.is_empty():
			continue
		var local_t2 := int(local.get("saved_at", 0))
		var cloud_t2 := int((cloud[sid] as Dictionary).get("savedAt", 0)) if cloud.has(sid) else -1
		if local_t2 > cloud_t2:
			if await _put_slot(sid, local):
				pushed += 1
			else:
				failed = true
	var merged_profile := JSON.stringify(SaveStore.export_profile())
	if merged_profile != cloud_profile:
		if not await _put_profile():
			failed = true
	syncing = false
	if failed:
		_finish_sync("クラウドセーブの一部を送信できませんでした。", false)
		return
	var msg := "クラウドセーブと同期しました"
	if pulled > 0 or pushed > 0:
		msg += "（取り込み%d件／送信%d件）" % [pulled, pushed]
	_finish_sync(msg, true)

func _finish_sync(message: String, ok: bool) -> void:
	last_sync_message = message
	last_sync_ok = ok
	status_changed.emit()
	sync_finished.emit(message, ok)

func _put_slot(sid: String, local: Dictionary) -> bool:
	var payload := JSON.stringify({"game": local.get("game", {}), "summary": local.get("summary", {}), "saved_at": int(local.get("saved_at", 0))})
	if payload.length() > MAX_PAYLOAD:
		push_warning("cloud save too large: %s" % sid)
		return false
	var res := await api("mutation", "cloud.put", {"slot": sid, "payload": payload, "summary": JSON.stringify(local.get("summary", {})).substr(0, 3500), "savedAt": int(local.get("saved_at", 0))})
	return bool(res.get("ok"))

func _put_profile() -> bool:
	var res := await api("mutation", "cloud.put", {"slot": "profile", "payload": JSON.stringify(SaveStore.export_profile()), "summary": "", "savedAt": int(Time.get_unix_time_from_system())})
	return bool(res.get("ok"))

func _on_slot_written(sid: String) -> void:
	if status != "authenticated":
		return
	if sid not in _queue:
		_queue.append(sid)
	_drain()

func _on_profile_changed() -> void:
	if status != "authenticated":
		return
	_profile_dirty = true
	_drain()

func _drain() -> void:
	if _uploading or syncing:
		return
	_uploading = true
	# 連続セーブをまとめるため少し待つ
	await get_tree().create_timer(1.5).timeout
	var failed := false
	while status == "authenticated" and (not _queue.is_empty() or _profile_dirty):
		if syncing:
			break
		if not _queue.is_empty():
			var sid: String = _queue.pop_front()
			var local := SaveStore.read_slot(sid)
			if not local.is_empty() and not await _put_slot(sid, local):
				failed = true
		else:
			_profile_dirty = false
			if not await _put_profile():
				failed = true
	_uploading = false
	if failed:
		last_sync_message = "クラウドへの保存に失敗しました。次の機会に再送します。"
		last_sync_ok = false
		status_changed.emit()
	elif status == "authenticated":
		last_sync_message = "クラウドに保存しました"
		last_sync_ok = true
		status_changed.emit()

# ---------------------------------------------------------------- ランキング
func fetch_ranking(limit: int = 20) -> Dictionary:
	return await api("query", "leaderboard.list", {"boardId": BOARD_ID, "limit": limit})

## 最終スコア（合計点）をランキングへ送る。結果は submission に反映し status_changed で通知する。
## run は確定時に発行する（シーズンのプレイ時間は run の有効期限より長いため）。
func submit_final_score(total: float) -> void:
	var score := clampi(int(round(total * 100.0)), 0, SCORE_MAX)
	if not is_logged_in():
		submission = {"state": "idle", "score": score, "message": ""}
		status_changed.emit()
		return
	if str(submission.get("state", "")) == "sending":
		return
	if ranked_blocked:
		submission = {"state": "failed", "score": score, "message": friendly_error({"code": "PRECONDITION_FAILED"})}
		status_changed.emit()
		return
	submission = {"state": "sending", "score": score, "message": "送信中…"}
	status_changed.emit()
	if _pending_run.is_empty() or int(_pending_run.get("score", -1)) != score:
		var begin := await api("mutation", "leaderboard.beginRun", {"boardId": BOARD_ID, "protocolVersion": PROTOCOL_VERSION, "rulesVersion": RULES_VERSION})
		if not bool(begin.get("ok")) or not begin.get("data") is Dictionary:
			submission = {"state": "failed", "score": score, "message": friendly_error(begin)}
			status_changed.emit()
			return
		_pending_run = {"runId": str((begin.data as Dictionary).get("runId", "")), "score": score, "t0": Time.get_ticks_msec()}
	var duration := clampi(Time.get_ticks_msec() - int(_pending_run.t0), 0, 1500000)
	var sub := await api("mutation", "leaderboard.submitRun", {"runId": str(_pending_run.runId), "score": score, "durationMs": duration})
	if not bool(sub.get("ok")):
		submission = {"state": "failed", "score": score, "message": friendly_error(sub)}
		status_changed.emit()
		return
	_pending_run = {}
	var rank := 0
	var list := await fetch_ranking(1)
	if bool(list.get("ok")) and list.get("data") is Dictionary and (list.data as Dictionary).get("myRank") is Dictionary:
		rank = int(((list.data as Dictionary).myRank as Dictionary).get("rank", 0))
	submission = {"state": "done", "score": score, "rank": rank, "message": "全国ランキングに送信しました"}
	status_changed.emit()

func format_score(score: int) -> String:
	return "%.2f点" % (float(score) / 100.0)

