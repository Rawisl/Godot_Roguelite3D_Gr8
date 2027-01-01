extends "res://levels/cave/enemies/two_head_boss.gd"
## Khien Mo, the tomb shields. Its two shields take most of a hit from the front and it turns
## slowly. From afar it charges straight: lead the charge into a rock or a wall and it lies dazed,
## open from every side. A commander the charge runs over is thrown aside, off its line. With the
## charge spent it leaps, shields first, onto where the commander stands.

const Pillar := preload("res://levels/cave/enemies/rock_pillar.gd")
const BossFx := preload("res://levels/cave/enemies/boss_fx.gd")
## Seconds between two throws of stones off its feet as it charges.
const KICK_GAP := 0.14

const BASH := &"shield_bash"
const CHARGE := &"shield_charge"
const DAZED := &"shield_dazed"
const QUAKE := &"shield_quake"
const LEAP := &"shield_leap"


var pillars: Array[Node3D] = []

var _charge_left := 1.0
var _quake_left := 4.0
var _leap_left := 6.0
var _leap_from := Vector3.ZERO
var _spark_left := 0.0
var _aim := Vector3.FORWARD
var _struck := false
var _ran := Vector3.ZERO
## What it wears while it charges (BossFx.run).
var _trail: Node3D

static var _shield_data_defaults: CaveShieldBossData

## This boss's numbers, from its data (CaveShieldBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _shield_data() -> CaveShieldBossData:
	if data is CaveShieldBossData:
		return data as CaveShieldBossData
	if _shield_data_defaults == null:
		_shield_data_defaults = CaveShieldBossData.new()
	return _shield_data_defaults


func _tick_cooldowns(delta: float) -> void:
	_charge_left = maxf(0.0, _charge_left - delta)
	_quake_left = maxf(0.0, _quake_left - delta)
	_leap_left = maxf(0.0, _leap_left - delta)
	_spark_left = maxf(0.0, _spark_left - delta)


## True while a blow of info is taken on the shields.
func blocks_hit(info: DamageInfo) -> bool:
	if info == null or is_dead or move == DAZED or info.is_dot or info.is_true or info.typeless or info.guard_break > 0.0:
		return false
	var from := info.source as Node3D
	if from == null:
		return false
	var offset := from.global_position - global_position
	offset.y = 0.0
	return offset.length_squared() < 0.01 or rad_to_deg(_facing().angle_to(offset)) <= _shield_data().block_arc * 0.5


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super(info)
	if move == DAZED:
		return mult * _shield_data().dazed_taken_mult
	return mult * _shield_data().block_taken_mult if info != null and blocks_hit(info) else mult


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var done := super(damage_input, p_damage_type)
	if _spark_left <= 0.0 and damage_input is DamageInfo and blocks_hit(damage_input):
		_spark_left = _shield_data().spark_gap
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
	if distance <= _shield_data().shield_bash_reach * size and is_in_front(cmd):
		return BASH
	if distance <= _shield_data().quake_radius * size and not is_in_front(cmd) and _quake_left <= 0.0:
		return QUAKE
	if _charge_left <= 0.0 and distance >= _shield_data().shield_charge_min * size and distance <= _shield_data().shield_charge_max * size:
		return CHARGE
	if _leap_left <= 0.0 and distance >= _shield_data().leap_min * size and distance <= _shield_data().leap_max * size:
		return LEAP
	return &""


func _siege_move() -> StringName:
	return BASH


func _close_reach() -> float:
	return _shield_data().shield_bash_reach * _size()


func _begin(id: StringName, target: Node3D) -> void:
	match id:
		LEAP:
			_leap_from = global_position
			_spot = _landing(target)
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / (_shield_data().leap_crouch + _shield_data().leap_flight))
			_sound(&"downswing")
			_warn_circle(LEAP, _spot, _shield_data().leap_radius * _size(), _shield_data().leap_crouch + _shield_data().leap_flight)
		BASH:
			play_anim(&"melee/Melee_Block_Attack", 0.45 / _shield_data().shield_bash_warning)
			_sound(&"slash")
			_warn_arc(BASH, _facing(), _shield_data().shield_bash_reach * _size(), _shield_data().shield_bash_arc, _shield_data().shield_bash_warning)
		CHARGE:
			_raise_pillars()
			_aim = _facing()
			_struck = false
			play_anim(&"melee/Melee_Blocking")
			_sound(&"downswing")
			_warn_line(CHARGE, _aim, _shield_data().shield_charge_reach, _shield_data().shield_charge_width, _shield_data().shield_charge_warning)
			_flare_pillars_ahead()
		QUAKE:
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / _shield_data().quake_warning)
			_sound(&"downswing")
			_warn_circle(QUAKE, global_position, _shield_data().quake_radius * _size(), _shield_data().quake_warning)


func _tick_move(delta: float) -> void:
	var model := get_node(^"Model") as Node3D
	match move:
		BASH:
			if _strikes == 0 and move_time >= _shield_data().shield_bash_warning:
				_strikes = 1
				var reach := _shield_data().shield_bash_reach * _size()
				Fx.arc(get_parent(), global_position + Vector3.UP * 1.3, rotation.y, reach, BossFx.GOLD, _shield_data().shield_bash_arc)
				Fx.flash(get_parent(), _ahead(reach * 0.6) + Vector3.UP * 1.3, BossFx.GOLD, reach * 0.8, 0.2)
				BossFx.sparks(get_parent(), _ahead(reach * 0.5) + Vector3.UP * 1.2, 14, 1.6, _facing() * reach * 0.6, BossFx.GOLD)
				Fx.cloud(get_parent(), _ahead(reach * 0.6) + Vector3.UP * 0.3, reach * 0.35, 10, 0.9, BossFx.DUST)
				_strike_hero_arc(_facing(), reach, _shield_data().shield_bash_arc, _shield_data().shield_bash_damage, 14.0)
				if not _at_hero:
					_execute_melee_strike()
			# Drawn back, driven out behind the shields, then brought home, all in one motion.
			var hit := _shield_data().shield_bash_warning
			model.position.z = _drive(hit, -0.3 * smoothstep(0.0, hit, move_time), 0.7) * (1.0 - smoothstep(hit + 0.15, hit + 0.6, move_time))
			if move_time >= _shield_data().shield_bash_warning + 0.6:
				_end_move()
		CHARGE:
			_tick_charge(delta)
		LEAP:
			_tick_leap()
		QUAKE:
			if _strikes == 0 and move_time >= _shield_data().quake_warning:
				_strikes = 1
				_quake_left = _shield_data().quake_cooldown
				_sound(&"impact")
				var radius := _shield_data().quake_radius * _size()
				BossFx.tomb_blow(get_parent(), global_position, radius)
				_strike_hero(global_position, radius, 1.2, 8.0)
			if move_time >= _shield_data().quake_warning + 0.8:
				_end_move()
		DAZED:
			model.rotation.x = lerpf(model.rotation.x, 0.35, 0.2)
			if move_time >= _shield_data().dazed_seconds:
				_end_move()


func _tick_charge(delta: float) -> void:
	var model := get_node(^"Model") as Node3D
	if move_time < _shield_data().shield_charge_warning:
		# Drawing back behind the shields.
		model.rotation.x = -0.18 * move_time / _shield_data().shield_charge_warning
		_ran = global_position
		return
	model.rotation.x = _drive(_shield_data().shield_charge_warning + 0.08, -0.18, 0.3, 0.16)
	if _strikes == 0:
		_strikes = 1
		_charge_left = _shield_data().shield_charge_cooldown
		play_anim(&"move/Running_A", 1.3)
		_trail = BossFx.run(self, _size())
		Fx.cloud(get_parent(), global_position + Vector3.UP * 0.3, 1.6, 12, 1.2, BossFx.DUST)
	var run := move_time - _shield_data().shield_charge_warning
	var step := _shield_data().shield_charge_speed * delta
	if fmod(run, KICK_GAP) < delta:
		BossFx.stones(get_parent(), _ahead(-0.6) + Vector3.UP * 0.2, 3, 1.6, 0.17, -_aim * 1.2)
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
	velocity.x = _aim.x * _shield_data().shield_charge_speed
	velocity.z = _aim.z * _shield_data().shield_charge_speed
	if not _struck:
		var cmd := _get_valid_commander()
		if cmd != null and _flat_distance(cmd.global_position) <= _shield_data().shield_charge_hit * _size():
			_struck = true
			# Thrown off the charge's line, to the side it stood on, not carried on ahead of it.
			var side := _aim.cross(Vector3.UP)
			if side.dot(cmd.global_position - global_position) < 0.0:
				side = -side
			_strike_hero(global_position, _shield_data().shield_charge_hit * _size() + 0.2, _shield_data().shield_charge_damage, 9.0, side)
	if run >= _shield_data().shield_charge_reach / _shield_data().shield_charge_speed:
		_end_move()


## Where the leap comes down: on the commander, held to ground it can walk.
func _landing(target: Node3D) -> Vector3:
	var at := target.global_position if target != null else _ahead(_shield_data().leap_min)
	return _floor_spot(at, global_position.y)


## Crouched behind the shields, then up in an arc and down on the warned ring.
func _tick_leap() -> void:
	var model := get_node(^"Model") as Node3D
	if move_time < _shield_data().leap_crouch:
		model.rotation.x = -0.2 * move_time / _shield_data().leap_crouch
		model.position.y = -0.25 * move_time / _shield_data().leap_crouch
		var to := _spot - global_position
		if Vector2(to.x, to.z).length_squared() > 0.01:
			rotation.y = atan2(to.x, to.z)
		return
	var air := clampf((move_time - _shield_data().leap_crouch) / _shield_data().leap_flight, 0.0, 1.0)
	if _strikes == 0:
		model.rotation.x = _drive(_shield_data().leap_crouch + 0.08, -0.2, 0.25, 0.16)
		model.position.y = 4.0 * _shield_data().leap_height * air * (1.0 - air) - 0.25 * (1.0 - air)
		var flat := _leap_from.lerp(_spot, air)
		global_position = Vector3(flat.x, global_position.y, flat.z)
		velocity = Vector3.ZERO
		if air >= 1.0:
			_strikes = 1
			_leap_left = _shield_data().leap_cooldown
			model.position.y = 0.0
			_settling = true
			var radius := _shield_data().leap_radius * _size()
			_sound(&"impact")
			BossFx.tomb_blow(get_parent(), _spot, radius)
			EventBus.screen_shake_requested.emit(0.55, &"cave_boss")
			_strike_hero(_spot, radius, _shield_data().leap_damage, _shield_data().leap_knockback)
	if move_time >= _shield_data().leap_crouch + _shield_data().leap_flight + 0.7:
		_end_move()


func _crash(pillar: Node3D) -> void:
	_sound(&"impact")
	if pillar != null:
		pillars.erase(pillar)
		pillar.call(&"shatter")
	var at := _ahead(1.2) + Vector3.UP
	Fx.flash(get_parent(), at, BossFx.GOLD, 4.4, 0.25)
	BossFx.stones(get_parent(), at, 16, 3.4, 0.3, -_aim * 1.5)
	BossFx.sparks(get_parent(), at, 18, 2.6, -_aim, BossFx.GOLD)
	Fx.cloud(get_parent(), at, 1.8, 14, 1.3, BossFx.DUST)
	_drop_trail()
	EventBus.screen_shake_requested.emit(0.7, &"cave_boss")
	velocity.x = 0.0
	velocity.z = 0.0
	move = DAZED
	move_time = 0.0
	_warnings.clear()
	play_anim(&"general/Hit_A", 0.25)
	_show_stun_stars(true)


## The rocks the charge about to start would run into light up, so the player sees the way out.
func _flare_pillars_ahead() -> void:
	for pillar in pillars:
		if not is_instance_valid(pillar) or not pillar.has_method(&"flare"):
			continue
		var to := pillar.global_position - global_position
		to.y = 0.0
		var ahead := to.dot(_aim)
		if ahead > 0.0 and ahead <= _shield_data().shield_charge_reach and (to - _aim * ahead).length() <= _shield_data().shield_charge_width * 0.5 + Pillar.RADIUS + 1.0:
			pillar.call(&"flare")


## Tops the field up to pillars rocks round the commander.
func _raise_pillars() -> void:
	pillars = pillars.filter(func(pillar: Node3D) -> bool: return is_instance_valid(pillar) and not pillar.is_queued_for_deletion())
	var cmd := _get_valid_commander()
	if pillars.size() >= 2 or cmd == null:
		return
	for i in _shield_data().pillars:
		var turn := TAU * i / _shield_data().pillars + PI * 0.25 + _roll_range(-0.3, 0.3)
		var at := _floor_spot(cmd.global_position + Vector3(cos(turn), 0.0, sin(turn)) * _shield_data().pillar_ring,
				global_position.y if in_hazard_room else 0.0)
		if _flat_distance(at) < 3.0 or at.distance_to(cmd.global_position) < 3.0:
			continue
		var pillar := Pillar.new()
		get_parent().add_child(pillar)
		pillar.global_position = at
		pillars.append(pillar)


func _clear_move() -> void:
	super()
	_drop_trail()
	_show_stun_stars(false)


func _drop_trail() -> void:
	BossFx.end_run(_trail)
	_trail = null


func _on_cut(id: StringName) -> void:
	if id == CHARGE:
		_charge_left = _shield_data().shield_charge_cooldown
	elif id == LEAP:
		_leap_left = _shield_data().leap_cooldown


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
