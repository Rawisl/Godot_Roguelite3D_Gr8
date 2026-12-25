extends Node
## Account session against the backend: sign up, sign in, sign out, restore the session on
## start and make authenticated REST calls. The password is never stored; only the session
## tokens are, in user://auth.cfg (not in the save file). Methods are coroutines, use await.
##
## Every method returns a Dictionary with "ok" and, on failure, "error" (a code below).
## No user-facing text lives here, the UI maps the codes to strings.

signal session_changed(signed_in: bool)

const AUTH_FILE := "user://auth.cfg"
## Refresh the access token when it has less than this many seconds left.
const REFRESH_MARGIN := 60

const PATH_SIGN_UP := "/auth/v1/signup"
const PATH_SIGN_IN := "/auth/v1/token?grant_type=password"
const PATH_REFRESH := "/auth/v1/token?grant_type=refresh_token"
const PATH_SIGN_OUT := "/auth/v1/logout"
const PATH_DELETE_ACCOUNT := "/rest/v1/rpc/delete_my_account"
const PATH_NAME_AVAILABLE := "/rest/v1/rpc/display_name_available"
const PATH_RESEND := "/auth/v1/resend"

const ERR_DISABLED := &"DISABLED"
const ERR_OFFLINE := &"OFFLINE"
const ERR_INVALID_CREDENTIALS := &"INVALID_CREDENTIALS"
const ERR_INVALID_DISPLAY_NAME := &"INVALID_DISPLAY_NAME"
const ERR_EMAIL_TAKEN := &"EMAIL_TAKEN"
const ERR_WEAK_PASSWORD := &"WEAK_PASSWORD"
const ERR_EMAIL_NOT_CONFIRMED := &"EMAIL_NOT_CONFIRMED"
const ERR_RATE_LIMITED := &"RATE_LIMITED"
const ERR_NOT_SIGNED_IN := &"NOT_SIGNED_IN"
const ERR_SERVER := &"SERVER"
const ERR_DISPLAY_NAME_TAKEN := &"DISPLAY_NAME_TAKEN"
const ERR_EMAIL_NOT_AUTHORIZED := &"EMAIL_NOT_AUTHORIZED"
const ERR_EMAIL_RATE_LIMITED := &"EMAIL_RATE_LIMITED"

var user_id: String = ""
var email: String = ""
var display_name: String = ""

var _access_token: String = ""
var _refresh_token: String = ""
var _expires_at: int = 0
var _refreshing: bool = false
# What the refresh in flight ended with, so callers waiting on it get the same answer.
var _last_refresh: Dictionary = {"ok": true}
var _pending_scores: Array[Dictionary] = []
var _submitting := false
# Per account, the best run already queued from the profile, so a sync does not queue it again.
var _best_sent: Dictionary = {}
var _recovered_run := true


func _ready() -> void:
	# Requests must keep running while the game is paused (settings menu, focus loss).
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.run_started.connect(_on_score_run_started)
	EventBus.run_recovered.connect(_on_score_run_recovered)
	EventBus.run_ended.connect(_on_score_run_ended)
	EventBus.save_completed.connect(_on_score_save_completed)
	EventBus.meta_item_purchased.connect(_on_score_meta_purchased)
	session_changed.connect(_on_score_session_changed)
	EventBus.sync_state_changed.connect(_on_score_sync_state_changed)


func fetch_leaderboard(top_n: int = -1) -> Dictionary:
	var version := GameConfig.game_version
	var owner := user_id
	var signed_in := is_signed_in()
	var top := await rest(HTTPClient.METHOD_POST, "/rest/v1/rpc/leaderboard_top",
			{"version": version, "top_n": GameConfig.lbd_top_n if top_n < 0 else clampi(top_n, 0, GameConfig.lbd_top_n)}, false)
	if not top["ok"]:
		return top
	if not _valid_board_rows(top.get("data")):
		return _fail(ERR_SERVER)
	var own: Dictionary = {}
	if signed_in and owner == user_id and is_signed_in():
		var mine := await rest(HTTPClient.METHOD_POST, "/rest/v1/rpc/leaderboard_my_rank", {"version": version})
		if not mine["ok"]:
			return mine
		if not _valid_board_rows(mine.get("data")):
			return _fail(ERR_SERVER)
		if owner == user_id and not mine["data"].is_empty():
			own = mine["data"][0]
	return {"ok": true, "rows": top["data"], "own": own}


func _valid_board_rows(value: Variant) -> bool:
	if not value is Array:
		return false
	for row in value:
		if not row is Dictionary or not row.has_all(["rank", "display_name", "waves_cleared", "run_elapsed"]):
			return false
		if not row["display_name"] is String or not (row["rank"] is int or row["rank"] is float) \
				or not (row["waves_cleared"] is int or row["waves_cleared"] is float) \
				or not (row["run_elapsed"] is int or row["run_elapsed"] is float):
			return false
	return true


## Flushes saved scores serially; transient failures stay queued for the next trigger.
func submit_score() -> Dictionary:
	if _submitting:
		return {"ok": true, "pending": true}
	if not is_signed_in():
		return _fail(ERR_NOT_SIGNED_IN)
	_submitting = true
	var result := {"ok": true}
	var failure: Dictionary = {}
	for pending in _pending_scores.duplicate():
		if not pending["saved"] or pending["user_id"] != user_id:
			continue
		var owner := user_id
		var path := "/rest/v1/leaderboard?user_id=eq.%s" % owner.uri_encode()
		result = await rest(HTTPClient.METHOD_PATCH, path, pending["row"], true, "return=representation")
		if owner != user_id:
			break
		if result["ok"] and not result.get("data") is Array:
			result = _fail(ERR_SERVER)
		if result["ok"] and result["data"].is_empty():
			result = await rest(HTTPClient.METHOD_POST, "/rest/v1/leaderboard", pending["row"], true, "return=representation")
			# Another request may have inserted the account's first score in the meantime.
			if int(result.get("status", 0)) == 409 and owner == user_id:
				result = await rest(HTTPClient.METHOD_PATCH, path, pending["row"], true, "return=representation")
		if result["ok"] and (not result.get("data") is Array or result["data"].is_empty() or not result["data"][0] is Dictionary):
			result = _fail(ERR_SERVER)
		if not result["ok"]:
			failure = result
			var status := int(result.get("status", 0))
			if status == 0 or status >= 500 or status in [401, 403, 408, 429]:
				break
			# The server will refuse this row again: dropped, but never without a trace.
			push_warning("AuthService: leaderboard row refused (HTTP %d) and dropped: %s" % [status, str(pending["row"])])
			_pending_scores.erase(pending)
			continue
		_pending_scores.erase(pending)
	_submitting = false
	return failure if not failure.is_empty() else result


func _on_score_run_started() -> void:
	_recovered_run = false


func _on_score_run_recovered(_prestige_gain: int) -> void:
	_recovered_run = true


func _on_score_run_ended(_end_type: StringName, summary: Dictionary) -> void:
	if is_signed_in() and int(summary.get("start_wave", 0)) == 1 \
			and not _recovered_run and not summary.get("recovered", false) \
			and not summary.get("interrupted", false) \
			and not summary.get("tutorial", false) \
			and not summary.get("training", false) \
			and StringName(summary.get("mode", GameModeData.ENDLESS)) == GameModeData.ENDLESS \
			and summary.has_all(["waves_cleared", "run_elapsed", "run_seed"]):
		_pending_scores.append({
			"user_id": user_id, "saved": _is_score_saved(summary), "summary": summary.duplicate(true),
			"row": {"waves_cleared": summary["waves_cleared"],
				"run_elapsed": summary["run_elapsed"], "run_seed": summary["run_seed"],
				"game_version": GameConfig.game_version},
		})
	submit_score.call_deferred()


## The account's best run as saved on this machine: sent on sign-in and again once the cloud save
## has been settled (a guest's run arrives with the upload). The server keeps the better row.
func _on_score_session_changed(signed_in: bool) -> void:
	if signed_in:
		queue_best_run()


func _on_score_sync_state_changed(state: StringName, _detail: String) -> void:
	if state == &"SYNCED":
		queue_best_run()


func queue_best_run() -> void:
	# Only the account's own save: a guest's best run reaches it by the upload, never by itself.
	if not is_signed_in() or SaveManager.owner_id != user_id:
		return
	var best: Variant = SaveManager.get_section(SaveManager.PROFILE).get("best_run", {})
	if not best is Dictionary or not best.has_all(["waves_cleared", "run_elapsed_ms", "run_seed"]):
		return
	# A time of another game_version must not enter this version's ranking.
	if best.get("game_version") != GameConfig.game_version:
		return
	# The save keeps whole milliseconds; the leaderboard keeps seconds.
	# A save read from disk holds its numbers as floats (10.0), which JSON writes as "10.0" and
	# the integer columns refuse: whole counts only.
	var row := {"waves_cleared": int(best["waves_cleared"]), "run_elapsed": float(best["run_elapsed_ms"]) / 1000.0,
		"run_seed": int(best["run_seed"]), "game_version": GameConfig.game_version}
	for pending in _pending_scores:
		if pending["user_id"] == user_id and pending["row"] == row:
			return
	if row == _best_sent.get(user_id):
		return
	_best_sent[user_id] = row
	_pending_scores.append({"user_id": user_id, "saved": true, "summary": {}, "row": row})
	submit_score.call_deferred()


func _on_score_save_completed() -> void:
	for pending in _pending_scores:
		if _is_score_saved(pending["summary"]):
			pending["saved"] = true
	submit_score.call_deferred()


func _is_score_saved(summary: Dictionary) -> bool:
	return SaveManager.is_run_end_saved(summary)


func _on_score_meta_purchased(_item_id: StringName, _new_level: int) -> void:
	submit_score.call_deferred()


func is_signed_in() -> bool:
	return not _access_token.is_empty() and not user_id.is_empty()


## False when online features are switched off or the config is unusable.
func is_available() -> bool:
	return GameConfig.online_enabled \
			and GameConfig.backend_url.begins_with("https://") \
			and not GameConfig.backend_public_key.is_empty()


func sign_up(new_email: String, password: String, new_display_name: String) -> Dictionary:
	if not is_available():
		return _fail(ERR_DISABLED)
	var trimmed := new_display_name.strip_edges()
	if trimmed.length() < GameConfig.display_name_min_len or trimmed.length() > GameConfig.display_name_max_len:
		return _fail(ERR_INVALID_DISPLAY_NAME)
	# Asked first so a taken name gets its own message instead of a generic server error.
	# A project without 004_unique_display_name.sql has no such function (404): skip the check,
	# the database still has the last word.
	var check := await rest(HTTPClient.METHOD_POST, PATH_NAME_AVAILABLE, {"wanted_name": trimmed}, false)
	if check["ok"]:
		if check["data"] != true:
			return _fail(ERR_DISPLAY_NAME_TAKEN)
	elif int(check.get("status", 0)) != 404:
		return _fail(check["error"])
	var response := await _send(HTTPClient.METHOD_POST, PATH_SIGN_UP, {
		"email": new_email,
		"password": password,
		"data": {"display_name": trimmed},
	})
	if not response["ok"]:
		return _fail(_error_code(response))
	var data: Dictionary = response["data"] if response["data"] is Dictionary else {}
	if data.has("access_token"):
		_store_session(data)
		return {"ok": true, "confirm_email": false}
	# The project asks for email confirmation: an account exists but has no session yet.
	return {"ok": true, "confirm_email": true}


func sign_in(sign_in_email: String, password: String) -> Dictionary:
	if not is_available():
		return _fail(ERR_DISABLED)
	var response := await _send(HTTPClient.METHOD_POST, PATH_SIGN_IN, {
		"email": sign_in_email,
		"password": password,
	})
	if not response["ok"]:
		return _fail(_error_code(response))
	_store_session(response["data"])
	return {"ok": true}

## Sends the sign-up confirmation email again. The server allows it about once a minute.
func resend_confirmation(resend_email: String) -> Dictionary:
	if not is_available():
		return _fail(ERR_DISABLED)
	var response := await _send(HTTPClient.METHOD_POST, PATH_RESEND, {"type": "signup", "email": resend_email})
	if not response["ok"]:
		return _fail(_error_code(response))
	return {"ok": true}

## Local sign-out never waits for the network: the session is dropped first.
func sign_out() -> void:
	var token := _access_token
	_clear_session()
	if token.is_empty() or not is_available():
		return
	await _send(HTTPClient.METHOD_POST, PATH_SIGN_OUT, {}, token)


## Loads the saved session and refreshes it when it is about to expire. Without a usable
## session the player stays a guest. A network failure keeps the saved session for later.
func restore_session() -> Dictionary:
	var file := ConfigFile.new()
	if file.load(AUTH_FILE) != OK or not is_available():
		_forget_memory()
		return {"ok": true, "signed_in": false}
	_access_token = str(file.get_value("session", "access_token", ""))
	_refresh_token = str(file.get_value("session", "refresh_token", ""))
	_expires_at = int(file.get_value("session", "expires_at", 0))
	user_id = str(file.get_value("session", "user_id", ""))
	email = str(file.get_value("session", "email", ""))
	display_name = str(file.get_value("session", "display_name", ""))
	if not is_signed_in() or _refresh_token.is_empty():
		_clear_session()
		return {"ok": true, "signed_in": false}
	# Before the first await, so Boot settles an interrupted run in the account's own save.
	SaveManager.use_owner(user_id, true)
	var result := await _ensure_fresh()
	# Announced once here: tokens were set before the refresh, so it does not announce itself.
	if is_signed_in():
		session_changed.emit(true)
	if not result["ok"]:
		return {"ok": false, "error": result["error"], "signed_in": is_signed_in()}
	return {"ok": true, "signed_in": is_signed_in()}


## Calls the database REST API. path starts with /rest/v1/. With signed_in false the call
## goes out as an anonymous visitor. prefer is the optional Prefer header, for example
## "return=representation" to get the written rows back.
func rest(method: int, path: String, body: Variant = null, signed_in: bool = true, prefer: String = "") -> Dictionary:
	if not is_available():
		return _fail(ERR_DISABLED)
	var token := ""
	if signed_in:
		var owner := user_id
		var fresh := await _ensure_fresh()
		if not fresh["ok"]:
			return fresh
		if owner != user_id:
			return _fail(ERR_NOT_SIGNED_IN)
		token = _access_token
		if token.is_empty():
			return _fail(ERR_NOT_SIGNED_IN)
	var response := await _send(method, path, body, token, prefer)
	response["error"] = &"" if response["ok"] else _error_code(response)
	return response


## Deletes the account and everything that belongs to it, then drops the session.
func delete_account() -> Dictionary:
	var response := await rest(HTTPClient.METHOD_POST, PATH_DELETE_ACCOUNT, {})
	if response["ok"]:
		_clear_session()
	return response


## The session, for a service of the game that asks the backend whose it is; empty for a guest. Send it over
## TLS only.
func access_token() -> String:
	var fresh := await _ensure_fresh()
	return _access_token if fresh["ok"] else ""


func _ensure_fresh() -> Dictionary:
	if not is_signed_in():
		return {"ok": true}
	if Time.get_unix_time_from_system() < _expires_at - REFRESH_MARGIN:
		return {"ok": true}
	if _refreshing:
		while _refreshing:
			await get_tree().process_frame
		return _last_refresh
	_refreshing = true
	var response := await _send(HTTPClient.METHOD_POST, PATH_REFRESH, {
		"refresh_token": _refresh_token,
	})
	if response["ok"]:
		_store_session(response["data"])
		_last_refresh = {"ok": true}
	else:
		var code := _error_code(response)
		# Only a refresh token the server rejects ends the session. Network errors, rate
		# limits and other failures keep it so the player is not signed out for a passing problem.
		if code == ERR_INVALID_CREDENTIALS:
			_clear_session()
		_last_refresh = _fail(code)
	_refreshing = false
	return _last_refresh


func _store_session(data: Dictionary) -> void:
	var was_signed_in := is_signed_in()
	_access_token = str(data.get("access_token", ""))
	_refresh_token = str(data.get("refresh_token", ""))
	_expires_at = int(data.get("expires_at", int(Time.get_unix_time_from_system()) + int(data.get("expires_in", 3600))))
	var user: Dictionary = data["user"] if data.get("user") is Dictionary else {}
	user_id = str(user.get("id", ""))
	email = str(user.get("email", ""))
	var metadata: Dictionary = user["user_metadata"] if user.get("user_metadata") is Dictionary else {}
	display_name = str(metadata.get("display_name", ""))
	var file := ConfigFile.new()
	file.set_value("session", "access_token", _access_token)
	file.set_value("session", "refresh_token", _refresh_token)
	file.set_value("session", "expires_at", _expires_at)
	file.set_value("session", "user_id", user_id)
	file.set_value("session", "email", email)
	file.set_value("session", "display_name", display_name)
	file.save(AUTH_FILE)
	# A token refresh keeps the same session, only a new sign-in is news.
	if not was_signed_in:
		# The account plays on its own save, never on the one left by the guest or another account.
		SaveManager.use_owner(user_id)
		session_changed.emit(true)


func _clear_session() -> void:
	var was_signed_in := is_signed_in()
	_forget_memory()
	if FileAccess.file_exists(AUTH_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTH_FILE))
	if was_signed_in:
		SaveManager.use_owner("")
		session_changed.emit(false)


func _forget_memory() -> void:
	_pending_scores.clear()
	_best_sent.clear()
	_access_token = ""
	_refresh_token = ""
	_expires_at = 0
	user_id = ""
	email = ""
	display_name = ""


## One HTTPS request. Returns ok, status (0 when the network failed) and the parsed data.
## Tokens and passwords are never printed.
func _send(method: int, path: String, body: Variant, token: String = "", prefer: String = "") -> Dictionary:
	var headers := PackedStringArray([
		"apikey: %s" % GameConfig.backend_public_key,
		"Content-Type: application/json",
	])
	if not token.is_empty():
		headers.append("Authorization: Bearer %s" % token)
	if not prefer.is_empty():
		headers.append("Prefer: %s" % prefer)
	var request := HTTPRequest.new()
	request.timeout = GameConfig.sync_timeout
	# In a browser the fetch API has already unpacked a gzip body, but the Content-Encoding
	# header still shows, so unpacking it again here would fail every database call.
	request.accept_gzip = not OS.has_feature("web")
	add_child(request)
	var payload := "" if body == null else JSON.stringify(body)
	if request.request(GameConfig.backend_url + path, headers, method, payload) != OK:
		request.queue_free()
		return {"ok": false, "status": 0, "data": null}
	var result: Array = await request.request_completed
	request.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": 0, "data": null}
	var status := int(result[1])
	var text := (result[3] as PackedByteArray).get_string_from_utf8()
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	return {"ok": status >= 200 and status < 300, "status": status, "data": data}


func _error_code(response: Dictionary) -> StringName:
	var status := int(response.get("status", 0))
	if status == 0:
		return ERR_OFFLINE
	var detail := ""
	if response.get("data") is Dictionary:
		var data: Dictionary = response["data"]
		detail = str(data.get("error_code", data.get("code", "")))
	match detail:
		"invalid_credentials":
			return ERR_INVALID_CREDENTIALS
		"user_already_exists", "email_exists":
			return ERR_EMAIL_TAKEN
		"weak_password":
			return ERR_WEAK_PASSWORD
		"email_not_confirmed":
			return ERR_EMAIL_NOT_CONFIRMED
		"over_request_rate_limit":
			return ERR_RATE_LIMITED
		"over_email_send_rate_limit":
			return ERR_EMAIL_RATE_LIMITED
		"email_address_not_authorized":
			return ERR_EMAIL_NOT_AUTHORIZED
	if status >= 500:
		return ERR_SERVER
	# A refresh token the server refuses comes back as a plain 400 or 401.
	return ERR_INVALID_CREDENTIALS if status == 400 or status == 401 else StringName("HTTP_%d" % status)


func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "error": code}
