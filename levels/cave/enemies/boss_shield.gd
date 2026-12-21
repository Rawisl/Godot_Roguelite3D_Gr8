extends "res://levels/cave/enemies/two_head_boss.gd"
## Khien Mo, the tomb shields. Its two shields take most of a hit from the front and it turns
## slowly. From afar it charges straight: lead the charge into a rock or a wall and it lies dazed,
## open from every side.

const Pillar := preload("res://levels/cave/enemies/rock_pillar.gd")

const BASH := &"shield_bash"
const CHARGE := &"shield_charge"
const DAZED := &"shield_dazed"
const QUAKE := &"shield_quake"

const BLOCK_ARC := 140.0
const BLOCK_TAKEN_MULT := 0.2
const DAZED_TAKEN_MULT := 1.5
const DAZED_SECONDS := 3.2
const SPARK_GAP := 0.2

const BASH_REACH := 4.0
const BASH_ARC := 140.0
const BASH_WARNING := 0.8
const BASH_DAMAGE := 1.1
const CHARGE_MIN := 4.0
const CHARGE_MAX := 22.0
const CHARGE_REACH := 18.0
const CHARGE_WIDTH := 3.0
const CHARGE_WARNING := 1.1
const CHARGE_SPEED := 13.0
const CHARGE_DAMAGE := 1.6
const CHARGE_HIT := 2.0
const CHARGE_COOLDOWN := 8.0
## Stamps when the commander stays behind it.
const QUAKE_RADIUS := 4.4
const QUAKE_WARNING := 1.3
const QUAKE_COOLDOWN := 9.0
const PILLARS := 4
const PILLAR_RING := 7.5

var pillars: Array[Node3D] = []

var _charge_left := 1.0
var _quake_left := 4.0
var _spark_left := 0.0
var _aim := Vector3.FORWARD
var _struck := false
var _ran := Vector3.ZERO


func _tick_cooldowns(delta: float) -> void:
	_charge_left = maxf(0.0, _charge_left - delta)
	_quake_left = maxf(0.0, _quake_left - delta)
	_spark_left = maxf(0.0, _spark_left - delta)


## True while a blow of info is taken on the shields.
func blocks_hit(info: DamageInfo) -> bool:
	if info == null or is_dead or move == DAZED or info.is_dot or info.is_true or info.typeless:
		return false
	var from := info.source as Node3D
	if from == null:
		return false
	var offset := from.global_position - global_position
	offset.y = 0.0
	return offset.length_squared() < 0.01 or rad_to_deg(_facing().angle_to(offset)) <= BLOCK_ARC * 0.5


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super(info)
	if move == DAZED:
		return mult * DAZED_TAKEN_MULT
	return mult * BLOCK_TAKEN_MULT if info != null and blocks_hit(info) else mult


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var done := super(damage_input, p_damage_type)
	if _spark_left <= 0.0 and damage_input is DamageInfo and blocks_hit(damage_input):
		_spark_left = SPARK_GAP
		Fx.flash(get_parent(), global_position + _facing() * 1.3 + Vector3.UP * 1.6, Color(1.0, 0.85, 0.45), 1.8)
		Fx.arc(get_parent(), global_position + Vector3.UP * 1.6, rotation.y, 1.5, Color(1.0, 0.85, 0.45), 100.0, 0.0)
	return done


## Walking or squaring up it comes round no faster than its turn rate, so it can be flanked.
func _physics_process(delta: float) -> void:
	var before := rotation.y
	super(delta)
	if not is_dead and move == &"" and not spawn_grace:
		rotation.y = rotate_toward(before, rotation.y, get_turn_rate_rad() * delta * TimeManager.arena_scale_for(self))


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	if distance <= BASH_REACH * size and is_in_front(cmd):
		return BASH
	if distance <= QUAKE_RADIUS * size and not is_in_front(cmd) and _quake_left <= 0.0:
		return QUAKE
	if _charge_left <= 0.0 and distance >= CHARGE_MIN * size and distance <= CHARGE_MAX * size:
		return CHARGE
	return &""


func _siege_move() -> StringName:
	return BASH


func _close_reach() -> float:
	return BASH_REACH * _size()


func _begin(id: StringName, _target: Node3D) -> void:
	match id:
		BASH:
			play_anim(&"melee/Melee_Block_Attack", 0.45 / BASH_WARNING)
			_sound(&"slash")
			_warn_arc(BASH, _facing(), BASH_REACH * _size(), BASH_ARC, BASH_WARNING)
		CHARGE:
			_raise_pillars()
			_aim = _facing()
			_struck = false
			play_anim(&"melee/Melee_Blocking")
			_sound(&"downswing")
			_warn_line(CHARGE, _aim, CHARGE_REACH, CHARGE_WIDTH, CHARGE_WARNING)
		QUAKE:
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / QUAKE_WARNING)
			_sound(&"downswing")
			_warn_circle(QUAKE, global_position, QUAKE_RADIUS * _size(), QUAKE_WARNING)


func _tick_move(delta: float) -> void:
	var model := get_node(^"Model") as Node3D
	match move:
		BASH:
			if _strikes == 0 and move_time >= BASH_WARNING:
				_strikes = 1
				var reach := BASH_REACH * _size()
				Fx.arc(get_parent(), global_position + Vector3.UP * 1.3, rotation.y, reach, Fx.PALE, BASH_ARC)
				EventBus.screen_shake_requested.emit(0.3, &"cave_enemy")
				_strike_hero_arc(_facing(), reach, BASH_ARC, BASH_DAMAGE, 14.0)
				if not _at_hero:
					_execute_melee_strike()
			model.position.z = 0.7 if _strikes > 0 else -0.3 * move_time / BASH_WARNING
			if move_time >= BASH_WARNING + 0.6:
				_end_move()
		CHARGE:
			_tick_charge(delta)
		QUAKE:
			if _strikes == 0 and move_time >= QUAKE_WARNING:
				_strikes = 1
				_quake_left = QUAKE_COOLDOWN
				_sound(&"impact")
				var radius := QUAKE_RADIUS * _size()
				Fx.ring(get_parent(), global_position, radius * 1.15, Fx.PALE, 0.45)
				Fx.cracks(get_parent(), global_position, radius, 2.0)
				Fx.spikes(get_parent(), global_position, radius * 0.8, 14, 1.4, 0.04)
				EventBus.screen_shake_requested.emit(0.45, &"cave_enemy")
				_strike_hero(global_position, radius, 1.2, 8.0)
			if move_time >= QUAKE_WARNING + 0.8:
				_end_move()
		DAZED:
			model.rotation.x = 0.35
			if move_time >= DAZED_SECONDS:
				_end_move()


func _tick_charge(delta: float) -> void:
	var model := get_node(^"Model") as Node3D
	if move_time < CHARGE_WARNING:
		# Drawing back behind the shields.
		model.rotation.x = -0.18 * move_time / CHARGE_WARNING
		_ran = global_position
		return
	model.rotation.x = 0.3
	if _strikes == 0:
		_strikes = 1
		_charge_left = CHARGE_COOLDOWN
		play_anim(&"move/Running_A", 1.3)
	var run := move_time - CHARGE_WARNING
	var step := CHARGE_SPEED * delta
	# Held up short of its step, it has run into the wall.
	var moved := Vector2(global_position.x - _ran.x, global_position.z - _ran.z).length()
	_ran = global_position
	if run > 0.15 and moved < step * 0.3:
		_crash(null)
		return
	for pillar in pillars:
		if is_instance_valid(pillar) and _flat_distance(pillar.global_position + -_aim * 0.4) < Pillar.RADIUS + 1.0:
			_crash(pillar)
			return
	velocity.x = _aim.x * CHARGE_SPEED
	velocity.z = _aim.z * CHARGE_SPEED
	if not _struck:
		var cmd := _get_valid_commander()
		if cmd != null and _flat_distance(cmd.global_position) <= CHARGE_HIT * _size():
			_struck = true
			_strike_hero(global_position, CHARGE_HIT * _size() + 0.2, CHARGE_DAMAGE, 16.0)
	if run >= CHARGE_REACH / CHARGE_SPEED:
		_end_move()


func _crash(pillar: Node3D) -> void:
	_sound(&"impact")
	if pillar != null:
		pillars.erase(pillar)
		pillar.call(&"shatter")
	var at := _ahead(1.2) + Vector3.UP
	Fx.flash(get_parent(), at, Fx.PALE, 4.0, 0.25)
	Fx.shards(get_parent(), at, 18, 3.4, 0.4, 0.7)
	EventBus.screen_shake_requested.emit(0.7, &"cave_enemy")
	velocity.x = 0.0
	velocity.z = 0.0
	move = DAZED
	move_time = 0.0
	_warnings.clear()
	play_anim(&"general/Hit_A", 0.25)
	_show_stun_stars(true)


## Tops the field up to PILLARS rocks round the commander.
func _raise_pillars() -> void:
	pillars = pillars.filter(func(pillar: Node3D) -> bool: return is_instance_valid(pillar) and not pillar.is_queued_for_deletion())
	var cmd := _get_valid_commander()
	if pillars.size() >= 2 or cmd == null:
		return
	var map := get_world_3d().navigation_map
	for i in PILLARS:
		var turn := TAU * i / PILLARS + PI * 0.25 + randf_range(-0.3, 0.3)
		var at := cmd.global_position + Vector3(cos(turn), 0.0, sin(turn)) * PILLAR_RING
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			at = NavigationServer3D.map_get_closest_point(map, at)
		at.y = 0.0
		if _flat_distance(at) < 3.0 or at.distance_to(cmd.global_position) < 3.0:
			continue
		var pillar := Pillar.new()
		get_parent().add_child(pillar)
		pillar.global_position = at
		pillars.append(pillar)


func _clear_move() -> void:
	super()
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.position = Vector3.ZERO
	_show_stun_stars(false)


func _on_cut(id: StringName) -> void:
	if id == CHARGE:
		_charge_left = CHARGE_COOLDOWN


func _on_boss_gone() -> void:
	for pillar in pillars:
		if is_instance_valid(pillar):
			pillar.call(&"shatter")
	pillars.clear()


func _exit_tree() -> void:
	for pillar in pillars:
		if is_instance_valid(pillar):
			pillar.queue_free()
	super()
