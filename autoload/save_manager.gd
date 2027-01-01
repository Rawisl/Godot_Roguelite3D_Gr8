extends Node
## The only entry point for player progress. Other systems read and change
## get_section() dictionaries, then call save(); nobody else touches save files.
## Run progress, run start, run end and the tutorial go through record_* / mark_tutorial_done(); Boot settles a run left in progress with recover_interrupted_run().
##
## Missing fields fall back to DEFAULT_DATA, unknown fields are kept and written back.
## The main file, then a leftover .tmp, then the .bak are tried in turn. A save from a newer
## game version, or one where every copy is unreadable, is never overwritten: the game runs
## on defaults in memory and save() refuses until the file is fixed (an unreadable save can
## be replaced with start_new_save()).

signal save_loaded

const SAVE_VERSION := 1

## Value recover_interrupted_run() returns when it settled nothing.
const NO_RECOVERY := -1

const PROFILE := &"profile"
const META := &"meta"
const RUN_FLAG := &"run_flag"
const FLAGS := &"flags"

const REASON_VERSION_TOO_NEW := &"VERSION_TOO_NEW"
const REASON_CORRUPT := &"CORRUPT"
const REASON_WRITE_BLOCKED := &"WRITE_BLOCKED"
const REASON_WRITE_ERROR := &"WRITE_ERROR"

const SOURCE_DEFAULTS := &"DEFAULTS"
## Each account keeps its own save under this folder; the guest keeps LocalSaveRepository.DEFAULT_PATH.
const ACCOUNTS_DIR := "user://accounts"
## States during which save() is held back so a write never costs a combat frame.
const COMBAT_STATES: Array[StringName] = [&"COMBAT", &"BOSS_COMBAT"]
const SOURCE_NAMES := {
	SaveRepository.Source.MAIN: &"MAIN",
	SaveRepository.Source.TEMP: &"TEMP",
	SaveRepository.Source.BACKUP: &"BACKUP",
}

## Shape of "data" in endlesswar_save.json. unlocked_starts is not stored, it comes from max_wave_cleared.
const DEFAULT_DATA := {
	"profile": {
		"prestige_balance": 0,
		"max_wave_cleared": 0,
		"best_by_start": {},
		# Best wave of the modes that are not ranked, by GameModeData id. The fields around it are the endless mode's.
		"best_by_mode": {},
		# Best run from wave 1 (waves_cleared, run_elapsed, run_seed). Lets a guest's record reach the leaderboard after sign-in.
		"best_run": {},
		"stats": {"total_runs": 0, "total_kills": 0, "bosses_defeated": 0},
	},
	"meta": {
		"levels": {"FORT_HP": 0, "GOLD_PCT": 0, "CMD_HP": 0, "EMG_REPAIR": 0, "CMD_LEVEL_CAP": 0},
		"unlocks": {},
		"buff_stock": {},
		# Skill card collection (SkillCollection): card id -> {"level", "shards"}, the cards taken into a run
		# (empty = the starter cards) and the chests not opened yet by chest id.
		"cards": {},
		"skill_pool": [],
		"chests": {},
	},
	"run_flag": {
		"run_in_progress": false,
		"mode": "endless",
		"start_wave": 1,
		"start_mult": 1.0,
		"waves_cleared": 0,
		"prestige_pending": 0,
	},
	"flags": {"tutorial_done": false, "training_unlocked": false, "lessons_done": [], "beginner_done": false, "campaign_done": false, "smithy_news": false, "map_news": false, "update_log_skipped": ""},
}

## Copy the current data came from: &"MAIN", &"TEMP", &"BACKUP" or SOURCE_DEFAULTS.
var loaded_from: StringName = SOURCE_DEFAULTS
## Why the last load_save() refused the stored copies: &"" when it did not,
## REASON_CORRUPT or REASON_VERSION_TOO_NEW.
var load_failure: StringName = &""

var repository: SaveRepository
var data: Dictionary = {}
## Account the loaded save belongs to, "" for the guest save. Written into every envelope.
var owner_id: String = ""
## Account to switch to once the run being played ends; null when none waits.
var _pending_owner: Variant = null
## True while the storage is the game's own save files, which use_owner swaps per account.
var _follows_accounts: bool = false
## Where the guest save and the account saves live; tests point them at their own folder.
var guest_path: String = LocalSaveRepository.DEFAULT_PATH
var accounts_dir: String = ACCOUNTS_DIR
## False after a newer-version or unreadable save was found, so it is not overwritten.
var can_write: bool = true

## Envelope metadata and unknown fields preserved across successful writes.
var _envelope_extras: Dictionary = {}
## True between state_changed(COMBAT / BOSS_COMBAT) and the next state outside combat.
var _in_combat: bool = false
## A save() was held back during combat and still has to be written.
var _save_pending: bool = false
var _request_queued: bool = false
## True after applying this run's result to the profile, even if its write needs a retry.
var _run_recorded: bool = false
var _run_end_summary: Dictionary = {}
var _saved_run_end_summary: Dictionary = {}
## True once recover_interrupted_run() ran in this session, so a later call never settles the run being played.
var _recovery_checked: bool = false
## The account as it stood when hold() was called; empty while saves are written as usual.
var _held: Dictionary = {}

func _ready() -> void:
	set_repository(LocalSaveRepository.new(guest_path), true)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.run_ended.connect(_on_run_ended)
	# abandon_run() can end a run without run_ended, so leaving RUN also ends combat.
	GameState.app_state_changed.connect(_on_app_state_changed)
	load_save()

## A save held back during combat would be lost when the game closes, so write it now.
## The window close request comes first (all listeners still alive); _exit_tree covers
## get_tree().quit(). Clearing _save_pending makes the second call a no-op.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_flush_on_quit()

func _exit_tree() -> void:
	_flush_on_quit()

## Swaps the storage (cloud, test double). Call load_save() afterwards to read from it.
## Only the game's own files follow the account (use_owner); a storage set from outside stays put.
func set_repository(new_repository: SaveRepository, follows_accounts: bool = false) -> void:
	repository = new_repository
	_follows_accounts = follows_accounts

## Reads the repository into data. Returns OK also when there is no save yet.
func load_save() -> Error:
	_run_end_summary = {}
	_saved_run_end_summary = {}
	data = DEFAULT_DATA.duplicate(true)
	_envelope_extras = {}
	can_write = true
	loaded_from = SOURCE_DEFAULTS
	load_failure = &""
	_save_pending = false
	var found_any := false
	for source: SaveRepository.Source in [SaveRepository.Source.MAIN,
			SaveRepository.Source.TEMP, SaveRepository.Source.BACKUP]:
		var envelope := repository.load_source(source)
		var source_name: StringName = SOURCE_NAMES[source]
		if repository.last_error == ERR_FILE_NOT_FOUND:
			continue
		found_any = true
		if repository.last_error != OK:
			push_warning("SaveManager: %s copy cannot be read (error %d)" % [source_name, repository.last_error])
			continue
		var version: Variant = envelope.get("save_version")
		if not (version is int or version is float) or int(version) < 1:
			push_warning("SaveManager: %s copy has a missing or invalid save_version" % source_name)
			continue
		if int(version) > SAVE_VERSION:
			# A newer game wrote it: do not fall back to an older copy that would hide it.
			return _refuse_save(REASON_VERSION_TOO_NEW,
					"save_version %d is newer than supported %d" % [int(version), SAVE_VERSION])
		if not envelope.has("checksum"):
			push_warning("SaveManager: %s copy has no checksum, accepted" % source_name)
		elif not SaveChecksum.matches(envelope):
			push_warning("SaveManager: %s copy checksum does not match, skipped" % source_name)
			continue

		var stored: Variant = envelope.get("data", {})
		if stored is Dictionary:
			data = _merge_defaults(stored, DEFAULT_DATA)
		else:
			push_warning("SaveManager: 'data' is not an object, using defaults")
		_clamp_values(data)
		_envelope_extras = envelope.duplicate(true)
		_envelope_extras.erase("save_version")
		_envelope_extras.erase("data")
		# A copied old checksum would no longer match once data changes; _write() computes a new one.
		_envelope_extras.erase("checksum")
		loaded_from = source_name
		# A temp that could not be promoted may be the only good copy: keep it.
		if source == SaveRepository.Source.TEMP and repository.promote_temp() != OK:
			push_warning("SaveManager: could not promote the temp copy to the main file")
		else:
			repository.discard_temp()
		save_loaded.emit()
		return OK
	if not found_any:
		save_loaded.emit()
		return OK
	return _refuse_save(REASON_CORRUPT, "no readable save copy")

## Writes data through the repository. On failure data stays in memory so the caller can retry.
## During combat the write is held back until combat ends and this returns ERR_BUSY.
func save() -> Error:
	if not can_write:
		EventBus.save_failed.emit(REASON_WRITE_BLOCKED)
		return ERR_UNAVAILABLE
	if _in_combat:
		_save_pending = true
		return ERR_BUSY
	return _write()

## Writes immediately, even during combat, for moments where a held-back write is not acceptable.
func save_now() -> Error:
	if not can_write:
		EventBus.save_failed.emit(REASON_WRITE_BLOCKED)
		return ERR_UNAVAILABLE
	var error := _write()
	if error == OK:
		_save_pending = false
	return error

## Run flag at the start of a run. Called by RunLoading.
func record_run_start(start_wave: int, start_mult: float, mode: StringName = GameModeData.ENDLESS) -> Error:
	_run_end_summary = {}
	_saved_run_end_summary = {}
	_mark_run_in_progress(start_wave, start_mult, start_wave - 1, 0, mode)
	_run_recorded = false
	return save()

## Wave start and boss death: writes the run flag right away, even though combat has not ended.
## Refused once the run is recorded, so a late event cannot mark a finished run as in progress.
func record_run_progress(waves_cleared: int, prestige_pending: int, start_wave: int, start_mult: float,
		mode: StringName = GameModeData.ENDLESS) -> Error:
	if _run_recorded:
		return ERR_ALREADY_EXISTS
	_mark_run_in_progress(start_wave, start_mult, waves_cleared, prestige_pending, mode)
	if not can_write:
		# The data stays in memory; a blocked save is not reported again on every wave.
		return ERR_UNAVAILABLE
	return save_now()

## Run end: adds the run to the profile once and writes right away, also during combat.
func record_run_end(summary: Dictionary) -> Error:
	if summary.is_empty():
		push_warning("SaveManager: run end without a summary, profile unchanged")
		return ERR_INVALID_PARAMETER
	if _run_recorded:
		return ERR_ALREADY_EXISTS
	var profile := get_section(PROFILE)
	var stats: Dictionary = profile["stats"]
	_add_run_to_profile(int(summary.get("start_wave", 1)), int(summary.get("waves_cleared", 0)), int(summary.get("prestige_gain", 0)),
			StringName(summary.get("mode", GameModeData.ENDLESS)))
	_update_best_run(profile, summary)
	stats["total_runs"] = int(stats["total_runs"]) + 1
	stats["total_kills"] = int(stats["total_kills"]) + int(summary.get("run_kills", 0))
	stats["bosses_defeated"] = int(stats["bosses_defeated"]) + int(summary.get("run_bosses_defeated", 0))
	var run_chests: Variant = summary.get("chests", {})
	if run_chests is Dictionary:
		for chest_id in run_chests:
			SkillCollection.add_chests(get_section(META), StringName(chest_id), int(run_chests[chest_id]))
	get_section(RUN_FLAG)["run_in_progress"] = false
	_run_recorded = true
	_run_end_summary = summary.duplicate(true)
	var error := save_now()
	EventBus.prestige_balance_changed.emit(int(profile["prestige_balance"]))
	return error

## Start of the game, before the main menu: a run that was still in progress when the game
## closed is settled as abandoned from the last run flag write, without the unfinished wave's
## buffer. Returns the prestige gained, or NO_RECOVERY when nothing was settled.
func recover_interrupted_run() -> int:
	if _recovery_checked:
		return NO_RECOVERY
	_recovery_checked = true
	if not can_write:
		return NO_RECOVERY
	var run_flag := get_section(RUN_FLAG)
	if run_flag["run_in_progress"] != true:
		return NO_RECOVERY
	var start_wave := int(run_flag["start_wave"])
	var start_mult := float(run_flag["start_mult"])
	var waves_cleared := int(run_flag["waves_cleared"])
	var pending := int(run_flag["prestige_pending"])
	var gain := PrestigeCalc.prestige_gain(pending, 0, start_mult)
	_add_run_to_profile(start_wave, waves_cleared, gain, StringName(run_flag.get("mode", GameModeData.ENDLESS)))
	run_flag["run_in_progress"] = false
	# A failed write is reported by _write(); the result stays in memory for the next successful save.
	save_now()
	EventBus.prestige_balance_changed.emit(int(get_section(PROFILE)["prestige_balance"]))
	EventBus.run_recovered.emit(gain)
	return gain

## Adds a finished or settled run to the profile records: prestige, best wave overall and per start wave.
## A mode with its own rules keeps its best wave apart, so it never passes for an endless record.
func _add_run_to_profile(start_wave: int, waves_cleared: int, prestige_gain: int, mode: StringName) -> void:
	var profile := get_section(PROFILE)
	var best_by_start: Dictionary = profile["best_by_start"]
	var start_key := str(start_wave)
	profile["prestige_balance"] = int(profile["prestige_balance"]) + maxi(0, prestige_gain)
	if mode != GameModeData.ENDLESS:
		profile.get_or_add("best_by_mode", {})[String(mode)] = maxi(best_wave(mode, start_wave), waves_cleared)
		return
	profile["max_wave_cleared"] = maxi(int(profile["max_wave_cleared"]), waves_cleared)
	best_by_start[start_key] = maxi(int(best_by_start.get(start_key, 0)), waves_cleared)

## Saved best wave of a mode, 0 without one. Only the endless mode keeps it per start wave.
func best_wave(mode: StringName, start_wave: int) -> int:
	var endless := mode == GameModeData.ENDLESS
	var best: Variant = get_section(PROFILE).get("best_by_start" if endless else "best_by_mode", {})
	return int((best as Dictionary).get(str(start_wave) if endless else String(mode), 0)) if best is Dictionary else 0

## Keeps the best endless run that began at wave 1: more waves first, then the shorter time. The time is kept
## in whole milliseconds (run_elapsed_ms): the server reads every number of a save as a whole count.
## A best run of another game_version was measured by other rules and counts as none.
func _update_best_run(profile: Dictionary, summary: Dictionary) -> void:
	if StringName(summary.get("mode", GameModeData.ENDLESS)) != GameModeData.ENDLESS:
		return
	if int(summary.get("start_wave", 1)) != 1 or not summary.has_all(["waves_cleared", "run_elapsed", "run_seed"]):
		return
	var waves := int(summary["waves_cleared"])
	var elapsed := float(summary["run_elapsed"])
	if waves <= 0 or not is_finite(elapsed) or elapsed < 0.0:
		return
	var elapsed_ms := roundi(elapsed * 1000.0)
	var best: Variant = profile.get("best_run", {})
	if best is Dictionary and best.get("game_version") == GameConfig.game_version:
		var best_waves := int(best.get("waves_cleared", 0))
		if waves < best_waves or (waves == best_waves and elapsed_ms >= int(best.get("run_elapsed_ms", 9223372036854775807))):
			return
	profile["best_run"] = {"waves_cleared": waves, "run_elapsed_ms": elapsed_ms, "run_seed": summary["run_seed"],
		"game_version": GameConfig.game_version}

## Correlates a score with a successful local write, independent of later save failures.
func is_run_end_saved(summary: Dictionary) -> bool:
	return not summary.is_empty() and summary == _saved_run_end_summary

## The required lesson of the tutorial is done: the real run opens. Emits tutorial_completed only
## when the flag changes.
func mark_tutorial_done() -> Error:
	var flags := get_section(FLAGS)
	if flags["tutorial_done"]:
		return OK
	flags["tutorial_done"] = true
	var error := save()
	EventBus.tutorial_completed.emit()
	return error

## The tutorial was played to its end: the training room opens in the menu.
func mark_training_unlocked() -> Error:
	var flags := get_section(FLAGS)
	if bool(flags.get("training_unlocked", false)):
		return OK
	flags["training_unlocked"] = true
	return save()

## A tutorial lesson played to its end (TutorialService.LESSONS id).
func mark_lesson_done(id: StringName) -> Error:
	var flags := get_section(FLAGS)
	var done: Variant = flags.get("lessons_done", [])
	if not done is Array:
		done = []
	if String(id) in done:
		return OK
	done.append(String(id))
	flags["lessons_done"] = done
	return save()

## The guided waves of the beginner run are cleared: Play opens the real run from now on. It teaches
## what lesson 1 does, so the lesson board and the training room open with it.
func mark_beginner_done() -> Error:
	var flags := get_section(FLAGS)
	if bool(flags.get("beginner_done", false)):
		return OK
	flags["beginner_done"] = true
	mark_lesson_done(TutorialService.LESSONS[0].id)
	mark_training_unlocked()
	mark_tutorial_done()
	return save()

## The campaign was won: the other modes open. Written at once, so closing the game during the
## closing film does not lose it.
func mark_campaign_done() -> Error:
	var flags := get_section(FLAGS)
	if bool(flags.get("campaign_done", false)):
		return OK
	flags["campaign_done"] = true
	# The menu tells once that the smithy is open now.
	flags["smithy_news"] = true
	# The map of the menu shows once how the other sites open.
	flags["map_news"] = true
	return save_now()

func has_smithy_news() -> bool:
	return bool(get_section(FLAGS).get("smithy_news", false))

func mark_smithy_news_read() -> Error:
	get_section(FLAGS)["smithy_news"] = false
	return save()

func has_map_news() -> bool:
	return bool(get_section(FLAGS).get("map_news", false))

func mark_map_news_read() -> Error:
	get_section(FLAGS)["map_news"] = false
	return save()

func is_lesson_done(id: StringName) -> bool:
	var done: Variant = get_section(FLAGS).get("lessons_done", [])
	return done is Array and String(id) in done

func has_read_update_section(key: String) -> bool:
	return get_section(FLAGS).get("update_log_read", {}).has(key)

func mark_update_section_read(key: String) -> void:
	if has_read_update_section(key):
		return
	get_section(FLAGS).get_or_add("update_log_read", {})[key] = true
	request_save()

## Encyclopedia pages already opened by themselves for this account ("group/item").
func has_seen_guide_page(key: String) -> bool:
	return get_section(FLAGS).get("guide_seen", {}).has(key)

## Persist a completion checkpoint even if the player exits before combat ends.
func mark_guide_page_seen(key: String, immediate := false) -> void:
	if has_seen_guide_page(key):
		return
	get_section(FLAGS).get_or_add("guide_seen", {})[key] = true
	if immediate:
		save_now()
	else:
		request_save()

## Version the player ticked "do not show again" for in the update log. Empty = not skipped.
func get_update_log_skipped() -> String:
	return String(get_section(FLAGS).get("update_log_skipped", ""))

## Empty clears the tick. Writes only when the value changes.
func set_update_log_skipped(version: String) -> Error:
	var flags := get_section(FLAGS)
	if flags.get("update_log_skipped", "") == version:
		return OK
	flags["update_log_skipped"] = version
	return save()

## From here to release() nothing reaches the account: a co-op run counts for nobody, and whatever it marks
## on the way (a run in progress, pages of the encyclopedia) is forgotten again.
func hold() -> void:
	if not _held.is_empty():
		return
	_flush_pending()
	_held = {"data": data.duplicate(true), "recorded": _run_recorded, "end": _run_end_summary, "saved_end": _saved_run_end_summary}


func release() -> void:
	if _held.is_empty():
		return
	data = _held["data"]
	_run_recorded = _held["recorded"]
	_run_end_summary = _held["end"]
	_saved_run_end_summary = _held["saved_end"]
	_save_pending = false
	var was_synced: bool = _held.get("synced", false)
	_held = {}
	if was_synced:
		_tell_synced()


## Asks for a save without blocking: requests made in the same frame become one write of the latest data.
func request_save() -> void:
	if _request_queued:
		return
	_request_queued = true
	_flush_request.call_deferred()

## Replaces an unreadable save with defaults and keeps the broken copies aside (.corrupt, .corrupt.tmp, .corrupt.bak).
## Refused unless the last load_save() found every copy unreadable.
func start_new_save() -> Error:
	if load_failure != REASON_CORRUPT:
		push_warning("SaveManager: start_new_save() only applies to an unreadable save")
		return ERR_UNAVAILABLE
	repository.quarantine()
	data = DEFAULT_DATA.duplicate(true)
	_envelope_extras = {}
	can_write = true
	load_failure = &""
	loaded_from = SOURCE_DEFAULTS
	_save_pending = false
	var error := _write()
	# data was replaced, so listeners have to read get_section() again.
	save_loaded.emit()
	return error

## Where the save of an account lives; "" is the guest save. Ids that are not plain uuids fall
## back to a hash so they can never leave the accounts folder.
func save_path_for(user_id: String) -> String:
	if user_id.is_empty():
		return guest_path
	var safe := user_id if user_id.is_valid_filename() and not user_id.contains(".") else user_id.sha256_text()
	return accounts_dir.path_join(safe).path_join("endlesswar_save.json")

## Loads the save of an account ("" for the guest) in place of the current one, so signing out
## never leaves one account's progress to the guest or to the next account. A save held back
## is written first. During a run the switch waits until the run ends, so the run is recorded in
## the save it started on. claim_legacy: a save from before saves had owners, found on a session
## restored at boot, was played on that account and moves to it.
func use_owner(user_id: String, claim_legacy: bool = false) -> void:
	if not _follows_accounts:
		owner_id = user_id
		return
	if GameState.current == GameState.AppState.RUN:
		_pending_owner = user_id if user_id != owner_id else null
		return
	_pending_owner = null
	var loaded := repository as LocalSaveRepository
	if user_id == owner_id and loaded != null and loaded.path == save_path_for(user_id):
		return
	# What a co-op run keeps aside is the old account's: it goes back first, and the new one's is kept in its place.
	var was_held := not _held.is_empty()
	release()
	if _save_pending and can_write:
		_save_pending = false
		_write()
	var path := save_path_for(user_id)
	if claim_legacy and not user_id.is_empty():
		_claim_legacy_guest_save(path)
	set_repository(LocalSaveRepository.new(path), true)
	owner_id = user_id
	load_save()
	if was_held:
		hold()
	EventBus.prestige_balance_changed.emit(int(get_section(PROFILE)["prestige_balance"]))

## The guest file without an owner field was written before saves had owners. When a session
## restored at boot finds it and the account has no save of its own yet, it was that account's.
func _claim_legacy_guest_save(account_path: String) -> void:
	if FileAccess.file_exists(account_path):
		return
	var guest := LocalSaveRepository.new(guest_path)
	var envelope := guest.load_source(SaveRepository.Source.MAIN)
	if guest.last_error != OK or envelope.has("owner"):
		return
	DirAccess.make_dir_recursive_absolute(account_path.get_base_dir())
	if DirAccess.copy_absolute(guest.path, account_path) == OK:
		_remove_guest_files()

## The guest save as stored, merged with the defaults; {} when there is none or it cannot be read.
func read_guest_data() -> Dictionary:
	if owner_id.is_empty():
		return data
	var guest := LocalSaveRepository.new(guest_path)
	var envelope := guest.load_source(SaveRepository.Source.MAIN)
	var stored: Variant = envelope.get("data")
	if guest.last_error != OK or not stored is Dictionary or not SaveChecksum.matches(envelope):
		return {}
	return _merge_defaults(stored, DEFAULT_DATA)

## Moves the guest's progress into the account save that is loaded (an account with nothing of
## its own yet) and removes the guest save, so the same progress can never go to a second account.
func adopt_guest_data() -> Error:
	if owner_id.is_empty():
		return ERR_UNAVAILABLE
	var guest := read_guest_data()
	if guest.is_empty():
		return ERR_FILE_NOT_FOUND
	var previous := data
	data = data.duplicate(true)
	for section in AccountApi.data_for_sync({}):
		data[section] = guest[section].duplicate(true)
	_clamp_values(data)
	var error := save_now()
	if error != OK:
		data = previous
		return error
	_remove_guest_files()
	save_loaded.emit()
	EventBus.prestige_balance_changed.emit(int(get_section(PROFILE)["prestige_balance"]))
	return OK

func _remove_guest_files() -> void:
	var guest := LocalSaveRepository.new(guest_path)
	for source: SaveRepository.Source in [SaveRepository.Source.MAIN, SaveRepository.Source.TEMP, SaveRepository.Source.BACKUP]:
		if FileAccess.file_exists(guest.path_of(source)):
			DirAccess.remove_absolute(guest.path_of(source))

## Revision of the last write, 0 before the first one. Account sync compares it with the cloud.
func get_revision() -> int:
	return int(_envelope_extras.get("revision", 0))

## The id of this machine, made once and written with the next save.
func get_device_id() -> String:
	if not _envelope_extras.has("device_id"):
		_envelope_extras["device_id"] = _new_device_id()
	return String(_envelope_extras["device_id"])

func has_sync_changes(synced: Dictionary) -> bool:
	return AccountApi.data_for_sync(account_data()) != AccountApi.data_for_sync(_with_synced_sections(synced))

## What belongs to the account: during a co-op run not what the run has marked meanwhile.
func account_data() -> Dictionary:
	return _held["data"] if not _held.is_empty() else data

func _with_synced_sections(synced: Dictionary) -> Dictionary:
	var candidate := account_data().duplicate(true)
	for section in AccountApi.data_for_sync({}):
		var value: Variant = synced.get(section)
		if value is Dictionary:
			candidate[section] = _merge_defaults(value, DEFAULT_DATA[section])
	_clamp_values(candidate)
	return candidate

## Writes the account's profile, meta and flags at the cloud revision. The run flag stays local.
func apply_synced(synced: Dictionary, revision: int) -> Error:
	if not _held.is_empty():
		return _apply_synced_to_held(synced, revision)
	var error := _store_synced(synced, revision)
	if error == OK:
		_tell_synced()
	return error

## During a co-op run the account is written past the run, which goes on with what it has; release() brings it back.
func _apply_synced_to_held(synced: Dictionary, revision: int) -> Error:
	var held := _held
	var played := data
	_held = {}
	data = held["data"]
	var error := _store_synced(synced, revision)
	held["data"] = data
	held["synced"] = held.get("synced", false) or error == OK
	data = played
	_held = held
	return error

func _tell_synced() -> void:
	save_loaded.emit()
	EventBus.prestige_balance_changed.emit(int(get_section(PROFILE)["prestige_balance"]))

func _store_synced(synced: Dictionary, revision: int) -> Error:
	var previous_data := data
	var previous_extras := _envelope_extras.duplicate(true)
	data = _with_synced_sections(synced)
	# _write() adds one.
	_envelope_extras["revision"] = maxi(revision - 1, 0)
	var error := save_now()
	if error != OK:
		data = previous_data
		_envelope_extras = previous_extras
	return error

## Keeps the copy that lost a sync in save.conflict.bak.
func keep_conflict_copy(other_data: Dictionary, revision: int, device_id: String) -> Error:
	return repository.save_conflict_copy({"save_version": SAVE_VERSION, "revision": revision,
		"device_id": device_id, "data": other_data.duplicate(true)})

## Live dictionary of one section (PROFILE, META, RUN_FLAG, FLAGS). Change it, then call save().
## load_save() replaces data, so call this again after save_loaded instead of keeping the dictionary.
func get_section(section: StringName) -> Dictionary:
	# Keys come from JSON, so they are String, not StringName.
	var key := String(section)
	if not data.has(key):
		push_error("SaveManager: unknown section '%s'" % section)
		return {}
	return data[key]

func _refuse_save(reason: StringName, message: String) -> Error:
	push_warning("SaveManager: %s, running on defaults without saving" % message)
	can_write = false
	load_failure = reason
	EventBus.save_failed.emit(reason)
	# The game still runs on defaults, so listeners waiting to build the menu must hear about it.
	save_loaded.emit()
	return ERR_INVALID_DATA

func _mark_run_in_progress(start_wave: int, start_mult: float, waves_cleared: int, prestige_pending: int, mode: StringName) -> void:
	var run_flag := get_section(RUN_FLAG)
	run_flag["run_in_progress"] = true
	run_flag["mode"] = String(mode)
	run_flag["start_wave"] = start_wave
	run_flag["start_mult"] = start_mult
	run_flag["waves_cleared"] = waves_cleared
	run_flag["prestige_pending"] = prestige_pending

func _flush_request() -> void:
	_request_queued = false
	save()

func _write() -> Error:
	if not _held.is_empty():
		return OK
	var envelope := _envelope_extras.duplicate(true)
	envelope["revision"] = int(_envelope_extras.get("revision", 0)) + 1
	envelope["updated_at"] = _get_updated_at()
	if not envelope.has("device_id"):
		envelope["device_id"] = _new_device_id()
	envelope["save_version"] = SAVE_VERSION
	envelope["owner"] = owner_id
	envelope["checksum"] = SaveChecksum.compute(data)
	envelope["data"] = data
	var error := repository.save_data(envelope)
	if error != OK:
		push_error("SaveManager: write failed (error %d)" % error)
		EventBus.save_failed.emit(REASON_WRITE_ERROR)
		return error
	for key in ["revision", "updated_at", "device_id"]:
		_envelope_extras[key] = envelope[key]
	_saved_run_end_summary = _run_end_summary.duplicate(true)
	EventBus.save_completed.emit()
	return OK

func _get_updated_at() -> String:
	return Time.get_datetime_string_from_system(true, true)

func _new_device_id() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)]

func _on_state_changed(new_state: StringName) -> void:
	if new_state in COMBAT_STATES:
		_in_combat = true
		return
	_in_combat = false
	_flush_pending()

func _on_run_ended(_end_type: StringName, summary: Dictionary) -> void:
	_in_combat = false
	# The tutorial run and the training room were never recorded as started, so their end changes
	# nothing either.
	if not bool(summary.get("tutorial", false)) and not bool(summary.get("training", false)):
		record_run_end(summary)
	# A duplicate or empty run_ended still writes a save held back in combat.
	_flush_pending()

func _on_app_state_changed(new_state: GameState.AppState, old_state: GameState.AppState) -> void:
	if new_state == GameState.AppState.RUN:
		_run_recorded = false
	if old_state != GameState.AppState.RUN:
		return
	_in_combat = false
	_flush_pending()
	if _pending_owner != null and new_state != GameState.AppState.RUN:
		var waiting: String = _pending_owner
		_pending_owner = null
		use_owner(waiting)

## Writes a save still held back by combat when the game closes. Skipped when nothing is pending.
func _flush_on_quit() -> void:
	if not _save_pending or not can_write:
		return
	_save_pending = false
	_write()

## Writes a save held back during combat, once. A failed flush is not retried.
func _flush_pending() -> void:
	if not _save_pending:
		return
	_save_pending = false
	save()

## Fixes impossible values in place and returns the paths of the fields it changed.
func _clamp_values(d: Dictionary) -> PackedStringArray:
	var changed := PackedStringArray()
	_clamp_negative_ints(d, DEFAULT_DATA, "", changed)
	var run_flag: Variant = d.get("run_flag")
	if run_flag is Dictionary:
		if run_flag.get("start_wave", 1) < 1:
			_log_clamp(changed, "run_flag.start_wave", run_flag["start_wave"], 1)
			run_flag["start_wave"] = 1
		if run_flag.get("start_mult", 1.0) <= 0.0:
			_log_clamp(changed, "run_flag.start_mult", run_flag["start_mult"], 1.0)
			run_flag["start_mult"] = 1.0
	# Keys outside the defaults (starting waves, extra meta levels) are still counts.
	var profile: Variant = d.get("profile")
	if profile is Dictionary:
		_clamp_negative_numbers(profile.get("best_by_start"), "profile.best_by_start", changed)
		_clamp_negative_numbers(profile.get("best_by_mode"), "profile.best_by_mode", changed)
		_best_run_to_milliseconds(profile, changed)
	var meta: Variant = d.get("meta")
	if meta is Dictionary:
		_clamp_negative_numbers(meta.get("levels"), "meta.levels", changed)
		_clamp_meta_max(meta.get("levels"), changed)
		_clamp_negative_numbers(meta.get("chests"), "meta.chests", changed)
		SkillCollection.swap_retired_chests(meta)
		_clamp_cards(meta.get("cards"), changed)
	return changed

## A best run saved before the time moved to whole milliseconds keeps seconds with a fraction in
## run_elapsed: turn it into run_elapsed_ms.
func _best_run_to_milliseconds(profile: Dictionary, changed: PackedStringArray) -> void:
	var best: Variant = profile.get("best_run")
	if not best is Dictionary or not best.has("run_elapsed"):
		return
	var seconds := float(best["run_elapsed"])
	best.erase("run_elapsed")
	if not best.has("run_elapsed_ms") and is_finite(seconds) and seconds >= 0.0:
		best["run_elapsed_ms"] = roundi(seconds * 1000.0)
	changed.append("profile.best_run.run_elapsed")

func _clamp_negative_ints(values: Dictionary, defaults: Dictionary, prefix: String, changed: PackedStringArray) -> void:
	for key in defaults:
		if not values.has(key):
			continue
		var default_value: Variant = defaults[key]
		var field_path := prefix + String(key)
		if default_value is Dictionary:
			if values[key] is Dictionary:
				_clamp_negative_ints(values[key], default_value, field_path + ".", changed)
		elif default_value is int and values[key] is int and values[key] < 0:
			_log_clamp(changed, field_path, values[key], 0)
			values[key] = 0

func _clamp_negative_numbers(values: Variant, field_path: String, changed: PackedStringArray) -> void:
	if not values is Dictionary:
		return
	for key in values:
		var value: Variant = values[key]
		if (value is int or value is float) and value < 0:
			_log_clamp(changed, "%s.%s" % [field_path, key], value, 0)
			values[key] = 0

## Levels above an upgrade's max level are set to that max. Unknown upgrades are left alone.
func _clamp_meta_max(levels: Variant, changed: PackedStringArray) -> void:
	if not levels is Dictionary:
		return
	var max_levels := MetaUpgrades.get_max_levels()
	for key in max_levels:
		if not levels.has(key):
			continue
		var value: Variant = levels[key]
		if not (value is int or value is float) or value <= max_levels[key]:
			continue
		_log_clamp(changed, "meta.levels.%s" % key, value, max_levels[key])
		levels[key] = max_levels[key]

## A card row keeps its level between 0 and the top level and no negative shards.
func _clamp_cards(cards: Variant, changed: PackedStringArray) -> void:
	if not cards is Dictionary:
		return
	var top := SkillCollection.CONFIG.max_level()
	for key in cards:
		var row: Variant = cards[key]
		if not row is Dictionary:
			_log_clamp(changed, "meta.cards.%s" % key, row, "an empty card row")
			cards[key] = {"level": 0, "shards": 0}
			continue
		var level := int(row.get("level", 0))
		if level < 0 or level > top:
			_log_clamp(changed, "meta.cards.%s.level" % key, level, clampi(level, 0, top))
		row["level"] = clampi(level, 0, top)
		var shards := int(row.get("shards", 0))
		if shards < 0:
			_log_clamp(changed, "meta.cards.%s.shards" % key, shards, 0)
		row["shards"] = maxi(0, shards)

func _log_clamp(changed: PackedStringArray, field_path: String, from: Variant, to: Variant) -> void:
	changed.append(field_path)
	push_warning("SaveManager: clamped %s from %s to %s" % [field_path, from, to])

## Fills keys missing from stored with defaults and keeps extra keys. JSON reads every
## number as float, so values whose default is an int are turned back into int.
func _merge_defaults(stored: Dictionary, defaults: Dictionary) -> Dictionary:
	var result := stored.duplicate(true)
	for key in defaults:
		var default_value: Variant = defaults[key]
		if not result.has(key):
			result[key] = default_value.duplicate(true) if default_value is Dictionary or default_value is Array else default_value
			continue
		var value: Variant = result[key]
		if default_value is Dictionary:
			if value is Dictionary:
				result[key] = _merge_defaults(value, default_value)
			else:
				push_warning("SaveManager: '%s' has the wrong type, using default" % key)
				result[key] = default_value.duplicate(true)
		elif default_value is int and value is float:
			result[key] = int(value)
		elif typeof(value) != typeof(default_value) and not (default_value is float and value is int):
			push_warning("SaveManager: '%s' has the wrong type, using default" % key)
			result[key] = default_value
	return result
