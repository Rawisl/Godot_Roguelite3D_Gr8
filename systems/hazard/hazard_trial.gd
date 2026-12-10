class_name HazardTrial
extends Node
## The Hazard event of a boss wave.
##
## Each boss wave rolls hazard_event_chance with its own seed. When the event is on and the
## commander (Frontline) has hit the arena boss hazard_trigger_hits times and stands within
## hazard_trigger_range of it, both fall into the Hazard room:
## - The arena boss is taken off the arena (hidden, still, not a target). A copy of it fights in the
##   room with the same armor, core and phase, harder hits and faster swings.
## - The arena runs at hazard_arena_time_scale; the room, the commander and the UI at full speed.
## - The room boss stands still while the room is being shown (the camera's crossing) and the
##   pillars rise in their order; then PillarSequence fires its lasers until every pillar is
##   broken in order, and the boss fights.
## The room ends only when one of the two dies:
## - BOSS_DIED: the commander goes back where it stood, and the arena boss dies there as the
##   commander's kill (boss reward, weapon drop, boss count as on the arena).
## - HERO_DIED: the commander comes out down and goes through the normal revive; the arena boss
##   comes back with the HP the room left it.
## Each boss wave falls at most once.

const BOSS_DIED := &"BOSS_DIED"
const HERO_DIED := &"HERO_DIED"
const RUN_ENDED := &"RUN_ENDED"

## Why the fall cannot happen now.
const REASON_STATE := &"hud.hazard.state"
const REASON_PAUSED := &"hud.hazard.paused"
const REASON_DIALOG := &"hud.hazard.dialog"
const REASON_USED := &"hud.hazard.used"
const REASON_NO_ROOM := &"hud.hazard.no_room"
const REASON_NO_EVENT := &"hud.hazard.no_event"
const REASON_FAR := &"hud.hazard.far"

## Where the room boss starts, from the room centre toward the pads, in the room's frame.
const BOSS_START_OFFSET := Vector3(0.0, 0.0, -7.0)
## Real seconds the fight waits for the camera's crossing at most, when nothing reports its end.
const REVEAL_WAIT_MAX := 3.0

var wave_manager: WaveManager
## Boss wave whose event is on, 0 when none.
var event_wave: int = 0
## Hits the commander landed on the arena boss of the event wave.
var hits_on_boss: int = 0
var _fallen_wave: int = 0
var _watched_boss: BossEnemy
var _next_fortress_alert := 0.0

var _active := false
var _entry_pending := false
var _wave := 0
var _arena_boss: BossEnemy
var _room_boss: BossEnemy
var _pillars: PillarSequence
var _commander: Node3D
var _commander_return := Transform3D.IDENTITY
var _boss_dead := false
var _hero_dead := false
var _settle_queued := false
## True from the fall until the room is shown and the pillars have started to rise.
var _intro := false
## Cheat panel: skips the roll, the hit count and the range for the next fall.
var _forced := false


func _ready() -> void:
	EventBus.hazard_trial_crossing_finished.connect(_on_crossing_finished)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.fortress_hp_changed.connect(_on_fortress_hp_changed)
	EventBus.boss_spawned.connect(_on_boss_spawned)


func _exit_tree() -> void:
	_disconnect_commander()
	_unwatch_boss()
	if _active:
		TimeManager.set_arena_scale(1.0)


func is_active() -> bool:
	return _active


func get_room_boss() -> BossEnemy:
	return _room_boss


func get_pillars() -> PillarSequence:
	return _pillars


## A new run or a jump to another wave: no event, nothing waiting.
func reset() -> void:
	_cancel_pending_entry()
	event_wave = 0
	hits_on_boss = 0
	_fallen_wave = 0
	_next_fortress_alert = 0.0
	_unwatch_boss()


## Each wave that starts rolls once. Only a boss wave can have the event.
func roll_event(wave: int) -> void:
	if wave <= 0 or wave_manager == null:
		return
	var rs := _run_state()
	if rs != null:
		rs.hazard_used = false
	hits_on_boss = 0
	if not wave_manager.is_boss_wave(wave):
		return
	var on := event_roll(wave)
	event_wave = wave if on else 0
	EventBus.hazard_event_rolled.emit(wave, on)


## The seeded roll of one boss wave: the same run seed always gives the same waves.
func event_roll(wave: int) -> bool:
	return _wave_rng(wave, "hazard").randf() < GameConfig.hazard_event_chance


## Turns the event on for a boss wave whatever the roll said (cheat panel, tests).
func force_event(wave: int) -> void:
	event_wave = wave
	EventBus.hazard_event_rolled.emit(wave, true)


## Cheat panel: why the pair cannot be pulled in right now, ignoring the roll, hits and range.
## Only a boss wave whose boss is on the field (BOSS_COMBAT) can be pulled in.
func forced_entry_refusal() -> StringName:
	if wave_manager == null or not wave_manager.is_boss_wave():
		return REASON_NO_EVENT
	var was := _forced
	_forced = true
	var saved_wave := event_wave
	if wave_manager != null and event_wave == 0:
		event_wave = wave_manager.current_wave
	var reason := entry_refusal()
	event_wave = saved_wave
	_forced = was
	return reason


## Cheat panel: pulls the commander and the boss of the running boss wave in now.
func force_entry() -> void:
	if forced_entry_refusal() != &"":
		return
	force_event(wave_manager.current_wave)
	_forced = true
	await request_entry()
	_forced = false


func _wave_rng(wave: int, stream: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([wave_manager.run_seed, stream, wave])
	return rng


# --- Trigger -----------------------------------------------------------------------------------

func _on_boss_spawned() -> void:
	_unwatch_boss()
	var boss := _wave_boss()
	if boss == null:
		return
	_watched_boss = boss
	hits_on_boss = 0
	if boss.health != null and not boss.health.damaged.is_connected(_on_boss_damaged):
		boss.health.damaged.connect(_on_boss_damaged)


func _unwatch_boss() -> void:
	if is_instance_valid(_watched_boss) and _watched_boss.health != null \
			and _watched_boss.health.damaged.is_connected(_on_boss_damaged):
		_watched_boss.health.damaged.disconnect(_on_boss_damaged)
	_watched_boss = null


func _on_boss_damaged(amount: int, info: DamageInfo) -> void:
	if amount <= 0 or info == null or not info.is_from_commander() or info.is_dot:
		return
	hits_on_boss += 1


func _physics_process(_delta: float) -> void:
	if _active or _entry_pending or event_wave == 0:
		return
	if hits_on_boss < GameConfig.hazard_trigger_hits:
		return
	if entry_refusal() == &"":
		request_entry()


func _wave_boss() -> BossEnemy:
	if wave_manager == null:
		return null
	var boss := wave_manager._boss_instance as BossEnemy
	if boss == null or not is_instance_valid(boss) or boss.is_dead:
		return null
	return boss


## Empty when the pair can fall now, otherwise why not.
func entry_refusal() -> StringName:
	if wave_manager == null or _active:
		return REASON_STATE
	if TimeManager.is_paused or get_tree().paused or wave_manager.wave_state == Enums.WaveState.BOSS_INTRO:
		return REASON_PAUSED
	if wave_manager.wave_state != Enums.WaveState.BOSS_COMBAT:
		return REASON_STATE
	if event_wave == 0 or event_wave != wave_manager.current_wave:
		return REASON_NO_EVENT
	if _fallen_wave == event_wave:
		return REASON_USED
	var rs := _run_state()
	if rs == null or rs.is_run_ended():
		return REASON_STATE
	var boss := _wave_boss()
	if boss == null or not boss.can_be_targeted():
		return REASON_STATE
	var commander := _find_commander()
	if commander == null:
		return REASON_STATE
	var health := commander.get(&"health") as HealthComponent
	if health == null or not health.is_alive() or bool(commander.get(&"is_dead")):
		return REASON_STATE
	var weapon_swap := commander.get_node_or_null(^"WeaponSwap") as WeaponSwap
	if weapon_swap != null and weapon_swap.is_wheel_open():
		return REASON_DIALOG
	if ScreenManager.has_dialog() or get_tree().has_group(&"frees_cursor"):
		return REASON_DIALOG
	var flat := Vector2(commander.global_position.x - boss.global_position.x, commander.global_position.z - boss.global_position.z)
	if flat.length() > GameConfig.hazard_trigger_range and not _forced:
		return REASON_FAR
	if _room() == null:
		return REASON_NO_ROOM
	return &""


## Starts the fall: the camera captures the arena for one frame, then the pair is moved.
func request_entry() -> void:
	if _entry_pending or entry_refusal() != &"":
		return
	_entry_pending = true
	var wave := event_wave
	var room := _room()
	EventBus.hazard_trial_crossing_started.emit(_find_commander().global_position)
	# The version that reveals the other world needs one frame to capture the arena.
	if room.reveal_arena_during_entry:
		await get_tree().process_frame
	if not _entry_pending:
		return
	_entry_pending = false
	if wave != event_wave or not enter():
		EventBus.hazard_trial_crossing_cancelled.emit()
		return
	# Nothing may report the end of the crossing (no camera, reduced motion): do not wait forever.
	await get_tree().create_timer(REVEAL_WAIT_MAX, true, false, true).timeout
	start_fight()


func _cancel_pending_entry() -> void:
	if _entry_pending:
		_entry_pending = false
		EventBus.hazard_trial_crossing_cancelled.emit()


## Moves the commander and the boss into the room when the rules allow it. False and nothing
## changes otherwise.
func enter() -> bool:
	if entry_refusal() != &"":
		return false
	var room := _room()
	_arena_boss = _wave_boss()
	_wave = event_wave
	_fallen_wave = event_wave
	_boss_dead = false
	_hero_dead = false
	_settle_queued = false
	var rs := _run_state()
	if rs != null:
		rs.hazard_used = true
	_active = true
	_move_commander_in(room)
	_arena_boss.set_away_in_hazard(true)
	_spawn_room_boss(room)
	TimeManager.set_arena_scale(GameConfig.hazard_arena_time_scale)
	_intro = true
	_spawn_pillars(room)
	EventBus.hazard_trial_entered.emit(_wave, [_room_boss.data.id if _room_boss.data != null else &""])
	return true


## The room is on screen: the pillars rise in order, and the boss is let go once they are up.
## Safe to call more than once; only the first call after a fall does anything.
func start_fight() -> void:
	if not _active or not _intro:
		return
	_intro = false
	if is_instance_valid(_pillars):
		_pillars.start()
	else:
		_release_boss()


func is_in_intro() -> bool:
	return _intro


func _on_crossing_finished() -> void:
	start_fight()


func _release_boss() -> void:
	if is_instance_valid(_room_boss):
		_room_boss.set_hazard_hold(false)


func _spawn_room_boss(room: HazardRoom) -> void:
	var boss := _room_boss_scene().instantiate() as BossEnemy
	boss.in_hazard_room = true
	boss.in_hazard_trial = true
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	wave_manager.apply_wave_scale_to(boss, _wave, wave_manager.boss_hp_scale(_wave),
			wave_manager.boss_dmg_scale(_wave) * GameConfig.hazard_boss_damage_mult)
	add_child(boss)
	var centre := room.get_commander_spawn()
	if centre != null:
		boss.global_transform = Transform3D(centre.global_basis, centre.global_transform * BOSS_START_OFFSET)
		boss.look_at(centre.global_position, Vector3.UP, true)
	boss.import_hp_state(_arena_boss.export_hp_state())
	boss.change_state(Enums.EnemyState.ADVANCE)
	boss.set_hazard_hold(true)
	boss.state_changed.connect(_on_room_boss_state_changed)
	_room_boss = boss
	EventBus.enemy_spawned.emit(boss)


## The scene of the boss the commander fights on the arena, so the room always holds that same
## boss. The wave's boss scene only when the arena boss came from no scene file.
func _room_boss_scene() -> PackedScene:
	var path := _arena_boss.scene_file_path if is_instance_valid(_arena_boss) else ""
	if path != "" and ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			return scene
	return wave_manager.get_boss_scene(_wave)


func _spawn_pillars(room: HazardRoom) -> void:
	_pillars = PillarSequence.new()
	_pillars.name = "Pillars"
	add_child(_pillars)
	_pillars.setup(room.get_enemy_spawns(), _room_boss, _commander, _wave_rng(_wave, "hazard_pillars"))
	_pillars.risen.connect(_release_boss)


func _move_commander_in(room: HazardRoom) -> void:
	_commander = _find_commander()
	if _commander == null:
		return
	_commander_return = _commander.global_transform
	var spawn := room.get_commander_spawn()
	if spawn != null:
		_commander.global_position = spawn.global_position
	if _commander is CharacterBody3D:
		(_commander as CharacterBody3D).velocity = Vector3.ZERO
	var health := _commander.get(&"health") as HealthComponent
	if health != null and not health.died.is_connected(_on_commander_died):
		health.died.connect(_on_commander_died)
	if health != null:
		health.heal(ceili(health.max_hp * GameConfig.hazard_entry_min_hp_pct) - floori(health.get_precise_hp()))


func _move_commander_out() -> void:
	_disconnect_commander()
	if not is_instance_valid(_commander):
		return
	_commander.global_transform = _commander_return
	if _commander is CharacterBody3D:
		(_commander as CharacterBody3D).velocity = Vector3.ZERO


func _disconnect_commander() -> void:
	if not is_instance_valid(_commander):
		return
	var health := _commander.get(&"health") as HealthComponent
	if health != null and health.died.is_connected(_on_commander_died):
		health.died.disconnect(_on_commander_died)


# --- End ---------------------------------------------------------------------------------------

func _on_room_boss_state_changed(new_state: Enums.EnemyState, _old: Enums.EnemyState) -> void:
	if new_state != Enums.EnemyState.DEAD or not _active:
		return
	_boss_dead = true
	_queue_settle()


func _on_commander_died() -> void:
	if not _active:
		return
	_hero_dead = true
	_queue_settle()


func _queue_settle() -> void:
	if _settle_queued:
		return
	_settle_queued = true
	_settle.call_deferred()


## End of frame: a boss that died wins over a commander that fell the same frame; the commander
## still goes down outside after it.
func _settle() -> void:
	_settle_queued = false
	if not _active:
		return
	if _boss_dead:
		_finish(BOSS_DIED)
	elif _hero_dead:
		_finish(HERO_DIED)


func _finish(result: StringName) -> void:
	_active = false
	_intro = false
	# The game waits, paused, while the exit cinematic plays up to its white-out; the commander
	# is moved back behind the white and the cinematic then fades to the arena.
	var cinematic := await _play_exit_cinematic(result == HERO_DIED)
	var boss_state := {}
	if is_instance_valid(_room_boss) and not _boss_dead:
		boss_state = _room_boss.export_hp_state()
	_clear_room()
	TimeManager.set_arena_scale(1.0)
	_move_commander_out()
	if is_instance_valid(_commander):
		var state := _commander.get_node_or_null(^"HazardTrialState") as HazardTrialState
		if state != null:
			state.restore_outside()
	var arena_boss := _arena_boss
	_arena_boss = null
	if is_instance_valid(arena_boss):
		arena_boss.set_away_in_hazard(false)
		if _boss_dead:
			arena_boss.kill_as_commander()
		elif not boss_state.is_empty():
			arena_boss.import_hp_state(boss_state)
	EventBus.hazard_trial_exited.emit(result, 0, 0, 0.0, 0)
	if _hero_dead and is_instance_valid(_commander) and _commander.has_method(&"die"):
		_commander.call(&"die")
	if cinematic != null:
		cinematic.finish()


## Plays the exit cinematic up to its white-out. Null when it is off or there is no room.
func _play_exit_cinematic(hero_died: bool) -> HazardExitCinematic:
	var room := _room()
	if not GameConfig.hazard_exit_cinematic or room == null or not is_inside_tree():
		return null
	TimeManager.request_pause(TimeManager.REASON_HAZARD_OUTRO)
	var cinematic := HazardExitCinematic.new()
	get_tree().current_scene.add_child(cinematic)
	await cinematic.play(room, hero_died)
	TimeManager.release_pause(TimeManager.REASON_HAZARD_OUTRO)
	return cinematic


## Rewards are in RunState already; the room and the slow arena are dropped.
func _on_run_ended(_end_type: StringName, _summary: Dictionary) -> void:
	_cancel_pending_entry()
	if not _active:
		return
	_active = false
	_intro = false
	_disconnect_commander()
	_clear_room()
	TimeManager.set_arena_scale(1.0)
	if is_instance_valid(_arena_boss):
		_arena_boss.set_away_in_hazard(false)
	_arena_boss = null
	EventBus.hazard_trial_exited.emit(RUN_ENDED, 0, 0, 0.0, 0)


func _clear_room() -> void:
	if is_instance_valid(_pillars):
		_pillars.queue_free()
	_pillars = null
	if is_instance_valid(_room_boss):
		if _room_boss.state_changed.is_connected(_on_room_boss_state_changed):
			_room_boss.state_changed.disconnect(_on_room_boss_state_changed)
		_room_boss.queue_free()
	_room_boss = null


func _on_fortress_hp_changed(hp: int, _max_hp: int, delta: int) -> void:
	if not _active or delta >= 0 or hp <= 0 or TimeManager.game_time < _next_fortress_alert:
		return
	_next_fortress_alert = TimeManager.game_time + GameConfig.hazard_fortress_alert_cooldown
	EventBus.hazard_fortress_attacked.emit()


func _find_commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func _room() -> HazardRoom:
	return get_tree().get_first_node_in_group(&"hazard_room") as HazardRoom


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState
