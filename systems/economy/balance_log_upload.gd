class_name BalanceLogUpload
extends RefCounted
## Sends the balance log of a signed-in player's run to the balance_logs table (backend/
## 008_balance_logs.sql). A run waits in PENDING_PATH, tagged with the account it belongs to, until
## the server took it; a run of another account waits for that account to sign in. Guests send
## nothing.

const PENDING_PATH := "user://balance_logs/pending.jsonl"
const PATH_BALANCE_LOGS := "/rest/v1/balance_logs"

var pending_path: String = PENDING_PATH
var _auth: Node
var _flushing: bool = false


func _init(auth: Node = null) -> void:
	_auth = auth if auth != null else AuthService


## Puts the run of the signed-in account in the queue. False for a guest or when the backend is off.
func queue(run: Dictionary) -> bool:
	if not _auth.is_available() or not _auth.is_signed_in():
		return false
	var entry := {
		"user_id": _auth.user_id,
		"row": {
			"version": str(run.get("version", "")).left(32),
			"seed": int(run.get("seed", 0)),
			"result": str(run.get("result", "")).left(32),
			"waves_cleared": clampi(int(run.get("waves_cleared", 0)), 0, 1000),
			"run": run,
		},
	}
	var lines := _read()
	lines.append(entry)
	_write(lines)
	return true


## Sends the queued runs of the signed-in account in order, stopping at the first failure so the rest
## keeps its place. Returns how many went out.
func flush() -> int:
	if _flushing or not _auth.is_available() or not _auth.is_signed_in():
		return 0
	_flushing = true
	var owner: String = _auth.user_id
	var sent := 0
	var lines := _read()
	var kept: Array[Dictionary] = []
	var stopped := false
	for entry in lines:
		if stopped or entry.get("user_id", "") != owner:
			kept.append(entry)
			continue
		var response: Dictionary = await _auth.rest(HTTPClient.METHOD_POST, PATH_BALANCE_LOGS,
				_row_for_server(entry.get("row", {})), true, "return=minimal")
		if response.get("ok", false):
			sent += 1
		else:
			Log.warn("balance", "BalanceLogUpload: run not sent (%s, status %s), kept for later"
					% [response.get("error", ""), response.get("status", "")])
			kept.append(entry)
			stopped = true
	_write(kept)
	_flushing = false
	return sent


## The queue comes back from JSON with every number as a float: the whole-number columns go out as
## ints, since Postgres refuses "3.0" for an int column.
static func _row_for_server(row: Dictionary) -> Dictionary:
	var result := row.duplicate()
	for key in ["seed", "waves_cleared"]:
		if result.has(key):
			result[key] = int(result[key])
	return result


## Runs still waiting, for every account.
func pending_count() -> int:
	return _read().size()


func _read() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not FileAccess.file_exists(pending_path):
		return result
	var file := FileAccess.open(pending_path, FileAccess.READ)
	if file == null:
		return result
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		var value: Variant = JSON.parse_string(line)
		if value is Dictionary:
			result.append(value)
	file.close()
	return result


func _write(lines: Array[Dictionary]) -> void:
	DirAccess.make_dir_recursive_absolute(pending_path.get_base_dir())
	var file := FileAccess.open(pending_path, FileAccess.WRITE)
	if file == null:
		Log.warn("balance", "BalanceLogUpload: cannot write %s" % pending_path)
		return
	for entry in lines:
		file.store_line(JSON.stringify(entry))
	file.close()
