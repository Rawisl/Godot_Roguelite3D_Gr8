extends Node
## BalanceLogUpload against a fake AuthService: who sends, what goes out, and what waits.

const PENDING := "user://balance_logs/_test_pending.jsonl"
const INSTALL_ID := "user://balance_logs/_test_install_id"


## Stands in for AuthService: a session that can be switched, and a REST call that can fail.
class FakeAuth:
	extends Node

	var available := true
	var user_id := ""
	var fail := false
	var posts: Array[Dictionary] = []

	func is_available() -> bool:
		return available

	func is_signed_in() -> bool:
		return user_id != ""

	func rest(method: int, path: String, body: Variant = null, signed_in: bool = true, prefer: String = "") -> Dictionary:
		await get_tree().process_frame
		if fail:
			return {"ok": false, "error": &"NETWORK", "status": 0}
		posts.append({"method": method, "path": path, "body": body, "prefer": prefer, "user": user_id,
			"signed_in": signed_in})
		return {"ok": true}


var passes := 0
var fails := 0
var _auth: FakeAuth


func _ready() -> void:
	_auth = FakeAuth.new()
	add_child(_auth)
	await test_guest_off_sends_nothing()
	await test_guest_run_goes_out_from_the_main_scene()
	await test_guest_run_goes_out()
	await test_install_id_stays()
	await test_guest_run_goes_out_under_any_account()
	await test_guest_failure_keeps_the_run()
	await test_queue_keeps_the_newest()
	await test_run_queued_while_sending_stays()
	await test_run_sent_after_the_scene_is_gone()
	await test_signed_in_run_goes_out()
	await test_failure_keeps_the_run()
	await test_runs_wait_for_their_account()
	await test_backend_off()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(INSTALL_ID))
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] ", label)
	else:
		fails += 1
		printerr("[FAIL] ", label)


func _upload(guests: bool = true) -> BalanceLogUpload:
	var upload := BalanceLogUpload.new(_auth)
	upload.pending_path = PENDING
	upload.install_id_path = INSTALL_ID
	upload.send_guests = guests
	return upload


func _reset(user: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING))
	_auth.user_id = user
	_auth.fail = false
	_auth.available = true
	_auth.posts.clear()


func _run(waves: int) -> Dictionary:
	return {"source": "player", "version": "0.9.1", "seed": 42, "result": "FORTRESS_DESTROYED",
		"waves_cleared": waves, "waves": [{"wave": 1, "gold_earned": 175.0}]}


func test_guest_off_sends_nothing() -> void:
	_reset("")
	var upload := _upload(false)
	assert_true(not upload.queue(_run(10)), "With guests off a guest's run is not queued")
	assert_true(upload.pending_count() == 0, "Nothing waits for a guest with guests off")
	assert_true(not BalanceLogUpload.new(_auth).send_guests, "Guests are off in a single scene run from the editor")


func test_guest_run_goes_out_from_the_main_scene() -> void:
	_reset("")
	assert_true(not GameState.opened_from_main_scene, "A test scene does not count as the main scene")
	GameState.opened_from_main_scene = true
	var upload := BalanceLogUpload.new(_auth)
	GameState.opened_from_main_scene = false
	upload.pending_path = PENDING
	upload.install_id_path = INSTALL_ID
	var run := _run(7)
	assert_true(upload.queue(run), "A guest's run is queued in a game opened on the main scene")
	var sent: int = await upload.flush()
	var body: Dictionary = _auth.posts[0]["body"] if not _auth.posts.is_empty() else {}
	var row: Dictionary = body.get("p_row", {})
	assert_true(sent == 1 and JSON.stringify(row.get("run")) == JSON.stringify(JSON.parse_string(JSON.stringify(run))),
		"It goes out with the whole run")


func test_guest_run_goes_out() -> void:
	_reset("")
	var upload := _upload()
	assert_true(upload.queue(_run(12)), "A guest's run is queued")
	var sent: int = await upload.flush()
	assert_true(sent == 1 and upload.pending_count() == 0, "The guest's run goes out and leaves the queue")
	var post: Dictionary = _auth.posts[0] if not _auth.posts.is_empty() else {}
	var body: Dictionary = post.get("body", {})
	var row: Dictionary = body.get("p_row", {})
	assert_true(post.get("path", "") == BalanceLogUpload.PATH_GUEST_RPC and post.get("method", -1) == HTTPClient.METHOD_POST,
		"It is a POST to the guest function")
	assert_true(post.get("signed_in", true) == false, "It goes out without an account")
	assert_true(BalanceLogUpload._is_uuid(str(body.get("p_install_id", ""))), "It carries a random install id")
	assert_true(int(row.get("waves_cleared", -1)) == 12 and row.get("run") is Dictionary
		and typeof(row.get("seed")) == TYPE_INT and typeof(row.get("waves_cleared")) == TYPE_INT,
		"The row carries the summary columns as whole numbers and the whole run")
	assert_true(not row.has("user_id"), "The guest row names no account")


func test_install_id_stays() -> void:
	_reset("")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(INSTALL_ID))
	var first := _upload().install_id()
	var again := _upload().install_id()
	assert_true(BalanceLogUpload._is_uuid(first) and first == again, "The install id is made once and kept")
	var file := FileAccess.open(INSTALL_ID, FileAccess.WRITE)
	file.store_string("not an id")
	file.close()
	var fresh := _upload().install_id()
	assert_true(BalanceLogUpload._is_uuid(fresh) and fresh != first, "A broken install id file is replaced")


func test_guest_run_goes_out_under_any_account() -> void:
	_reset("")
	var upload := _upload()
	upload.queue(_run(4))
	_auth.user_id = "user-a"
	upload.queue(_run(9))
	_auth.user_id = "user-b"
	var sent: int = await upload.flush()
	assert_true(sent == 1 and upload.pending_count() == 1,
		"A guest run goes out after someone signed in, the other account's run waits")
	assert_true(_auth.posts[0]["path"] == BalanceLogUpload.PATH_GUEST_RPC, "The run that went out is the guest's")


func test_guest_failure_keeps_the_run() -> void:
	_reset("")
	var upload := _upload()
	upload.queue(_run(2))
	_auth.fail = true
	var sent: int = await upload.flush()
	assert_true(sent == 0 and upload.pending_count() == 1, "With no connection the guest's run waits")
	_auth.available = false
	sent = await upload.flush()
	assert_true(sent == 0 and upload.pending_count() == 1, "With the backend off nothing is tried")
	_auth.available = true
	_auth.fail = false
	sent = await upload.flush()
	assert_true(sent == 1 and upload.pending_count() == 0, "It goes out on a later try")


func test_queue_keeps_the_newest() -> void:
	_reset("")
	var upload := _upload()
	for i in BalanceLogUpload.MAX_PENDING + 5:
		upload.queue(_run(i))
	assert_true(upload.pending_count() == BalanceLogUpload.MAX_PENDING, "The queue holds at most MAX_PENDING runs")
	_auth.fail = false
	await upload.flush()
	assert_true(int(_auth.posts[0]["body"]["p_row"]["waves_cleared"]) == 5, "The oldest runs are the ones dropped")


func test_run_queued_while_sending_stays() -> void:
	_reset("")
	var upload := _upload()
	upload.queue(_run(1))
	upload.flush()  # waits on the fake request
	upload.queue(_run(2))
	var second: int = await upload.flush()
	assert_true(second == 0, "A second flush while one is sending sends nothing")
	for i in 3:
		await get_tree().process_frame
	assert_true(_auth.posts.size() == 1 and upload.pending_count() == 1,
		"A run queued while sending is kept for the next send")


## The run scene, and the recorder that holds the upload with it, is freed right after the run ends.
func test_run_sent_after_the_scene_is_gone() -> void:
	_reset("")
	var upload := _upload()
	upload.queue(_run(30))
	upload.flush()  # waits on the fake request
	upload = null
	var next_run := _upload()
	assert_true(await next_run.flush() == 0, "The next run's recorder sends nothing while the last one is still sending")
	for i in 3:
		await get_tree().process_frame
	assert_true(_auth.posts.size() == 1 and next_run.pending_count() == 0, "The run leaves the queue although its recorder is gone")
	await next_run.flush()
	assert_true(_auth.posts.size() == 1, "So it goes out only once")


func test_signed_in_run_goes_out() -> void:
	_reset("user-a")
	var upload := _upload()
	assert_true(upload.queue(_run(17)), "A signed-in player's run is queued")
	var sent: int = await upload.flush()
	assert_true(sent == 1 and upload.pending_count() == 0, "The queued run goes out and leaves the queue")
	var post: Dictionary = _auth.posts[0] if not _auth.posts.is_empty() else {}
	var body: Dictionary = post.get("body", {})
	assert_true(post.get("path", "") == BalanceLogUpload.PATH_BALANCE_LOGS and post.get("method", -1) == HTTPClient.METHOD_POST,
		"It is a POST to the balance_logs table")
	assert_true(int(body.get("waves_cleared", -1)) == 17 and str(body.get("result", "")) == "FORTRESS_DESTROYED"
		and int(body.get("seed", 0)) == 42 and body.get("run") is Dictionary,
		"The row carries the summary columns and the whole run")
	assert_true(not body.has("user_id"), "The row leaves user_id to the server's auth.uid()")
	# The queue is read back from JSON, where every number is a float; whole-number columns must go out
	# as ints, or Postgres refuses "3.0" for an int column.
	assert_true(typeof(body.get("seed")) == TYPE_INT and typeof(body.get("waves_cleared")) == TYPE_INT,
		"seed and waves_cleared go out as whole numbers")


func test_failure_keeps_the_run() -> void:
	_reset("user-a")
	var upload := _upload()
	upload.queue(_run(5))
	upload.queue(_run(6))
	_auth.fail = true
	var sent: int = await upload.flush()
	assert_true(sent == 0 and upload.pending_count() == 2, "A failed send keeps every run")
	_auth.fail = false
	sent = await upload.flush()
	assert_true(sent == 2 and upload.pending_count() == 0, "They go out once the connection is back")
	assert_true(int(_auth.posts[0]["body"]["waves_cleared"]) == 5, "Runs go out in the order they ended")


func test_runs_wait_for_their_account() -> void:
	_reset("user-a")
	var upload := _upload()
	upload.queue(_run(8))
	_auth.user_id = "user-b"
	var sent: int = await upload.flush()
	assert_true(sent == 0 and upload.pending_count() == 1, "Another account does not send a run that is not its own")
	_auth.user_id = "user-a"
	sent = await upload.flush()
	assert_true(sent == 1 and _auth.posts[-1]["user"] == "user-a", "The run goes out when its account signs in again")


func test_backend_off() -> void:
	_reset("user-a")
	_auth.available = false
	var upload := _upload()
	assert_true(not upload.queue(_run(3)), "Nothing is queued with the backend off")
