extends Node
## One save per account and one for the guest: signing in, playing, signing out to the guest and
## signing up another account never hands one account's progress or best run to the next. Uses its
## own folder under user://, a fake account API and no network. Press F6 or run headless.

const ROOT := "user://test_account_saves"

## Same calls as AccountApi; answers an empty account and remembers what was pushed.
class FakeApi:
	extends RefCounted
	var pushes: Array[Dictionary] = []

	func pull_save() -> Dictionary:
		await (Engine.get_main_loop() as SceneTree).process_frame
		return {"ok": true, "revision": 0, "device_id": "", "data": {}}

	func push_save(revision: int, _device_id: String, data: Dictionary) -> Dictionary:
		await (Engine.get_main_loop() as SceneTree).process_frame
		pushes.append(data.duplicate(true))
		return {"ok": true, "conflict": false, "revision": revision}

var passes := 0
var fails := 0
var _fake := FakeApi.new()
var _prompts := 0


func _ready() -> void:
	# First, before GameState's deferred session restore runs: offline, the saved session of this
	# machine stays untouched, its save is not switched and nothing reaches the real leaderboard.
	var online := GameConfig.online_enabled
	GameConfig.online_enabled = false
	var original := {
		"repository": SaveManager.repository, "follows": SaveManager._follows_accounts,
		"owner": SaveManager.owner_id, "guest": SaveManager.guest_path, "accounts": SaveManager.accounts_dir,
		"api": SyncService.api, "prompt": SyncService.upload_prompt, "online": online,
	}
	# Let the restore run (it finds online off and stays a guest) before the save is swapped.
	await get_tree().process_frame
	await get_tree().process_frame
	_remove_tree(ROOT)
	SaveManager.guest_path = ROOT.path_join("guest.json")
	SaveManager.accounts_dir = ROOT.path_join("accounts")
	SaveManager.owner_id = ""
	SaveManager.set_repository(LocalSaveRepository.new(SaveManager.guest_path), true)
	SaveManager.load_save()
	SyncService.api = _fake
	SyncService.upload_prompt = func() -> Variant:
		_prompts += 1
		return true

	await test_guest_progress_goes_to_one_account_only()
	test_accounts_keep_their_own_saves()
	test_legacy_save_goes_to_the_restored_account()
	test_switch_waits_for_the_run()
	test_switch_during_a_coop_run()
	test_paths_stay_in_the_folder()

	AuthService._access_token = ""
	AuthService.user_id = ""
	SyncService.api = original.api
	SyncService.upload_prompt = original.prompt
	GameConfig.online_enabled = original.online
	SaveManager.guest_path = original.guest
	SaveManager.accounts_dir = original.accounts
	SaveManager.owner_id = original.owner
	SaveManager.set_repository(original.repository, original.follows)
	SaveManager.load_save()
	_remove_tree(ROOT)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


## The reported case: play as A, sign out, sign up B. B starts empty and gets nothing of A's.
func test_guest_progress_goes_to_one_account_only() -> void:
	_play(3)
	_sign_in("acct-a")
	assert_true(_runs() == 0, "a new account does not start on the guest save")
	await _sync()
	assert_true(_prompts == 1 and _fake.pushes.size() == 1, "an empty account asks to take the guest progress, then uploads it")
	assert_true(_runs() == 1 and _best() == 3, "the account now holds the guest's run")
	assert_true(not FileAccess.file_exists(SaveManager.guest_path), "the guest save is gone once it moved into the account")
	_play(18)
	assert_true(_best() == 18, "the account records its own run")

	_sign_out()
	assert_true(_runs() == 0 and _best() == 0, "signing out leaves the guest with an empty save, not the account's")

	_sign_in("acct-b")
	_fake.pushes.clear()
	await _sync()
	assert_true(_prompts == 1 and _fake.pushes.is_empty(), "a second account is not offered anything: the guest has no progress")
	assert_true(_runs() == 0 and _best() == 0, "the second account starts empty")
	AuthService._best_sent.clear()
	AuthService._pending_scores.clear()
	AuthService.queue_best_run()
	assert_true(AuthService._pending_scores.is_empty(), "the second account queues no best run")
	AuthService._pending_scores.clear()


func test_accounts_keep_their_own_saves() -> void:
	_sign_out()
	_sign_in("acct-a")
	assert_true(_best() == 18 and _runs() == 2, "signing back in to A brings back A's save")
	_sign_out()
	_play(5)
	_sign_in("acct-b")
	assert_true(_runs() == 0, "B does not see the guest's new run until it is uploaded")
	_sign_out()
	assert_true(_best() == 5, "the guest keeps its own run")


## Before saves had owners, the one file held whatever account was signed in. A session restored
## at boot takes it; a fresh sign-in leaves it to the guest.
func test_legacy_save_goes_to_the_restored_account() -> void:
	_sign_out()
	var envelope := {"save_version": SaveManager.SAVE_VERSION, "revision": 4,
		"data": {"profile": {"prestige_balance": 42}}}
	envelope["checksum"] = SaveChecksum.compute(envelope["data"])
	_write_json(SaveManager.guest_path, envelope)
	SaveManager.use_owner("acct-c", true)
	assert_true(int(SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"]) == 42,
		"a restored session takes the save written before owners")
	assert_true(not FileAccess.file_exists(SaveManager.guest_path), "the guest does not keep the claimed save")
	SaveManager.use_owner("")
	_write_json(SaveManager.guest_path, envelope)
	SaveManager.use_owner("acct-a", true)
	assert_true(_best() == 18 and FileAccess.file_exists(SaveManager.guest_path),
		"an account that already has a save leaves the old file alone")
	SaveManager.use_owner("")
	_play(1)
	SaveManager.use_owner("acct-d", true)
	assert_true(_runs() == 0, "a guest save written with an owner is never claimed")
	SaveManager.use_owner("")


func test_switch_waits_for_the_run() -> void:
	SaveManager.use_owner("acct-a")
	var app_state := GameState.current
	GameState.current = GameState.AppState.RUN
	SaveManager.use_owner("")
	assert_true(SaveManager.owner_id == "acct-a", "a sign-out during a run keeps the run on its save")
	GameState.current = GameState.AppState.RUN_END
	GameState.app_state_changed.emit(GameState.AppState.RUN_END, GameState.AppState.RUN)
	assert_true(SaveManager.owner_id == "" and _best() != 18, "the guest save loads once the run ends")
	GameState.current = app_state


## A co-op run keeps the account aside and puts it back as it closes, which is after the switch.
func test_switch_during_a_coop_run() -> void:
	for row: Array in [["", 7], ["acct-a", 999]]:
		SaveManager.use_owner(row[0])
		SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"] = row[1]
		SaveManager.save_now()
	var app_state := GameState.current
	GameState.current = GameState.AppState.RUN
	CoopMode.start(CoopMode.Role.CLIENT)
	SaveManager.use_owner("")
	GameState.current = GameState.AppState.MAIN_MENU
	GameState.app_state_changed.emit(GameState.AppState.MAIN_MENU, GameState.AppState.RUN)
	# What the run still marks as it is taken down.
	SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"] = 5
	SaveManager.save_now()
	CoopMode.stop()
	assert_true(SaveManager.owner_id == "" and _prestige() == 7, "the guest has its own save after a co-op run of the account (%d)" % _prestige())
	SaveManager.save_now()
	SaveManager.use_owner("acct-a")
	assert_true(_prestige() == 999, "the account still has its own (%d)" % _prestige())
	SaveManager.use_owner("")
	assert_true(_prestige() == 7, "and so does the guest's file (%d)" % _prestige())
	GameState.current = app_state


func _prestige() -> int:
	return int(SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"])


func test_paths_stay_in_the_folder() -> void:
	for odd in ["../../escape", "a/b", "..", "x.json"]:
		var path := SaveManager.save_path_for(odd)
		assert_true(path.begins_with(SaveManager.accounts_dir + "/") and not path.contains(".."),
			"account id '%s' stays inside the accounts folder" % odd)


func _sign_in(user_id: String) -> void:
	AuthService._access_token = "test-token"
	AuthService.user_id = user_id
	SaveManager.use_owner(user_id)


func _sign_out() -> void:
	AuthService._access_token = ""
	AuthService.user_id = ""
	SaveManager.use_owner("")


func _play(waves: int) -> void:
	SaveManager._run_recorded = false
	SaveManager.record_run_end({"start_wave": 1, "waves_cleared": waves, "run_elapsed": 30.0 * waves,
		"run_seed": waves, "prestige_gain": 1})


func _sync() -> void:
	SyncService._declined_user = ""
	await SyncService.request_sync()


func _runs() -> int:
	return int(SaveManager.get_section(SaveManager.PROFILE)["stats"]["total_runs"])


func _best() -> int:
	return int(SaveManager.get_section(SaveManager.PROFILE)["best_run"].get("waves_cleared", 0))


func _write_json(path: String, value: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(value))
	file.close()


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(path)
