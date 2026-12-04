extends Control
## New alerts, the Hazard Trial marker and the enemy traits in the enemy hover box. Press F6:
## the checks run first and print a summary, then click the window once and use the keys:
## 1: commander low HP (no alert). 2: boss enrage warning, then the enrage banner 2 s later.
## 3: one tower destroyed. 4: three towers in the same frame. 5: Fortress hit during the Hazard Trial.
## 9: enemy hover box with traits.
## Traits come from EnemyTraits.overrides until the enemy data has them.

const GRUNT_SCENE := preload("res://entities/enemy/grunt.tscn")
const FAKE_TRAITS := {&"grunt": [&"stealth"], &"brute": [&"undying", &"charge"], &"archer": [&"explode", &"revive"]}

## Answers find_slot() like BuildService, with one destroyed Cannon.
class AlertsFakeBuilds:
	extends Node
	var slot := Slot.new()

	func find_slot(_slot_id: StringName) -> Slot:
		return slot

var _passed := 0
var _failed := 0
var _alerts: Array[Array] = []
var _fake := AlertsFakeBuilds.new()
var _enemy: Enemy

@onready var _layer: AlertLayer = $AlertLayer
@onready var _gate: Control = $HazardGate
@onready var _bars: EnemyBarLayer = $EnemyBarLayer

func _ready() -> void:
	EnemyTraits.overrides = FAKE_TRAITS.duplicate(true)
	_fake.add_to_group(&"build_service")
	add_child(_fake)
	_fake.slot.last_data = load("res://data/towers/cannon.tres")
	_fake.slot.last_level = 2
	EventBus.alert_requested.connect(func(tier: int, key: StringName, params: Dictionary) -> void: _alerts.append([tier, key, params]))
	_enemy = GRUNT_SCENE.instantiate()
	await get_tree().process_frame
	await _run_checks()
	print("test_alerts_and_wave_preview: %d passed, %d failed" % [_passed, _failed])

func _exit_tree() -> void:
	EnemyTraits.overrides = {}
	_fake.slot.free()
	_enemy.free()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	_layer.clear()
	match key.keycode:
		KEY_1:
			EventBus.commander_low_hp_changed.emit(true)
		KEY_2:
			EventBus.boss_timer_milestone.emit(int(GameConfig.enrage_warn_time))
			await TimeManager.wait_real(2.0)
			EventBus.boss_enraged.emit()
		KEY_3:
			EventBus.tower_destroyed.emit(&"W3")
		KEY_4:
			for slot_id in [&"W1", &"W2", &"G_0_4"]:
				EventBus.tower_destroyed.emit(slot_id)
		KEY_5:
			EventBus.hazard_fortress_attacked.emit()
		KEY_9:
			# No enemy is really hovered here, so stop the layer from hiding the box again.
			_bars.set_process(false)
			_bars._fill_hover_info(_enemy)
			_bars._hover_info.position = Vector2(860, 500)
			_bars._hover_info.visible = true

func _run_checks() -> void:
	_check_commander()
	await _check_boss_timer()
	await _check_towers()
	_check_removed()
	_check_hazard_tooltip()
	_check_hover()
	_expect(tr(&"hud.mode.denied.hazard").contains("Hazard Trial"), "strings: the mode lock names the Hazard Trial")

func _check_commander() -> void:
	_alerts.clear()
	EventBus.commander_hp_changed.emit(25, 100)
	EventBus.commander_low_hp_changed.emit(true)
	EventBus.commander_low_hp_changed.emit(false)
	_expect(_alerts.is_empty() and not _layer.is_banner_visible(), "alerts: low HP is displayed at the health bar only")

func _check_boss_timer() -> void:
	_alerts.clear()
	EventBus.boss_timer_milestone.emit(int(GameConfig.enrage_warn_time))
	EventBus.boss_timer_milestone.emit(10)
	EventBus.boss_enraged.emit()
	_expect(_keys() == [&"alert.boss_enrage_soon", &"alert.boss_enraged"] and _alerts[0][0] == 2 and _alerts[1][0] == 1,
		"alerts: T-30 is a T2 toast and the enrage a T1 banner, the countdown adds nothing")
	_layer.clear()
	EventBus.boss_enraged.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(_layer._banner.size.x <= _layer.max_centre_width + 0.5 and is_equal_approx(_layer._banner.position.y, _layer.banner_top) and absf(_layer._banner.get_global_rect().get_center().x - _layer.size.x * 0.5) < 2.0,
		"alerts: a long banner wraps to stay centred and clear of the screen edges")

func _check_towers() -> void:
	EventBus.run_started.emit()
	_layer.clear()
	_alerts.clear()
	EventBus.tower_destroyed.emit(&"W3")
	await get_tree().process_frame
	EventBus.tower_destroyed.emit(&"W1")
	await get_tree().process_frame
	_expect(_alerts.is_empty() and _layer.visible_toast_count() == 0, "tower losses leave the playfield clear")

func _check_removed() -> void:
	_alerts.clear()
	EventBus.run_started.emit()
	EventBus.wave_started.emit(4, false)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_expect(_alerts.is_empty(), "alerts: the PREP before a boss wave sends no toast")

func _check_hazard_tooltip() -> void:
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.hazard_trial_offered.emit(4, 1, 2, [&"grunt", &"brute"])
	var status := _gate.get_node("%Status") as Label
	_gate.call(&"_refresh")
	_expect((_gate.get_node("%Title") as Label).text == tr(&"hud.hazard.title") and _gate.get("_reward_mult") == 1,
		"hazard marker: it is titled and takes the offered reward multiplier")

func _check_hover() -> void:
	_bars._fill_hover_info(_enemy)
	var badges := _bars._hover_badges.get_children()
	_expect(_bars._hover_name.text == tr(&"enemy.grunt") and (badges[0] as Control).visible and not (badges[1] as Control).visible,
		"hover: the enemy box names the enemy and its trait")
	_expect(badges.size() == EnemyTraits.ALL.size(), "hover: there is a badge slot for every trait, none is dropped")

func _keys() -> Array:
	return _alerts.map(func(a: Array) -> StringName: return a[1])

func _expect(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		push_error("test_alerts_and_wave_preview FAILED: " + what)
