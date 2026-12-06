extends CharacterBody3D

@export var stats: CharacterStats
@export var debug_aim_marker: Node3D
@export var debug_print_speed: bool = false
@export var _anim_player: AnimationPlayer
@export var stat_cards: StatCardTable
## Speed of the spinning clip while a channelled skill runs; same as the third combo hit by default.
@export var channel_spin_anim_speed: float = 2.2
## The part of the spinning clip that repeats while a channelled skill runs, in seconds inside the clip; one full turn so the body never jumps.
@export var channel_spin_loop_start: float = 0.48
@export var channel_spin_loop_end: float = 0.96

# Combat & hit constants
const COLLISION_LAYER_ENEMY: int = 3
const WEAPON_DATA_PATH := "res://data/weapons/%s.tres"
const WEAPON_SOURCE: StringName = &"weapon"
const WEAPON_DEALT_BONUS: StringName = &"weapon_dealt_bonus"
const COMBO_HIT3_ARC_DEG: float = 240.0
const STRIKE_RATIO_MELEE: float = 0.38
const STRIKE_RATIO_SPIN: float = 0.45
const ROTATION_LERP_SPEED: float = 16.0

# Animation clips
const ANIM_IDLE: StringName = &"general/Idle_A"
const ANIM_RUN: StringName = &"move/Running_A"
const ANIM_HIT: StringName = &"general/Hit_A"
const ANIM_DEATH: StringName = &"general/Death_A"
const ANIM_LAND: StringName = &"general/Spawn_Air"
const ANIM_CAST: StringName = &"ranged/Ranged_Magic_Raise"
const ANIM_SPAWN_GROUND: StringName = &"general/Spawn_Ground"
const ANIM_DODGE_FWD: StringName = &"advance/Dodge_Forward"
const ANIM_DODGE_BACK: StringName = &"advance/Dodge_Backward"
const ANIM_SKILL: StringName = &"simulation/Cheering"

const COMBO_ANIM_CLIPS: Array[StringName] = [
	&"melee/Melee_1H_Attack_Chop",
	&"melee/Melee_1H_Attack_Slice_Diagonal",
	&"melee/Melee_2H_Attack_Spinning"
]
const COMBO_ANIM_SPEEDS: Array[float] = [1.6, 1.6, 2.2]

const KNOCKBACK_DURATION: float = 0.25
const POST_ACTION_DURATION: float = 0.1

var aim_dir: Vector3 = Vector3.FORWARD
## Mouse point on the ground plane, Vector3.INF until the mouse has been seen or while the locked view looks above the horizon. Firebomb lands near it.
var aim_point: Vector3 = Vector3.INF
## One cached sector prism per arc kind (0: normal swing, 1: wide third hit), rebuilt only when the reach or arc changes.
var _sword_prisms: Array = [[], []]
var _sword_prism_keys: Array[Vector3] = [Vector3(-1, -1, -1), Vector3(-1, -1, -1)]
var _sword_query := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER)
var _chain_query := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER, 64)
var _chain_shape := CylinderShape3D.new()
var _equipped_weapon_data: WeaponData
var _weapon_run_state: RunState
var _weapon_model: Node
var _warned_weapon_mount := false
var is_commander_mode: bool = false
var is_deploying: bool = false
var is_dead: bool = false

var _knockback_velocity: Vector3 = Vector3.ZERO
var _knockback_decay: float = 0.0
# True if knockback was applied to velocity during this physics frame
var _was_pushed: bool = false
var _hit_reaction_timer: float = 0.0
var _post_action_timer: float = 0.0
var _post_action_facing_dir: Vector3 = Vector3.ZERO

# Last value sent on EventBus.aura_changed
var _aura_on: bool = false

# Stun state
## Slow, Stun and stun immunity (CMB-12). The three below are views of it.
var status := StatusComponent.new(StatusComponent.TARGET_COMMANDER)
var is_stunned: bool:
	get: return status.has(StatusComponent.STUN)
	set(value):
		if value == status.has(StatusComponent.STUN):
			return
		if value:
			status.set_time_left(StatusComponent.STUN, _max_stun_duration(), _stun_immunity_duration())
		else:
			status.remove(StatusComponent.STUN)
var _stun_timer: float:
	get: return status.time_left(StatusComponent.STUN)
	set(value): status.set_time_left(StatusComponent.STUN, value, _stun_immunity_duration())
var _stun_immunity_timer: float:
	get: return status.immunity_left(StatusComponent.STUN)
	set(value): status.set_immunity_left(StatusComponent.STUN, value)

# Skill state
var is_using_skill: bool = false
# Battle Cry roots the commander for its animation; active slot skills do not.
var _skill_locks_movement: bool = false
var _skill_timer: float = 0.0
var _battle_cry_cd_timer: float = 0.0
var _battle_cry_active_timer: float = 0.0

# Dodge state
var is_dodging: bool = false
var _dodge_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _is_backstep_dodge: bool = false

# Combat & Combo state
var is_attacking: bool = false
var current_combo_hit: int = 1
var _attack_timer: float = 0.0
var _strike_timer: float = 0.0
var _has_struck: bool = false
var _combo_reset_timer: float = 0.0
var _attack_strike_dir: Vector3 = Vector3.FORWARD
## Recovery after the third combo hit: game seconds since that hit ended, -1 when none runs. No
## walking until combo_hit3_move_lock (a dodge lifts that), no swing until combo_hit3_attack_lock.
var _hit3_recovery: float = -1.0
var _hit3_move_free: bool = false
## A short slide added to the velocity: the step of a swing or the recoil after the third hit.
var _shift_velocity: Vector3 = Vector3.ZERO
var _shift_timer: float = 0.0
## Game seconds a swing step takes.
const SWORD_STEP_DURATION: float = 0.1
## The aim direction taken when the skill started, which the model turns to for its length in the
## locked view.
var _skill_cast_dir: Vector3 = Vector3.FORWARD

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _debug_last_pos: Vector3
var _debug_timer: float = 0.0
var _cmd_input: CommanderInput
var _spawn_position: Vector3
var _wave_state: StringName = &""
var _is_low_hp: bool = false
## True while the camera is in the Hazard Trial frame.
var _view_locked: bool = false
var _third_person_view: bool = false

## Every gameplay read of a commander stat goes through this block.
var stat_block: StatBlock
var _stat_applier: StatCardApplier
var _mode_switch: ModeSwitch
## Keys 1-3: active skill slots, cooldowns and levels.
var skill_runner: SkillRunner
var hazard_trial_state: HazardTrialState
## The weapon swap key.
var weapon_swap: WeaponSwap
## The visit to the fortress quarter.
var town_state: TownState
## The countdown after a fall and the buff that follows.
var revive_state: CommanderRevive
## Items bought in the fortress quarter and the scroll cast.
var town_supplies: TownSupplies

@onready var _aim_pivot: Node3D = %AimPivot
@onready var health: HealthComponent = %Health


func _ready() -> void:
	add_to_group(&"commander")
	_weapon_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	_spawn_position = global_position
	_debug_last_pos = global_position
	_setup_stat_block()
	_setup_health()
	_setup_animation_player()
	_setup_input()
	_setup_emergency_repair()
	_setup_heal_channel()
	_setup_mode_switch()
	_setup_skill_runner()
	_setup_hazard_trial_state()
	_setup_weapon_swap()
	_setup_town_and_revive()
	EventBus.prep_started.connect(_on_prep_started)
	EventBus.cycle_flag_reward.connect(_on_cycle_flag_reward)
	EventBus.commander_mode_changed.connect(_on_mode_changed)
	EventBus.state_changed.connect(_on_wave_state_changed.unbind(1))
	EventBus.camera_frame_changed.connect(_on_camera_frame_changed)
	EventBus.camera_view_changed.connect(_on_camera_view_changed)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)
	EventBus.commander_enemy_killed.connect(_on_enemy_killed)
	EventBus.run_started.connect(_on_progression_reset)
	if PhoneInput.enabled:
		EventBus.run_started.connect(_mode_switch.start_at_command_post, CONNECT_DEFERRED)
	EventBus.level_up.connect(_on_level_up)
	_sync_wave_state()
	_sync_camera_view()
	_apply_equipped_weapon()
	_refresh_aura.call_deferred()


func _setup_stat_block() -> void:
	stat_block = StatBlock.new(stats)
	_stat_applier = StatCardApplier.new()
	_stat_applier.name = "StatCardApplier"
	_stat_applier.stat_block = stat_block
	_stat_applier.table = stat_cards
	_stat_applier.applied.connect(_on_stat_card_applied)
	add_child(_stat_applier)


## The fallback only covers a missing stats resource. Keys must exist in CharacterStats.
func get_stat(stat_key: StringName, fallback: float) -> float:
	return stat_block.get_value(stat_key) if stats != null else fallback


func _on_stat_card_applied(_card_id: StringName) -> void:
	var new_max := stat_block.get_max_hp()
	if new_max != health.max_hp:
		health.set_max_hp(new_max, true)


func _on_progression_reset() -> void:
	_on_level_up(0, 0)


func _on_level_up(level: int, _pending_picks: int) -> void:
	if stats == null:
		return
	if hazard_trial_state != null and hazard_trial_state.is_in_room():
		hazard_trial_state.apply_outside_level(level)
		return
	apply_level_modifiers(stat_block, level)
	var new_max := stat_block.get_max_hp()
	if new_max != health.max_hp:
		health.set_max_hp(new_max)


func apply_level_modifiers(block: StatBlock, level: int) -> void:
	block.set_add(&"commander_max_hp", &"commander_level", stats.get_level_hp_bonus(level))
	block.set_add(&"level_damage_bonus", &"commander_level", stats.damage_growth_per_level * level)


func is_in_hazard_room() -> bool:
	return hazard_trial_state != null and hazard_trial_state.is_in_room()


func get_level_damage_scale() -> float:
	return 1.0 + stat_block.get_add_total(&"level_damage_bonus")


func _get_sword_raw_damage() -> float:
	var base := stat_block.get_base(&"sword_damage") + stat_block.get_add_total(&"sword_damage")
	return base * get_level_damage_scale()


func _setup_health() -> void:
	if stats != null:
		health.max_hp = stat_block.get_max_hp()
		health.hp = health.max_hp

	health.hp_changed.connect(_on_hp_changed)
	health.died.connect(_on_died)
	EventBus.commander_hp_changed.emit.call_deferred(health.hp, health.max_hp)


## Used when _anim_player is not set in the scene (for example after set_script in a test).
## The imported model has its own AnimationPlayer next to the one with the commander clips,
## so the one that has ANIM_IDLE wins; otherwise the first one found is used.
func _setup_animation_player() -> void:
	if _anim_player != null:
		return
	var aps := find_children("*", "AnimationPlayer", true, false)
	for ap in aps:
		if (ap as AnimationPlayer).has_animation(ANIM_IDLE):
			_anim_player = ap as AnimationPlayer
			return
	if not aps.is_empty():
		_anim_player = aps[0] as AnimationPlayer


func _setup_emergency_repair() -> void:
	var repair := EmergencyRepair.new()
	repair.name = "EmergencyRepair"
	add_child(repair)


func _setup_heal_channel() -> void:
	var channel := HealChannel.new()
	channel.name = "HealChannel"
	add_child(channel)


func _setup_mode_switch() -> void:
	_mode_switch = ModeSwitch.new()
	_mode_switch.name = "ModeSwitch"
	add_child(_mode_switch)


func _setup_skill_runner() -> void:
	skill_runner = SkillRunner.new()
	skill_runner.name = "SkillRunner"
	skill_runner.caster = self
	skill_runner.stat_block = stat_block
	add_child(skill_runner)


func _setup_hazard_trial_state() -> void:
	hazard_trial_state = HazardTrialState.new()
	hazard_trial_state.name = "HazardTrialState"
	add_child(hazard_trial_state)


func _setup_weapon_swap() -> void:
	weapon_swap = WeaponSwap.new()
	weapon_swap.name = "WeaponSwap"
	add_child(weapon_swap)


func _setup_town_and_revive() -> void:
	town_state = TownState.new()
	town_state.name = "TownState"
	add_child(town_state)
	revive_state = CommanderRevive.new()
	revive_state.name = "Revive"
	add_child(revive_state)
	var revive_aura := preload("res://art/vfx/revive_aura.gd").new()
	revive_aura.name = "ReviveAura"
	add_child(revive_aura)
	town_supplies = TownSupplies.new()
	town_supplies.name = "TownSupplies"
	add_child(town_supplies)


func is_in_town() -> bool:
	return town_state != null and town_state.in_town


## Nothing outside can hurt or target the commander on the wall or in the fortress quarter.
func is_untouchable() -> bool:
	return is_commander_mode or is_in_town()


## Down, or inside the quarter while a wave is on the map: no building, upgrading or repairing.
func is_management_locked() -> bool:
	return is_dead or (is_in_town() and not town_state.can_manage())


## Factor of the revive buff on this commander's damage, read by DamageCalc.
func get_buff_dealt_mult(is_boss: bool) -> float:
	return revive_state.get_dealt_mult(is_boss) if revive_state != null else 1.0


## Ends every action in progress, its effects and its push, without spending anything.
func drop_actions() -> void:
	if town_supplies != null:
		town_supplies.cancel_cast()
	_cmd_input.discard()
	_knockback_velocity = Vector3.ZERO
	_knockback_decay = 0.0
	_hit_reaction_timer = 0.0
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO
	status.clear()
	_battle_cry_active_timer = 0.0
	if is_dodging:
		_end_dodge()
	if is_attacking:
		_interrupt_attack()
	_interrupt_skill()
	if skill_runner != null:
		skill_runner.stop_channel()


func refresh_aura() -> void:
	_refresh_aura()


## Stops what the commander is doing and plays the scroll cast, stretched to its length.
## Slows and other effects stay.
func begin_cast(seconds: float) -> void:
	_cmd_input.discard()
	if is_attacking:
		_interrupt_attack()
	_interrupt_skill()
	if skill_runner != null:
		skill_runner.stop_channel()
	velocity.x = 0.0
	velocity.z = 0.0
	if _anim_player != null and _anim_player.has_animation(ANIM_CAST):
		_anim_player.play(ANIM_CAST, 0.15, _anim_player.get_animation(ANIM_CAST).length / seconds)


func end_cast() -> void:
	if _anim_player != null and _anim_player.current_animation in [ANIM_CAST, ANIM_SPAWN_GROUND] \
			and _anim_player.has_animation(ANIM_IDLE):
		_anim_player.play(ANIM_IDLE, 0.15)


## End of the scroll cast: the ground clip played backwards, so the commander sinks.
func play_travel_sink(seconds: float) -> void:
	if _anim_player == null or not _anim_player.has_animation(ANIM_SPAWN_GROUND) or seconds <= 0.0:
		return
	var length := _anim_player.get_animation(ANIM_SPAWN_GROUND).length
	_anim_player.play(ANIM_SPAWN_GROUND, 0.1, -length / seconds, true)


## Arrival after the scroll: the ground clip played forward, sped up. Input waits for it.
func play_travel_rise(seconds: float) -> void:
	if _anim_player == null or not _anim_player.has_animation(ANIM_SPAWN_GROUND) or seconds <= 0.0:
		return
	var length := _anim_player.get_animation(ANIM_SPAWN_GROUND).length
	_anim_player.play(ANIM_SPAWN_GROUND, 0.0, length / seconds)
	town_state.lock_input(seconds)


## Standing still for the scroll. Moving, dodging or the mode key give the cast up.
func _is_held_by_cast(command: StringName, delta: float) -> bool:
	if town_supplies == null or not town_supplies.is_casting():
		return false
	if command == &"dodge" or command == &"mode_switch" or is_trying_to_move():
		town_supplies.cancel_cast()
		return false
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()
	town_supplies.tick_cast(delta)
	return true


## A fall that did not go through the health component: used after the Hazard Trial put the
## commander back outside.
func die() -> void:
	health.restore_state(0.0, health.max_hp, 0.0)
	_on_died()


## Lands in the fortress quarter at full HP. Cooldowns and weapon durability are kept.
func revive() -> void:
	drop_actions()
	is_dead = false
	health.restore_state(health.max_hp, health.max_hp, 0.0)
	var area := TownArea.find(get_tree())
	var at := area.revive_point.global_position if area != null and area.revive_point != null else _spawn_position
	town_state.enter(at)
	if _anim_player != null and _anim_player.has_animation(ANIM_LAND):
		_anim_player.play(ANIM_LAND)
		town_state.lock_input(_anim_player.get_animation(ANIM_LAND).length)
	elif _anim_player != null and _anim_player.has_animation(ANIM_IDLE):
		_anim_player.play(ANIM_IDLE)


func _setup_input() -> void:
	_cmd_input = CommanderInput.new()
	_cmd_input.name = "CommanderInput"
	if stats != null:
		_cmd_input.buffer_time = stats.input_buffer_time
	add_child(_cmd_input)


## The commander never walks into any of the spawn zones: a step that would end inside
## one is undone on the ground plane.
func _keep_out_of_spawn_zones(before: Vector3) -> void:
	for node in get_tree().get_nodes_in_group(&"spawn_zone"):
		var zone := node as Area3D
		if WaveManager.is_in_zone(zone, global_position) and not WaveManager.is_in_zone(zone, before):
			global_position.x = before.x
			global_position.z = before.z
			velocity.x = 0.0
			velocity.z = 0.0
			return


func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return

	if is_dead or (health != null and health.hp <= 0):
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= _gravity * delta
		move_and_slide()
		return

	# Checked before the stun branch so a stunned commander knocked into the void is recovered at once.
	if global_position.y < (stats.fall_y_threshold if stats else -5.0):
		_recover_from_fall()

	_update_cooldowns_and_timers(delta)
	_refresh_aura()

	if is_in_town():
		_physics_in_town(camera, delta)
		return

	if is_commander_mode:
		if _cmd_input.next_command(_command_busy_left) == &"mode_switch":
			_mode_switch.request()
		_cmd_input.discard()
		velocity = Vector3.ZERO
		move_and_slide()
		_play_idle_when_free()
		return

	if is_stunned:
		_cmd_input.discard()
		velocity.x = 0.0
		velocity.z = 0.0
		if not _knockback_velocity.is_zero_approx():
			velocity.x += _knockback_velocity.x
			velocity.z += _knockback_velocity.z
			_knockback_velocity = _knockback_velocity.move_toward(Vector3.ZERO, _knockback_decay * delta)
		if not is_on_floor():
			velocity.y -= _gravity * delta
		move_and_slide()
		if _anim_player != null and not _anim_player.is_playing() and _anim_player.has_animation(ANIM_IDLE):
			_anim_player.play(ANIM_IDLE, 0.2)
		return

	# A turn and a command can arrive in the same tick. Lock the strike or skill to this
	# camera direction before the command snapshots aim_dir and aim_point.
	_update_aim(camera)
	var command := _cmd_input.next_command(_command_busy_left)
	if _is_held_by_cast(command, delta):
		return
	if is_recalling() and ((command != &"" and command != &"mode_switch") or is_trying_to_move()):
		_mode_switch.interrupt_recall()
	if command == &"mode_switch":
		_mode_switch.request()
		command = &""
	_execute_command(command, camera)
	_keep_channel_spin_playing()

	if is_dodging:
		_update_dodge_movement(delta)
	elif (is_using_skill and _skill_locks_movement) or is_recalling():
		_update_skill_movement(delta)
		_play_idle_when_free()
	else:
		_update_movement(camera, delta)

	_was_pushed = false
	if not _knockback_velocity.is_zero_approx():
		_was_pushed = true
		velocity.x += _knockback_velocity.x
		velocity.z += _knockback_velocity.z
		_knockback_velocity = _knockback_velocity.move_toward(Vector3.ZERO, _knockback_decay * delta)
	if _shift_timer > 0.0:
		var shift_time := minf(delta, _shift_timer)
		var shift_share := shift_time / delta if delta > 0.0 else 0.0
		velocity.x += _shift_velocity.x * shift_share
		velocity.z += _shift_velocity.z * shift_share
		_shift_timer -= delta

	var before_move := global_position
	move_and_slide()
	_keep_out_of_spawn_zones(before_move)

	if is_dodging and _dodge_timer <= 0.0:
		_end_dodge()

	_update_aim(camera)
	_update_model_facing(delta)

	if debug_print_speed:
		_debug_report_speed(delta)


## In the fortress quarter the commander walks and dodges; the mode key opens the overview.
func _physics_in_town(camera: Camera3D, delta: float) -> void:
	_update_aim(camera)
	var command := _cmd_input.next_command(_command_busy_left)
	if command == &"mode_switch":
		town_state.toggle_overview()
	if town_state.overview or town_state.is_landing():
		_cmd_input.discard()
		velocity = Vector3.ZERO
		move_and_slide()
		if not town_state.is_landing():
			_play_idle_when_free()
		return
	if command == &"dodge":
		_execute_command(command, camera)
	if is_dodging:
		_update_dodge_movement(delta)
	else:
		_update_movement(camera, delta)
	move_and_slide()
	town_state.clamp_position()
	if is_dodging and _dodge_timer <= 0.0:
		_end_dodge()
	_update_aim(camera)
	_update_model_facing(delta)


func _update_cooldowns_and_timers(delta: float) -> void:
	if is_instance_valid(_weapon_run_state) and _weapon_run_state.chain_cd > 0.0:
		_weapon_run_state.chain_cd = maxf(0.0, _weapon_run_state.chain_cd - delta)
	if _hit_reaction_timer > 0.0:
		_hit_reaction_timer = maxf(0.0, _hit_reaction_timer - delta)

	if _post_action_timer > 0.0:
		_post_action_timer = maxf(0.0, _post_action_timer - delta)

	status.tick(delta)

	if _dodge_cooldown_timer > 0.0:
		var prev_cd := _dodge_cooldown_timer
		_dodge_cooldown_timer = maxf(0.0, _dodge_cooldown_timer - delta)
		var total_cd := stats.dodge_cooldown if stats else 1.5
		if _dodge_cooldown_timer == 0.0 or ceili(prev_cd) != ceili(_dodge_cooldown_timer):
			EventBus.skill_cooldown_changed.emit(&"dodge", _dodge_cooldown_timer, total_cd)

	if _battle_cry_cd_timer > 0.0:
		var prev_cd := _battle_cry_cd_timer
		_battle_cry_cd_timer = maxf(0.0, _battle_cry_cd_timer - delta)
		var total_cd := stats.skill_cooldown if stats else 12.0
		if _battle_cry_cd_timer == 0.0 or ceili(prev_cd) != ceili(_battle_cry_cd_timer):
			EventBus.skill_cooldown_changed.emit(&"battle_cry", _battle_cry_cd_timer, total_cd)

	if _battle_cry_active_timer > 0.0:
		_battle_cry_active_timer = maxf(0.0, _battle_cry_active_timer - delta)

	if is_using_skill:
		_skill_timer -= delta
		if _skill_timer <= 0.0:
			_end_skill()

	if is_attacking and not _has_struck:
		_strike_timer -= delta
		if _strike_timer <= 0.0:
			_has_struck = true
			_execute_sword_strike(current_combo_hit)

	if is_attacking:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_end_attack()

	if not is_attacking and _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			current_combo_hit = 1

	if _hit3_recovery >= 0.0:
		_hit3_recovery += delta
		if _hit3_recovery >= _hit3_attack_lock():
			_hit3_recovery = -1.0


## True when the commander stands free of any action, hit reaction or push.
func is_idle() -> bool:
	if is_dead or is_commander_mode or is_deploying or is_stunned or is_recalling():
		return false
	if is_attacking or is_dodging or is_using_skill:
		return false
	return _knockback_velocity.is_zero_approx()


func is_recalling() -> bool:
	return _mode_switch != null and _mode_switch.is_recalling()


func is_trying_to_move() -> bool:
	return not _move_input().is_zero_approx()


func get_wave_state() -> StringName:
	return _wave_state


## Movement and combat commands run for the whole battle, the PREP between waves included. An
## empty state means no wave system is running (isolated test scenes), so nothing is locked.
func _ground_actions_allowed() -> bool:
	return _wave_state in [&"", &"PREP", &"COMBAT", &"BOSS_COMBAT", &"HAZARD_TRIAL"]


func _move_input() -> Vector2:
	if not _ground_actions_allowed():
		return Vector2.ZERO
	return _cmd_input.get_move_vector()


## Game seconds until the commander can start the command. Dodge can cancel the recovery
## of an attack, other commands wait for it.
func _command_busy_left(command: StringName) -> float:
	var left := 0.0
	if is_dodging:
		left = maxf(left, _dodge_timer)
	if is_using_skill:
		left = maxf(left, _skill_timer)
	if is_attacking and command != &"dodge":
		# A skill cuts the recovery of a sword swing short, but not the swing before it lands.
		left = maxf(left, _attack_timer if not _is_skill_command(command) or not _has_struck else 0.0)
	if skill_runner != null and _is_skill_command(command):
		left = maxf(left, skill_runner.get_cooldown_left(_skill_slot(command)))
	if command == &"attack":
		left = maxf(left, attack_lock_left())
	return left


func _hit3_move_lock() -> float:
	return stats.combo_hit3_move_lock if stats != null else 0.2


func _hit3_attack_lock() -> float:
	return stats.combo_hit3_attack_lock if stats != null else 0.5


## Game seconds until a swing may start again after the third combo hit.
func attack_lock_left() -> float:
	if _hit3_recovery < 0.0:
		return 0.0
	return maxf(0.0, _hit3_attack_lock() - _hit3_recovery)


## True in the first part of the recovery after the third hit, until a dodge lifts it.
func is_move_locked() -> bool:
	return _hit3_recovery >= 0.0 and not _hit3_move_free and _hit3_recovery < _hit3_move_lock()


## Slides the commander `distance` along `direction` over `duration` game seconds.
func _start_shift(direction: Vector3, distance: float, duration: float) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.is_zero_approx() or distance <= 0.0 or duration <= 0.0:
		_stop_shift()
		return
	_shift_velocity = flat.normalized() * (distance / duration)
	_shift_timer = duration


func _stop_shift() -> void:
	_shift_velocity = Vector3.ZERO
	_shift_timer = 0.0


func _is_skill_command(command: StringName) -> bool:
	return command == &"skill_1" or command == &"skill_2" or command == &"skill_3"


## skill_1..3 -> slot 0..2.
func _skill_slot(command: StringName) -> int:
	return String(command).trim_prefix("skill_").to_int() - 1


func _execute_command(command: StringName, camera: Camera3D) -> void:
	if not _ground_actions_allowed() or is_deploying:
		return
	match command:
		&"dodge":
			_try_dodge(camera)
		&"battle_cry":
			_try_battle_cry()
		&"attack":
			_try_attack()
		&"skill_1", &"skill_2", &"skill_3":
			_try_skill(_skill_slot(command))


func _try_skill(slot: int) -> void:
	if is_commander_mode or is_dodging or is_using_skill or is_stunned:
		return
	if health != null and health.hp <= 0:
		return
	if skill_runner == null or not skill_runner.can_use(slot):
		return
	if is_attacking:
		_interrupt_attack()
	var data := skill_runner.activate(slot)
	if data == null:
		return
	is_using_skill = true
	_skill_cast_dir = aim_dir
	_skill_locks_movement = false
	var anim_time: float = stats.skill_animation_time if stats else 0.5
	_skill_timer = anim_time
	# Whirlwind shares the spinning swing of the third combo hit until it gets its own clip.
	var clip := COMBO_ANIM_CLIPS[2]
	if _anim_player != null and _anim_player.has_animation(clip):
		# A channelled skill keeps spinning at its own speed instead of fitting the cast lock.
		var speed := channel_spin_anim_speed
		if not skill_runner.is_channeling():
			speed = _anim_player.get_animation(clip).length / maxf(0.01, anim_time)
		_anim_player.play(clip, 0.05, speed)
		# play() keeps going from where the clip is when the third combo hit is already
		# playing it, so the skill would only show the tail of the spin.
		_anim_player.seek(0.0, true)


## Loops the spinning segment of the clip while the channel runs, and resumes it inside the loop
## when a hit clip cut it. Dodge and death play their own clips.
func _keep_channel_spin_playing() -> void:
	if skill_runner == null or not skill_runner.is_channeling():
		return
	if is_dodging or is_dead or is_stunned or _anim_player == null:
		return
	var clip := COMBO_ANIM_CLIPS[2]
	if not _anim_player.has_animation(clip):
		return
	if _anim_player.is_playing() and _anim_player.current_animation == clip:
		var pos := _anim_player.current_animation_position
		if pos >= channel_spin_loop_end:
			# Keep the overshoot so the loop phase stays even.
			_anim_player.seek(channel_spin_loop_start + (pos - channel_spin_loop_end), true)
		return
	# Cut by another clip or finished: resume inside the loop, skipping the wind-up.
	_anim_player.play(clip, 0.05, channel_spin_anim_speed)
	_anim_player.seek(channel_spin_loop_start, true)


func _try_dodge(camera: Camera3D) -> void:
	if is_commander_mode or is_dodging or _dodge_cooldown_timer > 0.0:
		return
	if is_attacking:
		_interrupt_attack()
	if skill_runner != null:
		skill_runner.stop_channel()
	_start_dodge(camera)


func _start_dodge(camera: Camera3D) -> void:
	var input := _move_input()
	var dodge_clip := ANIM_DODGE_FWD

	if not input.is_zero_approx():
		var cam_basis := camera.global_transform.basis
		var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
		_dodge_dir = (right * input.x + forward * (-input.y)).normalized()
		_is_backstep_dodge = false
	else:
		_dodge_dir = -aim_dir
		_is_backstep_dodge = true
		dodge_clip = ANIM_DODGE_BACK

	is_dodging = true
	_knockback_velocity = Vector3.ZERO
	_knockback_decay = 0.0
	# The dodge lifts the move lock of the third hit, not its attack lock.
	_hit3_move_free = true
	_stop_shift()
	_hit_reaction_timer = 0.0
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO
	_dodge_timer = stats.dodge_iframe if stats else 0.3
	_dodge_cooldown_timer = stats.dodge_cooldown if stats else 1.5

	set_collision_mask_value(COLLISION_LAYER_ENEMY, false)

	var total_cd := stats.dodge_cooldown if stats else 1.5
	EventBus.skill_cooldown_changed.emit(&"dodge", _dodge_cooldown_timer, total_cd)

	if _anim_player != null and _anim_player.has_animation(dodge_clip):
		var dodge_duration := stats.dodge_iframe if stats else 0.3
		var anim_len := _anim_player.get_animation(dodge_clip).length
		var speed := anim_len / maxf(0.01, dodge_duration)
		_anim_player.play(dodge_clip, 0.05, speed)


func _update_dodge_movement(delta: float) -> void:
	var dodge_dist := stats.dodge_distance if stats else 4.0
	var dodge_duration := stats.dodge_iframe if stats else 0.3
	var dodge_speed := dodge_dist / maxf(0.01, dodge_duration)

	velocity.x = _dodge_dir.x * dodge_speed
	velocity.z = _dodge_dir.z * dodge_speed

	if not is_on_floor():
		velocity.y -= _gravity * delta

	_dodge_timer -= delta


func _end_dodge() -> void:
	_post_action_facing_dir = aim_dir if _is_backstep_dodge else _dodge_dir
	_post_action_timer = POST_ACTION_DURATION
	is_dodging = false
	_is_backstep_dodge = false
	_dodge_timer = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	set_collision_mask_value(COLLISION_LAYER_ENEMY, true)


func _try_battle_cry() -> void:
	if is_commander_mode or is_dodging or is_using_skill or is_attacking or _battle_cry_cd_timer > 0.0:
		return
	if health != null and health.hp <= 0:
		return
	if skill_runner != null:
		skill_runner.stop_channel()
	_start_battle_cry()


func _start_battle_cry() -> void:
	is_using_skill = true
	_skill_cast_dir = aim_dir
	_skill_locks_movement = true
	var anim_time: float = stats.skill_animation_time if stats else 0.5
	_skill_timer = anim_time

	var total_cd: float = stats.skill_cooldown if stats else 12.0
	_battle_cry_cd_timer = total_cd
	_battle_cry_active_timer = stats.battle_cry_duration if stats else 4.0

	velocity.x = 0.0
	velocity.z = 0.0

	EventBus.skill_cooldown_changed.emit(&"battle_cry", _battle_cry_cd_timer, total_cd)

	if _anim_player != null and _anim_player.has_animation(ANIM_SKILL):
		var anim_len := _anim_player.get_animation(ANIM_SKILL).length
		var speed := anim_len / maxf(0.01, anim_time)
		_anim_player.play(ANIM_SKILL, 0.05, speed)

	_taunt_enemies_in_range()


func _update_skill_movement(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= _gravity * delta


func _end_skill() -> void:
	is_using_skill = false
	_skill_timer = 0.0


func _interrupt_skill() -> void:
	if is_using_skill:
		is_using_skill = false
		_skill_timer = 0.0


func _taunt_enemies_in_range() -> void:
	var radius: float = stats.battle_cry_radius if stats else 6.0
	var radius_sq: float = radius * radius
	var duration: float = stats.battle_cry_duration if stats else 4.0
	var enemies := get_tree().get_nodes_in_group(&"enemy")

	for enemy in enemies:
		var enemy_node := enemy as Node3D
		if enemy_node == null or not is_instance_valid(enemy_node) or enemy_node.is_queued_for_deletion():
			continue

		var diff := enemy_node.global_position - global_position
		diff.y = 0.0
		if diff.length_squared() <= radius_sq:
			if enemy_node.has_method("apply_commander_taunt"):
				enemy_node.apply_commander_taunt(self, duration)


func _update_movement(camera: Camera3D, delta: float) -> void:
	if is_attacking or is_move_locked():
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= _gravity * delta
		return

	if not _knockback_velocity.is_zero_approx():
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		var input := _move_input()
		var speed := get_move_speed()

		var cam_basis := camera.global_transform.basis
		var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()

		var dir := right * input.x + forward * (-input.y)
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed

	if not is_on_floor():
		velocity.y -= _gravity * delta

	if _anim_player != null and not is_attacking and not is_dodging and health.hp > 0:
		var is_playing_melee := _anim_player.is_playing() and _anim_player.current_animation.begins_with("melee/")
		var is_playing_hit := _anim_player.is_playing() and _anim_player.current_animation == ANIM_HIT
		var is_hit_locked := _hit_reaction_timer > 0.0 or not _knockback_velocity.is_zero_approx()

		if not is_playing_melee:
			if is_playing_hit and is_hit_locked:
				pass
			else:
				var horizontal_vel := Vector2(velocity.x, velocity.z)
				if horizontal_vel.length() > 0.1:
					_play_run()
				elif not is_playing_hit:
					if _anim_player.current_animation != ANIM_IDLE:
						_anim_player.play(ANIM_IDLE, 0.15)


## Turns the model to face direction at once (flattened to the ground). Used when the
## commander is placed somewhere with a set facing, such as the command post.
func face_toward(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.is_zero_approx():
		return
	aim_dir = flat.normalized()
	_aim_pivot.rotation.y = atan2(aim_dir.x, aim_dir.z)


## Standing still without moving input: replace the looping run clip, or an action clip
## that has finished, with idle. Action clips still playing are left to finish.
func _play_idle_when_free() -> void:
	if _anim_player == null or not _anim_player.has_animation(ANIM_IDLE):
		return
	if not _anim_player.is_playing() or _anim_player.current_animation == ANIM_RUN:
		_anim_player.play(ANIM_IDLE, 0.15)


func _update_aim(camera: Camera3D) -> void:
	if _is_view_locked():
		_aim_along_camera(camera)
		return
	if PhoneInput.enabled:
		var stick := _move_input()
		if not stick.is_zero_approx():
			var forward := flat_forward(camera.global_basis)
			aim_dir = (forward.cross(Vector3.UP) * stick.x - forward * stick.y).normalized()
		aim_point = Vector3.INF
		return
	var viewport := get_viewport()
	var mouse := viewport.get_mouse_position()

	if not viewport.get_visible_rect().has_point(mouse):
		return

	var ray_origin := camera.project_ray_origin(mouse)
	var ray_dir := camera.project_ray_normal(mouse)
	var hit: Variant = Plane(Vector3.UP, global_position.y).intersects_ray(ray_origin, ray_dir)

	if hit == null:
		return

	var hit_point: Vector3 = hit
	aim_point = hit_point
	if debug_aim_marker:
		debug_aim_marker.global_position = hit_point

	var to_target := hit_point - global_position
	to_target.y = 0.0

	if to_target.length_squared() >= 0.0001:
		aim_dir = to_target.normalized()


## True while the camera is in the Hazard Trial frame or the third-person view is on, even
## when the cursor is free. The lock covers the aim only: the model still faces the way it moves.
func _is_view_locked() -> bool:
	return _view_locked or _third_person_view


## The Hazard Trial frame locks the aim to the camera, whether or not the cursor is captured, so
## holding Alt to reach the Leave button does not move the aim.
func _on_camera_frame_changed(frame: StringName) -> void:
	_view_locked = frame == &"HAZARD_TRIAL"


## The third-person view locks the aim to the camera the same way, in the corridor too.
func _on_camera_view_changed(view: StringName) -> void:
	_third_person_view = view == &"THIRD_PERSON"


## Locked view: the commander aims the way the camera faces, so attacks go where the view points.
## aim_point is where the middle of the screen meets the ground at the commander's feet; looking
## above the horizon leaves no such point, so it is INF and Firebomb lands the full range ahead.
func _aim_along_camera(camera: Camera3D) -> void:
	var forward := flat_forward(camera.global_basis)
	if not forward.is_zero_approx():
		aim_dir = forward
	var centre := get_viewport().get_visible_rect().get_center()
	var hit: Variant = Plane(Vector3.UP, global_position.y).intersects_ray(
			camera.project_ray_origin(centre), camera.project_ray_normal(centre))
	aim_point = hit if hit != null else Vector3.INF
	if debug_aim_marker and hit != null:
		debug_aim_marker.global_position = hit


## The way the commander moves on the ground, zero while it stands still.
func _move_facing() -> Vector3:
	if Vector2(velocity.x, velocity.z).length() <= 0.1:
		return Vector3.ZERO
	return Vector3(velocity.x, 0.0, velocity.z).normalized()


## Plays the run clip forwards. Left alone when it already runs.
func _play_run() -> void:
	if _anim_player.current_animation == ANIM_RUN and _anim_player.get_playing_speed() > 0.0:
		return
	_anim_player.play(ANIM_RUN, 0.15)


## A camera's facing laid on the ground, zero when it looks straight up or down.
static func flat_forward(basis: Basis) -> Vector3:
	var f := Vector3(-basis.z.x, 0.0, -basis.z.z)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.ZERO


func _update_model_facing(delta: float) -> void:
	_turn_model(delta, _move_facing())


## Turns the model for the action going on. free_dir is where it turns when no action sets the
## facing: the way it moves; zero keeps it.
func _turn_model(delta: float, free_dir: Vector3) -> void:
	var target_dir := Vector3.ZERO
	var snap_instantly := false

	if is_attacking:
		target_dir = _attack_strike_dir
		snap_instantly = true
	elif is_dodging:
		target_dir = aim_dir if _is_backstep_dodge else _dodge_dir
		snap_instantly = true
	elif is_using_skill:
		# The locked view keeps the direction taken at the start, so turning the camera mid-skill
		# does not turn the model; otherwise it follows the mouse aim as before.
		target_dir = _skill_cast_dir if _is_view_locked() else aim_dir
		snap_instantly = false
	elif _was_pushed:
		target_dir = -_knockback_velocity.normalized()
		snap_instantly = false
	elif _post_action_timer > 0.0 and not _post_action_facing_dir.is_zero_approx():
		if not free_dir.is_zero_approx():
			var t := 1.0 - clampf(_post_action_timer / POST_ACTION_DURATION, 0.0, 1.0)
			if _post_action_facing_dir.dot(free_dir) < -0.999:
				target_dir = free_dir
			else:
				target_dir = _post_action_facing_dir.slerp(free_dir, t).normalized()
		else:
			target_dir = _post_action_facing_dir
		snap_instantly = false
	else:
		target_dir = free_dir

	if not target_dir.is_zero_approx():
		var target_yaw := atan2(target_dir.x, target_dir.z)
		if snap_instantly:
			_aim_pivot.rotation.y = target_yaw
		else:
			var weight := 1.0 - exp(-ROTATION_LERP_SPEED * delta)
			_aim_pivot.rotation.y = lerp_angle(_aim_pivot.rotation.y, target_yaw, weight)


func _try_attack() -> void:
	if is_commander_mode or is_dodging or is_attacking or is_using_skill:
		return
	if attack_lock_left() > 0.0:
		return
	if skill_runner != null and skill_runner.is_channeling():
		return
	_start_attack(current_combo_hit)


func _start_attack(hit_index: int) -> void:
	is_attacking = true
	current_combo_hit = hit_index
	_has_struck = false
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO

	var interval := get_stat(&"attack_interval", 0.45 / _weapon_attack_speed())
	_attack_timer = interval

	var hit_ratio := STRIKE_RATIO_SPIN if hit_index == 3 else STRIKE_RATIO_MELEE
	_strike_timer = interval * hit_ratio
	_combo_reset_timer = 0.0

	_attack_strike_dir = aim_dir
	_aim_pivot.rotation.y = atan2(_attack_strike_dir.x, _attack_strike_dir.z)

	# Each swing steps forward, unless an enemy already stands in reach (no slipping through it).
	var step: float = stats.sword_step_distance if stats != null else 0.0
	if step > 0.0 and not _enemy_in_sword_reach(hit_index):
		_start_shift(_attack_strike_dir, step, SWORD_STEP_DURATION)

	_play_attack_animation(current_combo_hit)


## True when a living enemy stands inside the area the swing `hit_index` would hit from here.
func _enemy_in_sword_reach(hit_index: int) -> bool:
	if stats == null or not is_inside_tree():
		return false
	var arc_deg: float = COMBO_HIT3_ARC_DEG if hit_index == 3 else stats.sword_arc_deg
	for body in _query_sword_hits(get_stat(&"sword_range", 2.2), arc_deg, 1 if hit_index == 3 else 0):
		var enemy := body as Enemy
		if enemy != null and not enemy.is_dead:
			return true
	return false


func _end_attack() -> void:
	is_attacking = false
	_attack_timer = 0.0
	_has_struck = false

	_post_action_facing_dir = _attack_strike_dir
	_post_action_timer = POST_ACTION_DURATION
	if current_combo_hit >= 3:
		current_combo_hit = 1
		_combo_reset_timer = 0.0
		_start_hit3_recovery()
	else:
		current_combo_hit += 1
		_combo_reset_timer = stats.combo_window if stats else 0.35


## The third hit ends in a recovery: the commander recoils combo_hit3_recoil back over the move lock.
func _start_hit3_recovery() -> void:
	_hit3_recovery = 0.0
	_hit3_move_free = false
	var recoil: float = stats.combo_hit3_recoil if stats != null else 0.0
	_start_shift(-_attack_strike_dir, recoil, _hit3_move_lock())


func _interrupt_attack() -> void:
	var struck := _has_struck
	is_attacking = false
	_stop_shift()
	_attack_timer = 0.0
	_has_struck = false
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO

	if struck:
		if current_combo_hit >= 3:
			current_combo_hit = 1
			_combo_reset_timer = 0.0
		else:
			current_combo_hit += 1
			_combo_reset_timer = stats.combo_window if stats else 0.35
	else:
		current_combo_hit = 1
		_combo_reset_timer = 0.0


func _play_attack_animation(combo_step: int) -> void:
	if _anim_player == null:
		return

	var idx := clampi(combo_step - 1, 0, 2)
	var anim_clip: StringName = COMBO_ANIM_CLIPS[idx]
	var anim_speed: float = COMBO_ANIM_SPEEDS[idx] * _weapon_attack_speed()

	if _anim_player.has_animation(anim_clip):
		_anim_player.play(anim_clip, 0.05, anim_speed)


func _execute_sword_strike(combo_step: int) -> void:
	if stats == null:
		return

	var max_range: float = get_stat(&"sword_range", 2.2)
	var arc_deg: float = COMBO_HIT3_ARC_DEG if combo_step == 3 else stats.sword_arc_deg

	var max_targets: int = stats.sword_max_targets
	var sword_raw := _get_sword_raw_damage()
	# The sword pushes nothing by itself: a unit is pushed only while its poise is broken.
	var knockback: float = 0.0
	var poise: int = [stats.poise_hit1, stats.poise_hit2, stats.poise_hit3][clampi(combo_step - 1, 0, 2)]

	if combo_step == 3:
		sword_raw *= stats.combo_hit3_mult

	var hits := _query_sword_hits(max_range, arc_deg, 1 if combo_step == 3 else 0)
	var candidates: Array[Dictionary] = []
	for body in hits:
		if body == self or not body.has_method("take_damage"):
			continue

		# Enemies are measured to the nearest point of their hurt shape; other nodes to their centre.
		var enemy_body := body as Enemy
		if enemy_body != null and enemy_body.is_dead:
			continue
		var aim_point: Vector3 = enemy_body.get_flat_hit_point(global_position) if enemy_body != null else body.global_position
		var to_target := aim_point - global_position
		to_target.y = 0.0
		var dist := to_target.length()

		var angle: float = 0.0
		if not to_target.is_zero_approx():
			angle = _attack_strike_dir.angle_to(to_target.normalized())

		var entity_id: int = body.get("entity_id") if "entity_id" in body else body.get_instance_id()
		candidates.append({
			"body": body,
			"distance": dist,
			"angle": angle,
			"id": entity_id,
			"dir": to_target.normalized() if not to_target.is_zero_approx() else _attack_strike_dir
		})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(a.distance, b.distance):
			return a.distance < b.distance
		if not is_equal_approx(a.angle, b.angle):
			return a.angle < b.angle
		return a.id < b.id
	)

	var target_count := mini(candidates.size(), max_targets)
	for i in range(target_count):
		var target_data: Dictionary = candidates[i]
		var target_node: Node = target_data.body
		if target_node == null or not is_instance_valid(target_node) or target_node.is_queued_for_deletion():
			continue
		var hit_dir: Vector3 = target_data.dir

		var info := DamageInfo.outgoing(
			sword_raw,
			get_sword_dealt_mult(),
			stats.sword_damage_type,
			self,
			knockback,
			hit_dir
		)
		info.poise_damage = poise

		if not target_node is Enemy and "provoked_by_player" in target_node:
			target_node.set("provoked_by_player", true)

		if target_node.has_method("take_damage"):
			target_node.take_damage(info)


## Owners whose hurt box touches the sword's sector prism. `slot` picks the cached prism (0 normal, 1 wide hit).
func _query_sword_hits(reach: float, arc_deg: float, slot: int) -> Array[Node3D]:
	var height: float = stats.sword_hit_height
	var key := Vector3(reach, arc_deg, height)
	var count := 1 if arc_deg <= 180.0 else 2
	if _sword_prism_keys[slot] != key or _sword_prisms[slot].size() != count:
		_sword_prisms[slot] = HitboxQuery.make_sector_prism(reach, arc_deg, height)
		_sword_prism_keys[slot] = key
	_sword_query.set_shapes(_sword_prisms[slot])
	var flat_dir := Vector3(_attack_strike_dir.x, 0.0, _attack_strike_dir.z)
	if flat_dir.is_zero_approx():
		flat_dir = Vector3.FORWARD
	var origin := global_position + Vector3(0.0, stats.sword_hit_center_y - height * 0.5, 0.0)
	var xform := Transform3D(Basis.looking_at(flat_dir.normalized(), Vector3.UP), origin)
	return _sword_query.hit(get_world_3d().direct_space_state, xform)


## Total dealt multiplier for sword hits: 1 + sum of the percentage bonuses.
func get_sword_dealt_mult() -> float:
	return 1.0 + stat_block.get_mul_total(&"sword_damage") + get_weapon_dealt_bonus()


func on_weapon_hit(target: Enemy, info: DamageInfo) -> void:
	var weapon := _equipped_weapon_data
	if weapon == null:
		return
	var sword_raw := _get_sword_raw_damage()
	match weapon.effect_id:
		&"slow":
			target.apply_slow(weapon.get_param(&"frost_slow_pct"), weapon.get_param(&"frost_duration"), info.damage_type)
		&"burn":
			target.apply_burn(sword_raw * weapon.get_param(&"burn_total_pct"), weapon.get_param(&"burn_duration"),
				info.damage_type, self, get_sword_dealt_mult())
		&"chain":
			_chain_weapon_hit(target, info.damage_type, weapon, sword_raw)


func can_start_weapon_chain() -> bool:
	if _equipped_weapon_data == null or _equipped_weapon_data.effect_id != &"chain":
		return false
	if not is_instance_valid(_weapon_run_state):
		_weapon_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	return _weapon_run_state != null and _weapon_run_state.chain_cd <= 0.0


func _chain_weapon_hit(target: Enemy, damage_type: Enums.DamageType, weapon: WeaponData, sword_raw: float) -> void:
	if not can_start_weapon_chain():
		return
	_weapon_run_state.chain_cd = weapon.get_param(&"chain_cooldown")
	EventBus.skill_cooldown_changed.emit(&"chain_lightning", _weapon_run_state.chain_cd, _weapon_run_state.chain_cd)
	var raw := sword_raw * weapon.get_param(&"chain_damage_pct")
	var visited: Array[Enemy] = []
	var current := target
	var radius: float = weapon.get_param(&"chain_radius")
	for index in int(weapon.get_param(&"chain_max_targets")):
		if current == null:
			break
		visited.append(current)
		var bolt := DamageInfo.outgoing(raw, get_sword_dealt_mult(), damage_type, self)
		bolt.is_weapon_effect = true
		current.take_damage(bolt)
		var next: Enemy = null
		var nearest := radius
		for owner_node in _chain_hits(current, radius):
			var candidate := owner_node as Enemy
			if candidate == null or candidate in visited or candidate.is_dead or candidate.spawn_grace or candidate.is_queued_for_deletion():
				continue
			if candidate.in_hazard_room != target.in_hazard_room:
				continue
			var distance := sqrt(candidate.flat_hit_distance_sq(current.global_position))
			if next == null or distance < nearest or (is_equal_approx(distance, nearest) and _weapon_target_id(candidate) < _weapon_target_id(next)):
				next = candidate
				nearest = distance
		current = next


## Enemies whose hurt box touches a vertical cylinder of `radius` around `center_node`.
func _chain_hits(center_node: Enemy, radius: float) -> Array[Node3D]:
	_chain_shape.radius = radius
	_chain_shape.height = stats.sword_hit_height
	_chain_query.set_shape(_chain_shape)
	var origin := center_node.global_position + Vector3(0.0, stats.sword_hit_center_y, 0.0)
	return _chain_query.hit(get_world_3d().direct_space_state, Transform3D(Basis.IDENTITY, origin))


func _weapon_target_id(target: Node) -> int:
	return int(target.get("entity_id")) if "entity_id" in target else target.get_instance_id()


func get_weapon_dealt_bonus() -> float:
	_refresh_weapon_dealt_bonus()
	return stat_block.get_add_total(WEAPON_DEALT_BONUS)


func _refresh_weapon_dealt_bonus() -> void:
	var bonus := _rampage_bonus()
	if not is_equal_approx(stat_block.get_add_total(WEAPON_DEALT_BONUS), bonus):
		stat_block.set_add(WEAPON_DEALT_BONUS, WEAPON_SOURCE, bonus)


func _rampage_bonus() -> float:
	var weapon := _equipped_weapon_data
	if weapon == null or weapon.effect_id != &"rampage":
		return 0.0
	var hp_ratio := health.get_health_ratio()
	if hp_ratio <= weapon.get_param(&"rampage_hp_lo"):
		return weapon.get_param(&"rampage_bonus_lo")
	if hp_ratio <= weapon.get_param(&"rampage_hp_mid"):
		return weapon.get_param(&"rampage_bonus_mid")
	if hp_ratio <= weapon.get_param(&"rampage_hp_hi"):
		return weapon.get_param(&"rampage_bonus_hi")
	return 0.0


func take_damage(damage_input: Variant) -> void:
	if is_dead or is_untouchable() or _wave_state == &"BOSS_INTRO":
		return

	var info: DamageInfo = null
	if damage_input is DamageInfo:
		info = damage_input
	elif damage_input is int:
		info = DamageInfo.new(damage_input, Enums.DamageType.SLASH)
	else:
		return

	if is_instance_valid(info.source) and info.source is Enemy and info.source.in_hazard_room != is_in_hazard_room():
		return
	if (is_dodging or is_deploying) and info.damage_type != Enums.DamageType.TRUE:
		return

	var final_amount: int = info.amount
	if info.damage_type != Enums.DamageType.TRUE and stats != null and info.amount > 0:
		var buff_armor: float = revive_state.get_armor_bonus() if revive_state != null else 0.0
		var effective_armor: float = clampf(stat_block.get_value(&"armor_pct") + buff_armor, 0.0, GameConfig.commander_armor_cap)
		var skill_mult: float = stats.battle_cry_damage_mult if _battle_cry_active_timer > 0.0 else 1.0
		final_amount = maxi(1, ceili(float(info.amount) * (1.0 - effective_armor) * skill_mult))

	var processed_info := DamageInfo.new(
		final_amount,
		info.damage_type,
		info.source,
		info.knockback_force,
		info.hit_direction
	)
	health.take_damage(processed_info)

	var can_knockback: bool = not is_dodging and not is_deploying and not is_commander_mode
	if can_knockback and info.knockback_force > 0.0 and health.hp > 0:
		var kb_dir := info.hit_direction
		kb_dir.y = 0.0
		if kb_dir.length_squared() > 0.001:
			kb_dir = kb_dir.normalized()
		elif info.source is Node3D:
			var from_source: Vector3 = global_position - (info.source as Node3D).global_position
			from_source.y = 0.0
			if from_source.length_squared() > 0.001:
				kb_dir = from_source.normalized()
			else:
				kb_dir = -Vector3(sin(_aim_pivot.rotation.y), 0.0, cos(_aim_pivot.rotation.y))
		else:
			kb_dir = -Vector3(sin(_aim_pivot.rotation.y), 0.0, cos(_aim_pivot.rotation.y))
		var kb_duration: float = KNOCKBACK_DURATION
		var kb_speed: float = (info.knockback_force * 2.0) / kb_duration
		_knockback_velocity = kb_dir * kb_speed
		_knockback_decay = kb_speed / kb_duration
		_stop_shift()
		# A knockback cuts the sword swing short; a running skill goes on. Plain hits never interrupt.
		if is_attacking:
			_interrupt_attack()

	if not is_attacking and not is_dodging and not is_using_skill and health.hp > 0:
		_hit_reaction_timer = KNOCKBACK_DURATION
		if _anim_player != null and _anim_player.has_animation(ANIM_HIT):
			_anim_player.play(ANIM_HIT, 0.05)


## Poison pools call this each tick (CMB-13). Commander mode takes no new effect (CMB-15).
func apply_slow_status() -> bool:
	if is_untouchable() or is_deploying or is_dead or (health != null and health.hp <= 0):
		return false
	var pct: float = stats.commander_slow_pct if stats != null else 0.4
	var max_dur: float = stats.commander_slow_max_duration if stats != null else 3.0
	return status.apply(StatusComponent.SLOW, pct, max_dur, max_dur)


func get_move_speed() -> float:
	return get_stat(&"move_speed", 6.0) * (1.0 - status.strength(StatusComponent.SLOW))


func _max_stun_duration() -> float:
	return stats.max_stun_duration if stats != null else 1.5


func _stun_immunity_duration() -> float:
	return stats.stun_immunity_duration if stats != null else 3.0


func apply_stun(duration: float = -1.0) -> bool:
	if is_untouchable() or is_dodging or is_deploying:
		return false
	if health != null and health.hp <= 0:
		return false
	var max_dur := _max_stun_duration()
	var target_dur := max_dur if duration < 0.0 else duration
	if not status.apply(StatusComponent.STUN, 1.0, target_dur, max_dur, _stun_immunity_duration()):
		return false

	if is_attacking:
		_interrupt_attack()
	if is_using_skill:
		_interrupt_skill()
	if _mode_switch != null:
		_mode_switch.interrupt_recall()
	if town_supplies != null:
		town_supplies.cancel_cast()
	_stop_shift()

	_refresh_aura()
	_hit_reaction_timer = 0.0
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO
	velocity.x = 0.0
	velocity.z = 0.0

	if _anim_player != null and _anim_player.has_animation(ANIM_HIT):
		_anim_player.play(ANIM_HIT, 0.05)

	return true


func _on_hp_changed(current_hp: int, max_hp: int) -> void:
	_refresh_weapon_dealt_bonus()
	EventBus.commander_hp_changed.emit(current_hp, max_hp)
	_update_low_hp(health.get_precise_hp(), max_hp)


func _on_enemy_killed(killer: Node) -> void:
	if killer == self and not is_untouchable() and not is_dead:
		health.heal_fractional(health.max_hp * stat_block.get_value(&"lifesteal_pct"))
		if not is_instance_valid(_weapon_run_state):
			_weapon_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
		if _weapon_run_state != null:
			_weapon_run_state.wear_equipped_weapon()


func _update_low_hp(current_hp: float, max_hp: int) -> void:
	var threshold: float = stats.commander_low_hp_warning_pct if stats else 0.25
	var is_low := current_hp > 0.0 and current_hp < max_hp * threshold
	if is_low != _is_low_hp:
		_is_low_hp = is_low
		EventBus.commander_low_hp_changed.emit(is_low)


## The wave system may have entered its first state before the commander was spawned,
## so read the current one instead of waiting for the next state_changed. Without a wave
## manager the state stays empty and nothing is locked. The PREP heal is not run here:
## it belongs to entering PREP, which this commander did not see.
func _sync_wave_state() -> void:
	var wave_manager := get_tree().get_first_node_in_group(&"wave_manager")
	if wave_manager == null or not ("wave_state" in wave_manager):
		return
	# An out-of-range value would crash the lookup, so keep the previous state instead.
	var state_names := Enums.WaveState.keys()
	var index: int = wave_manager.wave_state
	if index >= 0 and index < state_names.size():
		_wave_state = StringName(state_names[index])


## The camera rig may have sent its view and frame before this commander existed (a respawn in
## the third-person view), so read the current ones instead of waiting for the next change.
func _sync_camera_view() -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig")
	if rig == null or not rig.has_method(&"get_view"):
		return
	_on_camera_view_changed(rig.get_view())
	_on_camera_frame_changed(rig.get_frame())


## Weapon range goes into the StatBlock as a multiplier on the base sword range.
func _on_weapon_equipped(weapon_id: StringName) -> void:
	_apply_weapon(weapon_id)


## A commander that appears after the weapon was equipped still picks it up.
func _apply_equipped_weapon() -> void:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state != null:
		_apply_weapon(run_state.equipped_weapon)


func _apply_weapon(weapon_id: StringName) -> void:
	var path := WEAPON_DATA_PATH % weapon_id
	_equipped_weapon_data = load(path) as WeaponData if ResourceLoader.exists(path) else null
	var weapon := _equipped_weapon_data
	_swap_weapon_model(weapon)
	if weapon == null:
		push_warning("Commander: no WeaponData at %s, the sword keeps the base range" % path)
	var range_mult := weapon.range_mult if weapon != null else 1.0
	stat_block.set_mul(&"sword_range", WEAPON_SOURCE, range_mult - 1.0)
	stat_block.set_mul(&"attack_interval", WEAPON_SOURCE, 1.0 / _weapon_attack_speed() - 1.0)
	_refresh_weapon_dealt_bonus()


func _weapon_group_node(group: StringName) -> Node3D:
	if not is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group(group):
		if node is Node3D and is_ancestor_of(node):
			return node as Node3D
	return null


func _swap_weapon_model(weapon: WeaponData) -> void:
	if is_instance_valid(_weapon_model):
		_weapon_model.free()
	_weapon_model = null
	var default_model := _weapon_group_node(&"weapon_default_model")
	if default_model != null:
		default_model.show()
	if weapon == null or weapon.model == null:
		return
	var mount := _weapon_group_node(&"weapon_mount")
	if mount == null or default_model == null:
		if not _warned_weapon_mount:
			_warned_weapon_mount = true
			push_warning("Commander: weapon_mount and weapon_default_model groups are required for weapon models")
		return
	_weapon_model = weapon.model.instantiate()
	mount.add_child(_weapon_model)
	default_model.hide()


func _weapon_attack_speed() -> float:
	var weapon := _equipped_weapon_data
	if weapon == null or weapon.effect_id != &"swift":
		return 1.0
	var speed := weapon.get_param(&"swift_attack_speed_mult", 1.0)
	return speed if is_finite(speed) and speed > 0.0 else 1.0


func _on_wave_state_changed(new_state: StringName) -> void:
	_wave_state = new_state


func _on_prep_started(_cleared_wave: int, _prestige_gain: int, _seconds_left: float) -> void:
	_grant_prep_heal()


## A cycle flag called early pays the same heal as a PREP.
func _on_cycle_flag_reward(_flag_wave: int, _prestige_gain: int) -> void:
	_grant_prep_heal()


## The PREP reward of the commander. In the Hazard Trial room it goes to the HP left outside.
func _grant_prep_heal() -> void:
	var heal_pct: float = stats.prep_heal_pct if stats else 0.10
	if hazard_trial_state != null and hazard_trial_state.is_in_room():
		hazard_trial_state.heal_outside(heal_pct)
	elif not is_dead:
		health.heal(floori(float(health.max_hp) * heal_pct))


## Falling out of the map costs a fraction of max HP as TRUE damage but never kills.
func _recover_from_fall() -> void:
	if is_dodging:
		_end_dodge()
	if is_attacking:
		_interrupt_attack()
	velocity = Vector3.ZERO
	_knockback_velocity = Vector3.ZERO
	_stop_shift()
	global_position = _find_deploy_position()

	var hp_before := health.hp
	var fall_pct: float = stats.fall_damage_pct if stats else 0.15
	var amount := mini(ceili(float(health.max_hp) * fall_pct), health.hp - 1)
	if amount > 0:
		take_damage(DamageInfo.new(amount, Enums.DamageType.TRUE))
	print("Commander fell off the map: moved to deploy point, lost %d HP" % (hp_before - health.hp))


func _find_deploy_position() -> Vector3:
	var area := TownArea.find(get_tree()) if is_in_town() else null
	if area != null and area.revive_point != null:
		return area.revive_point.global_position
	if _mode_switch != null:
		return _mode_switch.find_deploy_position()
	var scene := get_tree().current_scene
	var marker := scene.find_child("DeployPoint", true, false) as Node3D if scene != null else null
	return marker.global_position if marker != null else _spawn_position


func _on_died() -> void:
	if hazard_trial_state != null and hazard_trial_state.is_in_room():
		return
	if is_dead:
		return
	is_dead = true
	_cmd_input.discard()
	_knockback_velocity = Vector3.ZERO
	_knockback_decay = 0.0
	_stop_shift()
	_hit3_recovery = -1.0
	_hit_reaction_timer = 0.0
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO
	status.clear()
	if is_dodging:
		_end_dodge()
	if is_attacking:
		_interrupt_attack()
	_interrupt_skill()
	if skill_runner != null:
		skill_runner.stop_channel()
	_refresh_aura()
	if _anim_player != null and _anim_player.has_animation(ANIM_DEATH):
		_anim_player.play(ANIM_DEATH)
	EventBus.commander_died.emit()


func _on_mode_changed(mode: StringName) -> void:
	is_commander_mode = (mode == &"COMMANDER")
	if is_commander_mode:
		_knockback_velocity = Vector3.ZERO
		_knockback_decay = 0.0
		_stop_shift()
		_hit3_recovery = -1.0
		_hit_reaction_timer = 0.0
		_post_action_timer = 0.0
		_post_action_facing_dir = Vector3.ZERO
		if is_dodging:
			_end_dodge()
		if is_attacking:
			_interrupt_attack()
		_interrupt_skill()
		_battle_cry_active_timer = 0.0
	_refresh_aura()


## Frontline aura source: on in Frontline (dodging included), off while Stunned,
## Recalling, Deploying, dead or in Commander mode. Towers read this on each scan.
func is_aura_source() -> bool:
	return (not is_untouchable() and not is_dead and not is_stunned
		and not is_deploying and not is_recalling()
		and health != null and health.hp > 0)


## Emits EventBus.aura_changed only when the source state flips, in the frame it flips.
func _refresh_aura() -> void:
	var on := is_aura_source()
	if on == _aura_on:
		return
	_aura_on = on
	EventBus.aura_changed.emit(on)


func _debug_report_speed(delta: float) -> void:
	var moved := Vector2(global_position.x - _debug_last_pos.x, global_position.z - _debug_last_pos.z)
	_debug_last_pos = global_position
	_debug_timer += delta
	var flat_velocity := Vector2(velocity.x, velocity.z)

	if _debug_timer < 0.5 or flat_velocity.is_zero_approx():
		return

	_debug_timer = 0.0
	print("velocity: %.3f m/s | moved: %.3f m/s | expected: %.3f m/s" % [
		flat_velocity.length(), moved.length() / delta, get_stat(&"move_speed", 6.0)])
