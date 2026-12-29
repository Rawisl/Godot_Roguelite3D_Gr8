extends Node
## Run scene for quick playtests: main.tscn plus the cheat panel (PageUp). Open it with F6.
## RunState starts a run by itself only inside res://main.tscn, so this root repeats its start
## steps in the same order: config in _enter_tree, then scene values, starter towers and run start.
## Progress made here is never written to the save, the cloud or the leaderboard; account sync
## answers offline while the scene is open.

const RUN_STATE_PATH := ^"Gameplay/RunState"
const CheatProfile := preload("res://tests/cheat_profile.gd")

## The account API used while this scene is open, so the cheated data in memory never reaches the
## cloud: the sync held back during the run would otherwise go out when the run ends.
class OfflineApi:
	extends RefCounted

	func pull_save() -> Dictionary:
		return {"ok": false, "error": AuthService.ERR_OFFLINE}

	func push_save(_revision: int, _device_id: String, _data: Dictionary) -> Dictionary:
		return {"ok": false, "conflict": false, "error": AuthService.ERR_OFFLINE}

var _real_sync_api: Variant


func _enter_tree() -> void:
	# The app state only knows main.tscn as a run, so set it by hand; otherwise Esc and the
	# end of the run would not work.
	GameState.current = GameState.AppState.RUN
	SaveManager.can_write = false
	# When this scene is the main scene (F6), its _enter_tree runs before the SaveManager autoload
	# is ready, so the save data is still empty and has no repository. Load it here so the run
	# config reads the real meta levels; SaveManager reloads it again in its own _ready.
	if SaveManager.repository == null:
		SaveManager.set_repository(LocalSaveRepository.new())
		SaveManager.load_save()
		SaveManager.can_write = false
	_use_profile()
	var run_state := _run_state()
	if run_state == null:
		return
	run_state.init_from_config(_run_config())


## Maps the account of this run has won before it (cheat_profile.gd); 0 keeps the account of the save.
func _maps_won() -> int:
	return 0


func _use_profile() -> void:
	if _maps_won() > 0:
		CheatProfile.apply(_maps_won())


## The config of the run this scene starts; a scene for another mode overrides it.
func _run_config() -> RunConfig:
	return RunLoader.take()


func _ready() -> void:
	_start_run.call_deferred()


func _exit_tree() -> void:
	# Drops every in-memory change of this run and restores the write flag of the real save.
	SaveManager.load_save()
	if _real_sync_api != null:
		SyncService.api = _real_sync_api
		_real_sync_api = null


func _start_run() -> void:
	# SaveManager._ready (F6) and load_save() both set can_write back to true, so block the
	# writes again now that every autoload is ready and before start_run() records the run.
	SaveManager.can_write = false
	# With F6 SaveManager._ready has read the save again since _enter_tree.
	_use_profile()
	if _maps_won() > 0:
		print("Cheat run: ", CheatProfile.describe())
	# Swapped here, not in _enter_tree: with F6 the SyncService autoload sets its api in _ready.
	_real_sync_api = SyncService.api
	SyncService.api = OfflineApi.new()
	var run_state := _run_state()
	if run_state == null:
		return
	run_state.apply_to_scene()
	run_state.start_run()


func _run_state() -> RunState:
	return get_node_or_null(RUN_STATE_PATH) as RunState
