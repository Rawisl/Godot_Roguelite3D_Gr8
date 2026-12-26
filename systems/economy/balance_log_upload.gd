class_name BalanceLogUpload
extends RefCounted
## Sends the balance log of a finished run to the server. A run waits in PENDING_PATH until the
## server took it, so a run with no connection goes out on a later try; nothing is shown to the
## player and a failure only writes a warning to the log.
##
## A signed-in player's run is tagged with the account and goes into the balance_logs table
## (backend/008_balance_logs.sql); it waits for that account to sign in. A guest's run goes out
## without an account through the GUEST_RPC function (backend/009_guest_balance_logs.sql), tagged with
## a random id of this install so the server can limit how often one install sends. In the editor
## guests send only from a game opened on the main scene (F5); a scene opened on its own (F6), the
## test runners and headless runs stay out of the table.

const PENDING_PATH := "user://balance_logs/pending.jsonl"
const INSTALL_ID_PATH := "user://balance_logs/install_id"
const PATH_BALANCE_LOGS := "/rest/v1/balance_logs"
const PATH_GUEST_RPC := "/rest/v1/rpc/submit_guest_balance_log"
## Most runs kept waiting; past it the oldest is dropped, so the file stays small offline.
const MAX_PENDING := 20

var pending_path: String = PENDING_PATH
var install_id_path: String = INSTALL_ID_PATH
## False keeps guests' runs off the server. Off for a single scene run in the editor; tests switch it on.
var send_guests: bool = not OS.has_feature("editor") or GameState.opened_from_main_scene
var _auth: Node
## The one sending now, of every run. Held here because the run scene, and the recorder that owns the upload,
## is gone before the answer comes: a freed upload would never take the sent run out of the queue, and the
## next run would send it again.
static var _sender: BalanceLogUpload


func _init(auth: Node = null) -> void:
	_auth = auth if auth != null else AuthService


## Puts the run in the queue: under the signed-in account, or as a guest's run. False when the
## backend is off, or for a guest while guests' runs are not sent.
func queue(run: Dictionary) -> bool:
	if not _auth.is_available():
		return false
	var signed_in: bool = _auth.is_signed_in()
	if not signed_in and not send_guests:
		return false
	var entry := {
		"user_id": _auth.user_id if signed_in else "",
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
	_write(lines.slice(maxi(lines.size() - MAX_PENDING, 0)))
	return true


## Sends the queued runs in order: guests' runs at any time, an account's runs only while it is
## signed in. Stops at the first failure so the rest keeps its place. Returns how many went out.
func flush() -> int:
	if _sender != null or not _auth.is_available():
		return 0
	_sender = self
	var owner: String = _auth.user_id if _auth.is_signed_in() else ""
	var sent: Array[String] = []
	for entry in _read():
		var user := str(entry.get("user_id", ""))
		var guest := user.is_empty()
		if guest and not send_guests:
			continue
		if not guest and user != owner:
			continue
		var response: Dictionary = await _send(entry, guest)
		if not response.get("ok", false):
			Log.warn("balance", "BalanceLogUpload: run not sent (%s, status %s), kept for later"
					% [response.get("error", ""), response.get("status", "")])
			break
		sent.append(JSON.stringify(entry))
	_drop(sent)
	_sender = null
	return sent.size()


## Takes the sent runs out of the file as it is now, so a run queued while they were sending stays.
func _drop(sent: Array[String]) -> void:
	if sent.is_empty():
		return
	var left := sent.duplicate()
	var kept: Array[Dictionary] = []
	for entry in _read():
		var index := left.find(JSON.stringify(entry))
		if index >= 0:
			left.remove_at(index)
		else:
			kept.append(entry)
	_write(kept)


func _send(entry: Dictionary, guest: bool) -> Dictionary:
	var row := _row_for_server(entry.get("row", {}))
	if guest:
		return await _auth.rest(HTTPClient.METHOD_POST, PATH_GUEST_RPC,
				{"p_install_id": install_id(), "p_row": row}, false, "return=minimal")
	return await _auth.rest(HTTPClient.METHOD_POST, PATH_BALANCE_LOGS, row, true, "return=minimal")


## Random id of this install, made on first use and kept in install_id_path. It names no player.
func install_id() -> String:
	if FileAccess.file_exists(install_id_path):
		var stored := FileAccess.get_file_as_string(install_id_path).strip_edges()
		if _is_uuid(stored):
			return stored
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex := bytes.hex_encode()
	var id := "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4),
			hex.substr(16, 4), hex.substr(20, 12)]
	DirAccess.make_dir_recursive_absolute(install_id_path.get_base_dir())
	var file := FileAccess.open(install_id_path, FileAccess.WRITE)
	if file == null:
		Log.warn("balance", "BalanceLogUpload: cannot write %s" % install_id_path)
	else:
		file.store_string(id)
		file.close()
	return id


static func _is_uuid(text: String) -> bool:
	var regex := RegEx.create_from_string("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")
	return regex.search(text) != null


## The queue comes back from JSON with every number as a float: the whole-number columns go out as
## ints, since Postgres refuses "3.0" for an int column.
static func _row_for_server(row: Dictionary) -> Dictionary:
	var result := row.duplicate()
	for key in ["seed", "waves_cleared"]:
		if result.has(key):
			result[key] = int(result[key])
	return result


## Runs still waiting, for every account and for guests.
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
