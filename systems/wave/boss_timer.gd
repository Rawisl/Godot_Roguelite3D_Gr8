class_name BossTimer
extends Node

## Boss wave countdown. Created by WaveManager as a child.
## Counts game time (stops while the tree is paused) once the fight is on: in BOSS_COMBAT, from the
## first time the boss loses health. It holds the full value during BOSS_INTRO and until then, and
## announces Enrage once if the boss is still alive when it hits zero.

var time_left: float = 0.0
var running: bool = false
var enraged: bool = false

var _wave_ready: bool = false
var _last_state: StringName = &""
var _expired: bool = false
var _boss_defeated: bool = false
var _run_lost: bool = false
var _fired_marks: Dictionary = {}
## BOSS_COMBAT has begun; the countdown waits for the boss's first lost health.
var _combat_ready: bool = false
## The boss has lost health this wave.
var _boss_hurt: bool = false
## The hidden boss after the last wave's victory has no Enrage timer: no countdown while it runs.
var _hidden_fight: bool = false


func _ready() -> void:
	add_to_group(&"boss_timer")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.fortress_destroyed.connect(_on_run_lost)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.hidden_wave_started.connect(_on_hidden_wave_started)
	EventBus.hidden_wave_ended.connect(_on_hidden_wave_ended)


func _exit_tree() -> void:
	if EventBus.boss_hp_changed.is_connected(_on_boss_hp_changed):
		EventBus.boss_hp_changed.disconnect(_on_boss_hp_changed)
	if EventBus.wave_started.is_connected(_on_wave_started):
		EventBus.wave_started.disconnect(_on_wave_started)
	if EventBus.state_changed.is_connected(_on_state_changed.unbind(1)):
		EventBus.state_changed.disconnect(_on_state_changed.unbind(1))
	if EventBus.boss_defeated.is_connected(_on_boss_defeated):
		EventBus.boss_defeated.disconnect(_on_boss_defeated)
	if EventBus.fortress_destroyed.is_connected(_on_run_lost):
		EventBus.fortress_destroyed.disconnect(_on_run_lost)


func _physics_process(delta: float) -> void:
	# The boss is away in the Hazard room while the arena runs slow: no countdown, no Enrage.
	if TimeManager.arena_scale < 1.0:
		return
	tick(delta)


## Sets up a fresh countdown for a boss wave. Does not start it: BOSS_COMBAT does.
func start_for_wave(wave_index: int) -> void:
	time_left = GameModeData.of_run(get_tree()).get_enrage_time(_boss_order(wave_index))
	running = false
	enraged = false
	_expired = false
	_boss_defeated = false
	_run_lost = false
	_fired_marks.clear()
	_combat_ready = false
	_boss_hurt = false
	_write_run_state()
	_write_run_state_enraged()


func tick(delta: float) -> void:
	if not running or _expired:
		return
	time_left = maxf(0.0, time_left - delta)
	_write_run_state()
	EventBus.boss_timer_changed.emit(time_left)
	_check_milestones()
	if time_left <= 0.0:
		_expired = true
		_resolve_enrage.call_deferred()


# Runs deferred so every damage and death handled in the frame the timer hit zero is already settled.
func _resolve_enrage() -> void:
	var can_enrage: bool = running and not enraged and not _boss_defeated and not _run_lost and _boss_alive()
	running = false
	if not can_enrage:
		return
	enraged = true
	_write_run_state_enraged()
	EventBus.boss_enraged.emit()


func _boss_alive() -> bool:
	for node in get_tree().get_nodes_in_group(&"boss"):
		var boss := node as Enemy
		if boss != null and is_instance_valid(boss) and not boss.is_dead:
			return true
	return false


func _check_milestones() -> void:
	var warn_mark: int = int(GameConfig.enrage_warn_time)
	if time_left <= GameConfig.enrage_warn_time:
		_fire_mark(warn_mark)
	for s in range(int(GameConfig.enrage_countdown_time), 0, -1):
		if time_left <= float(s):
			_fire_mark(s)


func _fire_mark(mark: int) -> void:
	if _fired_marks.has(mark):
		return
	_fired_marks[mark] = true
	EventBus.boss_timer_milestone.emit(mark)


func _on_wave_started(wave_index: int, is_boss: bool) -> void:
	if not is_boss or _is_hidden_boss_wave(wave_index):
		_stop_and_clear()
		return
	start_for_wave(wave_index)
	_wave_ready = true
	# state_changed can arrive before wave_started when the wave manager enters combat.
	if _last_state == &"BOSS_COMBAT":
		_begin_combat()
	else:
		EventBus.boss_timer_changed.emit(time_left)


## How many bosses the run has met with this one.
func _boss_order(wave_index: int) -> int:
	var manager := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	return BossSchedule.order_of(wave_index, manager.get_boss_schedule()) if manager != null else 1


## The hidden boss has no Enrage timer on an endless boss wave either.
func _is_hidden_boss_wave(wave_index: int) -> bool:
	var manager := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	return manager != null and manager.is_hidden_boss_wave(wave_index)


func _on_state_changed(new_state: StringName) -> void:
	_last_state = new_state
	match new_state:
		&"BOSS_COMBAT":
			if _wave_ready and not _hidden_fight:
				_begin_combat()
		&"BOSS_INTRO":
			pass
		_:
			_stop_and_clear()


func _begin_combat() -> void:
	if running or _expired:
		return
	_combat_ready = true
	_start_if_fighting()
	EventBus.boss_timer_changed.emit(time_left)


## Starts the countdown once BOSS_COMBAT is on and the boss has lost health.
func _start_if_fighting() -> void:
	if running or _expired or not _combat_ready or not _boss_hurt:
		return
	running = not _boss_defeated and not _run_lost


func _on_boss_hp_changed(_armor_hp: int, _core_hp: int, _phase: StringName) -> void:
	if not _boss_hurt and _boss_lost_health():
		_boss_hurt = true
	_start_if_fighting()


func _boss_lost_health() -> bool:
	for node in get_tree().get_nodes_in_group(&"boss"):
		var boss := node as Enemy
		if boss != null and is_instance_valid(boss) and boss.health != null and boss.health.hp < boss.health.max_hp:
			return true
	return false


func _stop_and_clear() -> void:
	running = false
	enraged = false
	_expired = false
	_wave_ready = false
	_combat_ready = false
	_boss_hurt = false
	_boss_defeated = false
	_run_lost = false
	_fired_marks.clear()
	# Normal waves must not show the seconds left over from the last boss wave.
	time_left = 0.0
	_write_run_state()
	_write_run_state_enraged()


func _on_boss_defeated() -> void:
	_boss_defeated = true
	running = false


func _on_run_lost() -> void:
	_run_lost = true
	running = false


func _write_run_state() -> void:
	var rs := get_tree().get_first_node_in_group(&"run_state") as RunState
	if rs != null:
		rs.boss_timer = time_left


func _write_run_state_enraged() -> void:
	var rs := get_tree().get_first_node_in_group(&"run_state") as RunState
	if rs != null:
		rs.boss_enraged = enraged


func _on_hidden_wave_started(_glitch_time: float) -> void:
	_hidden_fight = true
	_stop_and_clear()


func _on_hidden_wave_ended() -> void:
	_hidden_fight = false
