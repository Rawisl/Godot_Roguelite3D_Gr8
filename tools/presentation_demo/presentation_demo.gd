extends Node
## Presentation demo wrapper around res://main.tscn.
## Starts directly in an offline sandbox run (no save writes, no tutorial lock)
## and bridges scenario/boss/weather/speed commands from the HTML slide deck.

const RUN_STATE_PATH := ^"Gameplay/RunState"
const DEMO_SKILLS: Array[StringName] = [&"gravity_well", &"blade_rain", &"ground_pound"]
const DEMO_GOLD := 10000
const FAST_SPAWN_DELAY := 0.08

class OfflineApi:
	extends RefCounted

	func pull_save() -> Dictionary:
		return {"ok": false, "error": AuthService.ERR_OFFLINE}

	func push_save(_revision: int, _device_id: String, _data: Dictionary) -> Dictionary:
		return {"ok": false, "conflict": false, "error": AuthService.ERR_OFFLINE}

class MemorySaveRepository:
	extends SaveRepository

	var _envelope: Dictionary = {}

	func has_data() -> bool:
		return not _envelope.is_empty()

	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return _envelope.duplicate(true)

	func save_data(envelope: Dictionary) -> Error:
		_envelope = envelope.duplicate(true)
		last_error = OK
		return OK


var _real_sync_api: Variant
var _js_callback: Variant
var _god_mode: bool = false
var _pending_hazard: bool = false
var _god_timer: Timer


func _enter_tree() -> void:
	GameState.current = GameState.AppState.RUN
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	SaveManager.can_write = true
	var run_state := _run_state()
	if run_state == null:
		return
	var config := RunLoader.build_config(RunLoader.saved_meta_levels())
	config.tutorial = false
	run_state.init_from_config(config)


func _ready() -> void:
	_god_timer = Timer.new()
	_god_timer.wait_time = 0.5
	_god_timer.one_shot = false
	_god_timer.timeout.connect(_apply_god_mode)
	add_child(_god_timer)

	EventBus.state_changed.connect(_on_state_changed)
	_start_run.call_deferred()
	_setup_web_bridge.call_deferred()


func _exit_tree() -> void:
	SaveManager.set_repository(LocalSaveRepository.new())
	SaveManager.load_save()
	if _real_sync_api != null:
		SyncService.api = _real_sync_api
		_real_sync_api = null
	if EventBus.state_changed.is_connected(_on_state_changed):
		EventBus.state_changed.disconnect(_on_state_changed)


func _start_run() -> void:
	if not (SaveManager.repository is MemorySaveRepository):
		SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.can_write = true
	_real_sync_api = SyncService.api
	SyncService.api = OfflineApi.new()
	var run_state := _run_state()
	if run_state == null:
		return
	run_state.apply_to_scene()
	run_state.start_run()


func _setup_web_bridge() -> void:
	if not OS.has_feature("web"):
		return
	_js_callback = JavaScriptBridge.create_callback(_on_js_message)
	var win := JavaScriptBridge.get_interface("window")
	if win != null:
		win.__gr8DemoCb = _js_callback
		JavaScriptBridge.eval("""
			if (!window.__gr8DemoBound) {
				window.__gr8DemoBound = true;
				window.addEventListener('message', function(e) {
					if (e.data && e.data.type === 'gr8-demo' && window.__gr8DemoCb) {
						window.__gr8DemoCb(JSON.stringify(e.data));
					}
				});
			}
			try { window.parent.postMessage({ type: 'gr8-demo-ready' }, '*'); } catch (e) {}
		""")


func _on_js_message(args: Array) -> void:
	if args.is_empty():
		return
	var raw := str(args[0])
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var data := parsed as Dictionary
	var action := str(data.get("action", ""))
	var arg: Variant = data.get("arg", "")
	handle_command(action, arg)


func handle_command(action: String, arg: Variant = "") -> void:
	var run_state := _run_state()
	if run_state != null and run_state.is_run_ended() and action != "reset":
		get_tree().reload_current_scene()
		return

	match action:
		"wave_1":
			_pending_hazard = false
			_jump_and_start(1, false)
		"wave_mid":
			_pending_hazard = false
			_jump_and_start(4, false)
		"boss_bulwark":
			_pending_hazard = false
			_grant_demo_kit(false)
			_jump_and_start(5, true)
		"boss_centipede":
			_pending_hazard = false
			_grant_demo_kit(false)
			_jump_and_start(10, true)
		"hazard_trial":
			_trigger_hazard_trial()
		"weather":
			_set_weather(StringName(str(arg)))
		"speed":
			TimeManager.set_time_scale(clampi(int(arg), 1, 3))
		"boost":
			_grant_demo_kit(true)
		"god_mode":
			_set_god_mode(not _god_mode if str(arg) == "" else bool(arg))
		"reset":
			TimeManager.reset()
			get_tree().reload_current_scene()


func _jump_and_start(wave: int, fast_escorts: bool) -> void:
	var wm := _wave_manager()
	if wm == null:
		return
	TimeManager.cancel_boss_intro()
	TimeManager.release_pause(TimeManager.REASON_USER)
	_exit_hazard_if_active(wm)

	wm.current_wave = wave
	var run_state := _run_state()
	if run_state != null:
		run_state.waves_cleared = wave - 1
	wm.start_prep()
	wm.start_combat()

	if fast_escorts:
		_accelerate_escorts(wm)


func _accelerate_escorts(wm: WaveManager) -> void:
	for i in wm._spawn_delays.size():
		wm._spawn_delays[i] = FAST_SPAWN_DELAY
	wm._next_spawn_delay = FAST_SPAWN_DELAY


func _trigger_hazard_trial() -> void:
	var wm := _wave_manager()
	if wm == null or wm.hazard_trial == null:
		return
	if wm.hazard_trial.is_active():
		return
	if wm.is_boss_wave() and wm.wave_state == Enums.WaveState.BOSS_COMBAT:
		if wm.hazard_trial.forced_entry_refusal() == &"":
			wm.hazard_trial.force_entry()
			return
	if wm.is_boss_wave() and (wm.wave_state == Enums.WaveState.COMBAT or wm.wave_state == Enums.WaveState.BOSS_INTRO):
		_pending_hazard = true
		_accelerate_escorts(wm)
		return
	_pending_hazard = true
	_grant_demo_kit(false)
	_jump_and_start(5, true)


func _on_state_changed(new_state: StringName, _old_state: StringName) -> void:
	if not _pending_hazard or new_state != &"BOSS_COMBAT":
		return
	_try_enter_hazard.call_deferred()


func _try_enter_hazard() -> void:
	if not _pending_hazard:
		return
	var wm := _wave_manager()
	if wm == null or wm.hazard_trial == null:
		_pending_hazard = false
		return
	if wm.wave_state != Enums.WaveState.BOSS_COMBAT:
		return
	if wm.hazard_trial.forced_entry_refusal() == &"":
		_pending_hazard = false
		wm.hazard_trial.force_entry()
		return
	get_tree().create_timer(0.25).timeout.connect(_try_enter_hazard)


func _exit_hazard_if_active(wm: WaveManager) -> void:
	var trial := wm.hazard_trial
	if trial == null or not trial.is_active():
		return
	trial._active = false
	trial._intro = false
	trial._disconnect_commander()
	trial._clear_room()
	TimeManager.set_arena_scale(1.0)
	trial._move_commander_out()
	if is_instance_valid(trial._commander):
		var st := trial._commander.get_node_or_null(^"HazardTrialState") as HazardTrialState
		if st != null:
			st.restore_outside()
	if is_instance_valid(trial._arena_boss):
		trial._arena_boss.set_away_in_hazard(false)
	trial._arena_boss = null
	EventBus.hazard_trial_exited.emit(HazardTrial.RUN_ENDED, 0, 0, 0.0, 0)


func _set_weather(weather_id: StringName) -> void:
	var weather := get_tree().get_first_node_in_group(&"weather") as WeatherController
	if weather == null:
		return
	weather.set_weather(weather_id, false)


func _grant_demo_kit(force_gold: bool) -> void:
	var gold_manager := _gold_manager()
	var run_state := _run_state()
	if gold_manager != null and (force_gold or (run_state != null and run_state.gold < 2000)):
		gold_manager.add(DEMO_GOLD, true, false)

	for i in DEMO_SKILLS.size():
		EventBus.skill_grant_requested.emit(DEMO_SKILLS[i], i)

	_heal_all()


func _heal_all() -> void:
	for target in _protected_targets():
		var health := target.get(&"health") as HealthComponent
		if health == null:
			continue
		if target.is_in_group(&"tower"):
			target.restore_full_hp()
		else:
			health.heal(health.max_hp)


func _set_god_mode(enabled: bool) -> void:
	_god_mode = enabled
	_apply_god_mode()
	if enabled:
		_god_timer.start()
	else:
		_god_timer.stop()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { window.parent.postMessage({ type: 'gr8-demo-god', enabled: %s }, '*'); } catch (e) {}" % ("true" if enabled else "false"))


func _apply_god_mode() -> void:
	for target in _protected_targets():
		var health := target.get(&"health") as HealthComponent
		if health != null:
			health.invulnerable = _god_mode


func _protected_targets() -> Array[Node]:
	var targets: Array[Node] = []
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	if fortress != null:
		targets.append(fortress)
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander != null:
		targets.append(commander)
	targets.append_array(get_tree().get_nodes_in_group(&"tower"))
	return targets


func _wave_manager() -> WaveManager:
	return get_tree().get_first_node_in_group(&"wave_manager") as WaveManager


func _run_state() -> RunState:
	return get_node_or_null(RUN_STATE_PATH) as RunState


func _gold_manager() -> GoldManager:
	return get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
