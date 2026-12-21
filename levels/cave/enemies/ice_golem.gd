extends "res://levels/cave/enemies/cave_boss.gd"
## The cave's own boss. It walks and picks targets as the campaign's bosses do (BossEnemy), and
## fights with four moves of its own: a two-fist slam that drives ice up in front of it, a wide
## backhand, a boulder of ice thrown at a commander that keeps away (it leaves frozen ground), and,
## once its stone skin cracks, three rings of spikes running outward. Each shows its ground before
## it lands.

const Pool := preload("res://levels/cave/enemies/frost_pool.gd")
const Clips := preload("res://levels/cave/enemies/golem_clips.gd")
const Rubble := preload("res://levels/cave/enemies/ice_rubble.gd")

const SLAM := &"golem_slam"
const SWEEP := &"golem_sweep"
const THROW := &"golem_throw"
const ERUPT := &"golem_erupt"

## Metres, at size 1.
const SLAM_AHEAD := 2.0
const SLAM_RADIUS := 2.1
const SLAM_PICK := 3.1
const SWEEP_REACH := 3.6
const SWEEP_ARC := 210.0
const ERUPT_PICK := 7.5
const THROW_MIN := 5.0
const THROW_MAX := 20.0
const THROW_RADIUS := 2.0
## The boulder flies flat and hard: metres a second along the ground, and how long at least and most.
const THROW_SPEED := 17.0
const THROW_FLIGHT_MIN := 0.42
const THROW_FLIGHT_MAX := 0.85
const ROCK_GRAVITY := 24.0
const ROCK_RADIUS := 0.75
## Clip second it breaks the boulder out of the floor.
const THROW_TEAR := 0.42
## Outer edge of each ring, in the order they go off.
const ERUPT_RINGS: Array[float] = [3.2, 5.6, 8.0]

## Blows as shares of the data's damage.
const SLAM_DAMAGE := 1.5
const SWEEP_DAMAGE := 1.0
const THROW_DAMAGE := 1.1
const ERUPT_DAMAGE := 1.2

const THROW_COOLDOWN := 8.0
const ERUPT_COOLDOWN := 15.0

var _throw_left := 2.0
var _erupt_left := 1.0
var _rock: MeshInstance3D
var _rock_from := Vector3.ZERO
var _rock_velocity := Vector3.ZERO
var _rock_spin := Vector3.RIGHT
var _flight := THROW_FLIGHT_MAX
var _last_close: StringName = &""


func _tick_cooldowns(delta: float) -> void:
	_throw_left = maxf(0.0, _throw_left - delta)
	_erupt_left = maxf(0.0, _erupt_left - delta)


func _close_reach() -> float:
	return SWEEP_REACH * _size()


func _siege_move() -> StringName:
	return SLAM


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	if current_phase == Enums.BossPhase.EXPOSED and _erupt_left <= 0.0 and distance <= ERUPT_PICK * size:
		return ERUPT
	if distance <= SWEEP_REACH * size:
		# Round its side or back only the backhand reaches.
		if not is_in_front(cmd) or distance > SLAM_PICK * size:
			return SWEEP
		return SWEEP if _last_close == SLAM else SLAM
	if _throw_left <= 0.0 and distance >= THROW_MIN * size and distance <= THROW_MAX * size:
		return THROW
	return &""


func _begin(id: StringName, target: Node3D) -> void:
	var size := _size()
	match id:
		SLAM:
			_last_close = SLAM
			play_anim(&"golem/Slam")
			_spot = _ahead(SLAM_AHEAD * size)
			_sound(&"downswing")
			_warn_circle(SLAM, _spot, SLAM_RADIUS * size, Clips.SLAM_HIT)
		SWEEP:
			_last_close = SWEEP
			play_anim(&"golem/Sweep")
			_sound(&"slash")
			_warnings.append([SWEEP, global_position])
			EventBus.melee_telegraph_started.emit(SWEEP, global_position, _facing(), SWEEP_REACH * size,
					SWEEP_ARC, 0.0, Clips.SWEEP_HIT)
		THROW:
			play_anim(&"golem/Throw")
			_spot = Vector3(target.global_position.x, global_position.y, target.global_position.z)
			_flight = clampf(_flat_distance(_spot) / THROW_SPEED, THROW_FLIGHT_MIN, THROW_FLIGHT_MAX)
			_warn_circle(THROW, _spot, THROW_RADIUS * size, Clips.THROW_RELEASE + _flight)
		ERUPT:
			play_anim(&"golem/Erupt")
			_warn_circle(ERUPT, global_position, ERUPT_RINGS[0] * size, Clips.ERUPT_HITS[0])


func _tick_move(_delta: float) -> void:
	var size := _size()
	match move:
		SLAM:
			if _strikes == 0 and move_time >= Clips.SLAM_HIT:
				_strikes = 1
				_land_slam(size)
			if move_time >= Clips.SLAM_LENGTH:
				_end_move()
		SWEEP:
			if _strikes == 0 and move_time >= Clips.SWEEP_HIT:
				_strikes = 1
				_land_sweep(size)
			if move_time >= Clips.SWEEP_LENGTH:
				_end_move()
		THROW:
			_tick_throw(size)
		ERUPT:
			if _strikes < ERUPT_RINGS.size() and move_time >= Clips.ERUPT_HITS[_strikes]:
				_land_ring(_strikes, size)
				_strikes += 1
			if move_time >= Clips.ERUPT_LENGTH:
				_erupt_left = ERUPT_COOLDOWN
				_end_move()


func _land_slam(size: float) -> void:
	_sound(&"impact")
	var holder := get_parent()
	Fx.flash(holder, _spot + Vector3.UP * 0.5, Fx.PALE, 3.4 * size, 0.2)
	Rubble.burst(holder, _spot, 10, 4.5, 0.24 * size)
	Fx.cracks(holder, _spot, SLAM_RADIUS * size, 2.0)
	Fx.ring(holder, _spot, SLAM_RADIUS * size * 1.2, Fx.PALE, 0.45)
	Fx.spikes(holder, _spot, SLAM_RADIUS * size * 0.45, 6, 0.9, 0.02)
	Fx.spikes(holder, _spot, SLAM_RADIUS * size * 0.85, 11, 1.4, 0.1)
	Fx.shards(holder, _spot + Vector3.UP * 0.3, 16, 3.2, 0.32, 0.65)
	Fx.cloud(holder, _spot + Vector3.UP * 0.2, SLAM_RADIUS * size * 0.7, 18, 1.0, Fx.FROST)
	EventBus.screen_shake_requested.emit(0.5, &"cave_enemy")
	_strike_hero(_spot, SLAM_RADIUS * size, SLAM_DAMAGE, 6.0)
	# The building it was swinging at, by the common swing's own reach and damage.
	if not _at_hero:
		_execute_melee_strike()


func _land_sweep(size: float) -> void:
	var holder := get_parent()
	var reach := SWEEP_REACH * size
	Fx.arc(holder, global_position + Vector3.UP * 1.0, rotation.y, reach, Fx.PALE, SWEEP_ARC)
	Fx.cloud(holder, _ahead(reach * 0.6) + Vector3.UP * 0.4, reach * 0.4, 16, 0.9, Fx.FROST)
	Fx.shards(holder, _ahead(reach * 0.6) + Vector3.UP * 0.6, 10, 2.6, 0.25, 0.5)
	EventBus.screen_shake_requested.emit(0.3, &"cave_enemy")
	var cmd := _get_valid_commander()
	if cmd == null:
		return
	var to := cmd.global_position - global_position
	to.y = 0.0
	if to.length_squared() > 0.01 and rad_to_deg(_facing().angle_to(to)) > SWEEP_ARC * 0.5:
		return
	_strike_hero(global_position, reach, SWEEP_DAMAGE, 11.0)


## It breaks a boulder out of the floor, hauls it up, and heaves it. Loose, the rock keeps its
## speed along the ground and falls under its own weight, tumbling forward.
func _tick_throw(size: float) -> void:
	if _rock == null and _strikes == 0 and move_time >= THROW_TEAR:
		_make_rock(size)
	if _strikes == 0 and move_time >= Clips.THROW_RELEASE:
		_strikes = 1
		_release_rock()
	if _rock != null:
		if _strikes == 0:
			_rock.global_position = _grip() + Vector3.UP * ROCK_RADIUS * size * 0.45
		else:
			var t := clampf(move_time - Clips.THROW_RELEASE, 0.0, _flight)
			_rock.global_position = _rock_from + _rock_velocity * t + Vector3.DOWN * 0.5 * ROCK_GRAVITY * t * t
			_rock.global_basis = Basis(_rock_spin, 9.0 * t)
	if _strikes == 1 and move_time >= Clips.THROW_RELEASE + _flight:
		_strikes = 2
		_land_rock(size)
	if move_time >= maxf(Clips.THROW_LENGTH, Clips.THROW_RELEASE + _flight + 0.1):
		_throw_left = THROW_COOLDOWN
		_end_move()


func _make_rock(size: float) -> void:
	_rock = MeshInstance3D.new()
	_rock.mesh = Rubble.boulder()
	_rock.material_override = Rubble.stone()
	_rock.top_level = true
	add_child(_rock)
	_rock.global_position = _grip()
	_rock.scale = Vector3.ONE * 0.3
	_rock.create_tween().tween_property(_rock, "scale", Vector3.ONE * ROCK_RADIUS * size, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Ice stuck to it, so it reads as torn from this cave's floor.
	for direction: Vector3 in [Vector3(0.7, 0.6, 0.2), Vector3(-0.5, 0.3, 0.8), Vector3(-0.2, -0.4, -0.9)]:
		var crystal := MeshInstance3D.new()
		crystal.mesh = Fx.spike_mesh()
		crystal.material_override = Fx.ice_material()
		crystal.basis = Basis(Quaternion(Vector3.UP, direction.normalized())).scaled(Vector3(0.4, 0.7, 0.4))
		crystal.position = direction.normalized() * 0.7
		_rock.add_child(crystal)
	# The floor breaks where it came out.
	var holder := get_parent()
	var hole := _ahead(1.3 * size)
	Fx.cracks(holder, hole, 1.4 * size, 1.6)
	Rubble.burst(holder, hole, 9, 3.6, 0.2 * size)
	Fx.cloud(holder, hole + Vector3.UP * 0.2, 0.9 * size, 10, 0.8, Fx.FROST)
	EventBus.screen_shake_requested.emit(0.2, &"cave_enemy")


func _release_rock() -> void:
	if _rock == null:
		return
	_rock_from = _rock.global_position
	# The speed that lands it on the spot after the flight, under gravity.
	var way := _spot + Vector3.UP * ROCK_RADIUS * 0.6 - _rock_from
	_rock_velocity = way / _flight + Vector3.UP * 0.5 * ROCK_GRAVITY * _flight
	_rock_spin = Vector3.UP.cross(Vector3(way.x, 0.0, way.z)).normalized()
	if _rock_spin == Vector3.ZERO:
		_rock_spin = Vector3.RIGHT
	var trail := Fx._particles(18, 0.35, 0.8, Fx.FROST)
	trail.local_coords = false
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 0.4
	_rock.add_child(trail)
	trail.emitting = true
	_sound(&"slash")


func _grip() -> Vector3:
	var look := get_node_or_null(^"Model/Look")
	return look.call(&"grip_position") if look != null else global_position + Vector3.UP * 2.8


func _land_rock(size: float) -> void:
	_drop_rock()
	_sound(&"impact")
	var holder := get_parent()
	var onward := Vector3(_rock_velocity.x, 0.0, _rock_velocity.z).normalized()
	Fx.flash(holder, _spot + Vector3.UP * 0.4, Fx.PALE, 3.2, 0.18)
	Fx.ring(holder, _spot, THROW_RADIUS * size * 1.25, Fx.FROST, 0.35)
	Fx.cracks(holder, _spot, THROW_RADIUS * size, 2.2)
	Fx.spikes(holder, _spot, THROW_RADIUS * size * 0.6, 8, 1.0, 0.02)
	Fx.shards(holder, _spot + Vector3.UP * 0.4, 18, 3.6, 0.32, 0.6)
	Fx.cloud(holder, _spot + Vector3.UP * 0.3, THROW_RADIUS * size * 0.6, 16, 1.0, Fx.FROST)
	# The pieces carry on the way it was flying.
	Rubble.burst(holder, _spot, 7, 3.5, 0.42 * size, onward * 4.0)
	Rubble.burst(holder, _spot, 9, 5.5, 0.18 * size, onward * 2.0)
	EventBus.screen_shake_requested.emit(0.65, &"cave_enemy")
	var pool := Pool.new()
	pool.radius = THROW_RADIUS * size
	holder.add_child(pool)
	pool.global_position = _spot
	_strike_hero(_spot, THROW_RADIUS * size, THROW_DAMAGE, 9.0)


func _drop_rock() -> void:
	if is_instance_valid(_rock):
		_rock.queue_free()
	_rock = null


## One ring: only the band between the last ring's edge and this one's is hit, so it is dodged by
## moving in behind it as well as by running out.
func _land_ring(index: int, size: float) -> void:
	_sound(&"impact")
	var holder := get_parent()
	var outer := ERUPT_RINGS[index] * size
	var inner := ERUPT_RINGS[index - 1] * size if index > 0 else 0.0
	var middle := (inner + outer) * 0.5 if index > 0 else outer * 0.6
	Fx.spikes(holder, global_position, middle, 9 + index * 6, 1.25, 0.02)
	Rubble.burst(holder, global_position + _facing() * size, 6, 3.5, 0.2 * size)
	Fx.ring(holder, global_position, outer, Fx.PALE, 0.5)
	Fx.cracks(holder, global_position, outer, 1.6)
	EventBus.screen_shake_requested.emit(0.45, &"cave_enemy")
	var cmd := _get_valid_commander()
	if cmd != null and _flat_distance(cmd.global_position) >= inner - 0.5:
		_strike_hero(global_position, outer, ERUPT_DAMAGE, 7.0)
	# The next ring's ground shows as this one goes.
	if index + 1 < ERUPT_RINGS.size():
		_warn_circle(ERUPT, global_position, ERUPT_RINGS[index + 1] * size,
				Clips.ERUPT_HITS[index + 1] - Clips.ERUPT_HITS[index])


func _clear_move() -> void:
	_drop_rock()


func _on_cut(id: StringName) -> void:
	if id == THROW:
		_throw_left = THROW_COOLDOWN
	elif id == ERUPT:
		_erupt_left = ERUPT_COOLDOWN


func _play_break() -> void:
	_blaze()
	play_anim(&"golem/Break")


func _init_boss_stats() -> void:
	super()
	# A boss that starts bare starts blazing.
	if armorless:
		_blaze()


func _blaze() -> void:
	var look := get_node_or_null(^"Model/Look")
	if look != null and look.is_inside_tree():
		look.call(&"blaze")
	if is_inside_tree():
		var holder := get_parent()
		var chest := global_position + Vector3.UP * 2.1 * _size()
		Fx.flash(holder, chest, Fx.FROST, 4.8, 0.35)
		Fx.shards(holder, chest, 28, 3.6, 0.4, 0.9)
		Rubble.burst(holder, global_position, 14, 5.0, 0.22 * _size())
		EventBus.screen_shake_requested.emit(0.4, &"cave_enemy")


func _ready() -> void:
	super()
	if armorless:
		_blaze()


## The veins and eyes show the second phase: no core on the chest, and no metal plates flying off.
## Its steam still vents from the shoulders.
func get_fx_anchors() -> Dictionary:
	return {
		"core_bone": &"B-chest", "core_offset": Vector3.ZERO, "core_fallback": Vector3(0.0, 2.0, 0.5),
		"vent_bones": [&"B-upperArm.L", &"B-upperArm.R"] as Array[StringName],
		"vent_offset": Vector3(0.0, 0.25, -0.15), "vent_fallback": Vector3(0.0, 2.6, -0.2),
		"show_core": false, "show_plates": false,
	}


func _play_hazard_stun_anim() -> void:
	play_anim(&"golem/Stun")


func _play_locomotion_anim() -> void:
	if anim_player == null or not anim_player.has_animation(&"move/Walking_A"):
		return
	var speed := data.move_speed * speed_multiplier * get_slow_factor()
	play_anim(&"move/Walking_A", speed / (Clips.WALK_SPEED * _size()))
