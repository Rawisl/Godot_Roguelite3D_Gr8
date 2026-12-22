extends Node
## Alert toasts and the Hazard Trial UI with fake EventBus signals. A fake wave side sends the
## Hazard event of a boss wave, the fall into the room, the pillars and the end of the room.
## Press F6: the checks run first and print a summary, then the keys replay each step by hand.
## 1: four T2 toasts at once (the oldest is pushed out). 2: a T1 banner. 3: a T3 toast. 4: a weapon from a boss.
## 5: a heal station runs low, then is drained. P: pause / resume.
## E: fall into the room. K: a pillar cut out of order. C: all pillars broken.
## W: the boss dies in the room. D: the commander falls in the room. N: next wave's PREP.

const ROOM_TYPES: Array = [&"bulwark"]

var _passed := 0
var _failed := 0
var _paused := false
var _wave := 3
var _in_room := false

class BillboardHero extends Node3D:
	func get_stat(_stat: StringName, fallback: float) -> float:
		return fallback


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hero := BillboardHero.new()
	hero.add_to_group(&"commander")
	add_child(hero)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 5, 10)
	camera.look_at(Vector3(0, 3, 0))
	camera.make_current()
	await get_tree().process_frame
	await _run_checks()
	_new_run()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			for i in 4:
				EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.weapon_gained", {"name": "Toast %d" % (i + 1), "repeat": true})
		KEY_2:
			EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"alert.boss_enraged", {})
		KEY_3:
			EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.next_wave_called", {"repeat": true})
		KEY_4:
			EventBus.weapon_gained.emit(&"frost")
		KEY_P:
			_paused = not _paused
			EventBus.pause_changed.emit(_paused)
		KEY_E:
			_enter_room()
		KEY_K:
			EventBus.hazard_pillar_wrong_hit.emit(3)
		KEY_C:
			EventBus.hazard_pillars_cleared.emit()
		KEY_W:
			_exit_room(HazardTrial.BOSS_DIED)
		KEY_D:
			_exit_room(HazardTrial.HERO_DIED)
		KEY_N:
			_next_wave()

func _new_run() -> void:
	_paused = false
	_in_room = false
	_wave = 3
	EventBus.run_started.emit()
	EventBus.pause_changed.emit(false)
	_enter_prep()

func _enter_prep() -> void:
	EventBus.next_wave_available_changed.emit(true)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)

func _next_wave() -> void:
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	EventBus.state_changed.emit(&"SUMMARY", GameState.wave_state)
	_wave += 1
	_enter_prep()

func _enter_room() -> void:
	_in_room = true
	EventBus.hazard_trial_entered.emit(_wave, ROOM_TYPES)

func _exit_room(result: StringName) -> void:
	if not _in_room:
		return
	_in_room = false
	EventBus.hazard_trial_exited.emit(result, 0, 0, 0.0, 0)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)

func _find(node_name: String) -> Node:
	return get_tree().root.find_child(node_name, true, false)


func _run_checks() -> void:
	_new_run()
	var layer := _find("AlertLayer") as AlertLayer
	layer.clear()
	layer.toast_time = 0.2
	layer.banner_time = 0.2

	# Toast rules.
	for i in 4:
		EventBus.alert_requested.emit(int(Enums.AlertTier.T2), StringName("alert.test_%d" % i), {})
	_check(layer.visible_toast_count() == 3 and not layer.shown_keys().has(&"alert.test_0"), "four toasts: three shown, the oldest is pushed out")
	EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"alert.boss_enraged", {})
	_check(layer.is_banner_visible(), "a T1 banner shows at once even with three toasts up")
	EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.next_wave_called", {})
	_check(layer.waiting_count() == 1, "a less urgent toast waits")
	EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.next_wave_called", {})
	_check(layer.waiting_count() == 1, "the same alert within 5 s is dropped")
	EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.next_wave_called", {"repeat": true})
	_check(layer.waiting_count() == 2, "a repeat alert (countdown) is not dropped")
	get_tree().paused = true
	await _wait_real_time(0.3)
	_check(not layer.is_banner_visible() and layer.shown_keys().has(&"alert.next_wave_called"), "lifetimes run in real time, also on Pause; the waiting toast shows next")
	get_tree().paused = false
	layer.clear()

	# A reminder's arrow comes while three toasts are up.
	for i in 3:
		EventBus.alert_requested.emit(int(Enums.AlertTier.T2), StringName("alert.test_%d" % i), {})
	layer._hold(true)
	_check(layer.visible_toast_count() == 0 and not layer.shows_urgent(), "an arrow sends all three toasts aside")
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.weapon_gained", {})
	_check(layer.visible_toast_count() == 0 and layer.waiting_count() == 1, "an alert that can wait does")
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.low_hp", {"urgent": true})
	_check(layer.shown_keys() == [&"alert.low_hp"] and layer.shows_urgent(), "an urgent one shows at once, though every toast is taken")
	layer._hold(false)
	_check(layer.visible_toast_count() == 3 and layer.shown_keys().has(&"alert.low_hp") and not layer.shown_keys().has(&"alert.test_0"),
			"the arrow gone, the others come back, but the oldest gave its place up")
	layer.clear()
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.test_0", {"merge": &"test"})
	layer._hold(true)
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.low_hp", {"merge": &"test", "urgent": true})
	_check(layer.shown_keys() == [&"alert.low_hp"], "an urgent one brings back the toast of its group that stepped aside")
	layer._hold(false)
	layer.clear()

	# Alerts sent by the HUD parts.
	EventBus.weapon_gained.emit(&"frost")
	_check(layer.shown_keys().has(&"alert.weapon_gained"), "a weapon from a boss shows its toast")
	layer.clear()

	var start := _find("StartWaveButton") as Control
	_check(start.visible, "the next wave button is available")

	# The event of a boss wave, entering and the room HUD.
	EventBus.hazard_event_rolled.emit(_wave, false)
	_check(not layer.shown_keys().has(&"alert.hazard.event"), "a boss wave without the event says nothing")
	EventBus.hazard_event_rolled.emit(_wave, true)
	_check(layer.shown_keys().has(&"alert.hazard.event"), "a boss wave with the event warns once")
	layer.clear()
	var panel_host := _find("PanelHost") as PanelHost
	panel_host.call(&"_show_fortress")
	var fortress_panel := _find("FortressPanel") as Control
	_check(fortress_panel.visible, "a panel is open before entering")
	_enter_room()
	_check(not fortress_panel.visible, "entering closes the open panel")
	var room := _find("HazardHud") as HazardHud
	_check(layer.shown_keys().has(&"alert.hazard.entered"), "the fall shows its toast")
	_check(not room.visible and not (room.get_node("%LeaveButton") as Button).visible and start.visible,
		"in the room: no Leave button, the next wave button stays")
	EventBus.wave_started.emit(_wave + 1, false)
	var counter := _find("WaveCounter")
	_check((counter.get_node("%Wave") as Label).text.contains(str(_wave + 1)), "the HUD tracks the arena wave from the room")
	_check(_find("FortressBar").modulate.a == 1.0, "the Fortress bar stays visible in the room")
	_check((_find("CommanderStatus").get_node("%Title") as Label).text == tr(&"hud.commander_room"), "the commander status says the commander is in the room")
	var speed := _find("SpeedButtons")
	var x3 := speed.find_children("*", "Button", true, false).back() as Button
	_check(not x3.disabled, "speed can be cycled in the room")
	for level in [2, 3, 1]:
		x3.pressed.emit()
		_check(TimeManager.get_time_scale() == level, "cycle speed to x%d" % level)
	layer.clear()
	EventBus.hazard_pillar_wrong_hit.emit(3)
	_check(layer.shown_keys().has(&"alert.hazard.wrong_pillar"), "a pillar cut out of order shows a toast")
	EventBus.hazard_pillars_cleared.emit()
	_check(layer.shown_keys().has(&"alert.hazard.pillars_cleared"), "breaking every pillar shows a toast")
	layer.clear()
	_exit_room(HazardTrial.BOSS_DIED)
	_check(layer.shown_keys().has(&"alert.hazard.boss_died"), "the boss dying in the room shows its toast")

	# A later boss wave where the commander falls.
	layer.clear()
	_next_wave()
	_enter_room()
	_exit_room(HazardTrial.HERO_DIED)
	_check(layer.shown_keys().has(&"alert.hazard.hero_died"), "falling in the room shows its own toast")
	layer.clear()
	layer.toast_time = 6.5
	layer.banner_time = 3.0
	print("test_alerts_and_hazard: %d passed, %d failed" % [_passed, _failed])

## Waits on the clock AlertLayer reads, so a headless run with odd frame timing still checks it right.
func _wait_real_time(seconds: float) -> void:
	var until := TimeManager.real_time + seconds
	while TimeManager.real_time < until:
		await get_tree().process_frame

func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		print("  [FAIL] ", label)
