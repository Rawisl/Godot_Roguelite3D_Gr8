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


var _throw_left := 2.0
var _erupt_left := 1.0
var _rock: MeshInstance3D
## Co-op copy: where the rock comes from, where it goes, and how far on the way it is.
var _rock_way := []
var _rock_from := Vector3.ZERO
var _rock_velocity := Vector3.ZERO
var _rock_spin := Vector3.RIGHT
var _flight := _golem_data().throw_flight_max
var _last_close: StringName = &""

static var _golem_data_defaults: CaveGolemBossData

## This boss's numbers, from its data (CaveGolemBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _golem_data() -> CaveGolemBossData:
	if data is CaveGolemBossData:
		return data as CaveGolemBossData
	if _golem_data_defaults == null:
		_golem_data_defaults = CaveGolemBossData.new()
	return _golem_data_defaults


func _tick_cooldowns(delta: float) -> void:
	_throw_left = maxf(0.0, _throw_left - delta)
	_erupt_left = maxf(0.0, _erupt_left - delta)


func _close_reach() -> float:
	return _golem_data().sweep_reach * _size()


func _siege_move() -> StringName:
	return SLAM


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	if current_phase == Enums.BossPhase.EXPOSED and _erupt_left <= 0.0 and distance <= _golem_data().erupt_pick * size:
		return ERUPT
	if distance <= _golem_data().sweep_reach * size:
		# Round its side or back only the backhand reaches.
		if not is_in_front(cmd) or distance > _golem_data().slam_pick * size:
			return SWEEP
		return SWEEP if _last_close == SLAM else SLAM
	if _throw_left <= 0.0 and distance >= _golem_data().throw_min * size and distance <= _golem_data().throw_max * size:
		return THROW
	return &""


func _begin(id: StringName, target: Node3D) -> void:
	var size := _size()
	match id:
		SLAM:
			_last_close = SLAM
			play_anim(&"golem/Slam")
			_spot = _ahead(_golem_data().slam_ahead * size)
			_sound(&"downswing")
			_warn_circle(SLAM, _spot, _golem_data().slam_radius * size, Clips.SLAM_HIT)
		SWEEP:
			_last_close = SWEEP
			play_anim(&"golem/Sweep")
			_sound(&"slash")
			_warnings.append([SWEEP, global_position])
			send_swing_warning(SWEEP, global_position, _facing(), _golem_data().sweep_reach * size,
					_golem_data().sweep_arc, 0.0, Clips.SWEEP_HIT)
		THROW:
			play_anim(&"golem/Throw")
			_spot = Vector3(target.global_position.x, global_position.y, target.global_position.z)
			_flight = clampf(_flat_distance(_spot) / _golem_data().throw_speed, _golem_data().throw_flight_min, _golem_data().throw_flight_max)
			_warn_circle(THROW, _spot, _golem_data().throw_radius * size, Clips.THROW_RELEASE + _flight)
		ERUPT:
			play_anim(&"golem/Erupt")
			_warn_circle(ERUPT, global_position, _golem_data().erupt_rings[0] * size, Clips.ERUPT_HITS[0])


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
			if _strikes < _golem_data().erupt_rings.size() and move_time >= Clips.ERUPT_HITS[_strikes]:
				_land_ring(_strikes, size)
				_strikes += 1
			if move_time >= Clips.ERUPT_LENGTH:
				_erupt_left = _golem_data().erupt_cooldown
				_end_move()


func _land_slam(size: float) -> void:
	_sound(&"impact")
	_show_slam(_golem_data().slam_radius * size, size)
	EventBus.screen_shake_requested.emit(0.5, &"cave_boss")
	_strike_hero(_spot, _golem_data().slam_radius * size, _golem_data().slam_damage, 6.0)
	# The building it was swinging at, by the common swing's own reach and damage.
	if not _at_hero:
		_execute_melee_strike()


func _land_sweep(size: float) -> void:
	var reach := _golem_data().sweep_reach * size
	_show_sweep(reach)
	var cmd := _get_valid_commander()
	if cmd == null:
		return
	var to := cmd.global_position - global_position
	to.y = 0.0
	if to.length_squared() > 0.01 and rad_to_deg(_facing().angle_to(to)) > _golem_data().sweep_arc * 0.5:
		return
	_strike_hero(global_position, reach, _golem_data().sweep_damage, 11.0)


## It breaks a boulder out of the floor, hauls it up, and heaves it. Loose, the rock keeps its
## speed along the ground and falls under its own weight, tumbling forward.
func _tick_throw(size: float) -> void:
	if _rock == null and _strikes == 0 and move_time >= _golem_data().throw_tear:
		_make_rock(size)
	if _strikes == 0 and move_time >= Clips.THROW_RELEASE:
		_strikes = 1
		_release_rock()
	if _rock != null:
		if _strikes == 0:
			_rock.global_position = _grip() + Vector3.UP * _golem_data().rock_radius * size * 0.45
		else:
			var t := clampf(move_time - Clips.THROW_RELEASE, 0.0, _flight)
			_rock.global_position = _rock_from + _rock_velocity * t + Vector3.DOWN * 0.5 * _golem_data().rock_gravity * t * t
			_rock.global_basis = Basis(_rock_spin, 9.0 * t)
	if _strikes == 1 and move_time >= Clips.THROW_RELEASE + _flight:
		_strikes = 2
		_land_rock(size)
	if move_time >= maxf(Clips.THROW_LENGTH, Clips.THROW_RELEASE + _flight + 0.1):
		_throw_left = _golem_data().throw_cooldown
		_end_move()


## Co-op: the rock in its fist and in the air.
func pack() -> Array:
	if not is_instance_valid(_rock) or not _rock.is_inside_tree():
		return []
	return [_rock.global_position.snappedf(0.01), _rock.global_rotation.snappedf(0.01), snappedf(_rock.global_basis.get_scale().x, 0.01)]


func follow(state: Array) -> void:
	if state.is_empty():
		if is_instance_valid(_rock):
			_rock.queue_free()
		_rock = null
		return
	var goal := Transform3D(Basis.from_euler(state[1]).scaled(Vector3.ONE * maxf(state[2], 0.01)), state[0])
	if not is_instance_valid(_rock):
		_shape_rock()
		_rock.global_transform = goal
	_rock_way = [_rock.global_transform, goal, 0.0]


func roll_along(delta: float) -> void:
	if not is_instance_valid(_rock) or _rock_way.is_empty() or _rock_way[2] >= 1.0:
		return
	_rock_way[2] = minf(_rock_way[2] + delta / BulwarkShow.STEP, 1.0)
	_rock.global_transform = (_rock_way[0] as Transform3D).interpolate_with(_rock_way[1], _rock_way[2])


func _shape_rock() -> void:
	_rock = MeshInstance3D.new()
	_rock.mesh = Rubble.boulder()
	_rock.material_override = Rubble.stone()
	_rock.top_level = true
	add_child(_rock)
	# Ice stuck to it, so it reads as torn from this cave's floor.
	for direction: Vector3 in [Vector3(0.7, 0.6, 0.2), Vector3(-0.5, 0.3, 0.8), Vector3(-0.2, -0.4, -0.9)]:
		var crystal := MeshInstance3D.new()
		crystal.mesh = Fx.spike_mesh()
		crystal.material_override = Fx.ice_material()
		crystal.basis = Basis(Quaternion(Vector3.UP, direction.normalized())).scaled(Vector3(0.4, 0.7, 0.4))
		crystal.position = direction.normalized() * 0.7
		_rock.add_child(crystal)


func _make_rock(size: float) -> void:
	_shape_rock()
	_rock.global_position = _grip()
	_rock.scale = Vector3.ONE * 0.3
	_rock.create_tween().tween_property(_rock, "scale", Vector3.ONE * _golem_data().rock_radius * size, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# The floor breaks where it came out.
	var holder := get_parent()
	var hole := _ahead(1.3 * size)
	Fx.cracks(holder, hole, 1.4 * size, 1.6)
	Rubble.burst(holder, hole, 9, 3.6, 0.2 * size)
	Fx.cloud(holder, hole + Vector3.UP * 0.2, 0.9 * size, 10, 0.8, Fx.FROST)


func _release_rock() -> void:
	if _rock == null:
		return
	_rock_from = _rock.global_position
	# The speed that lands it on the spot after the flight, under gravity.
	var way := _spot + Vector3.UP * _golem_data().rock_radius * 0.6 - _rock_from
	_rock_velocity = way / _flight + Vector3.UP * 0.5 * _golem_data().rock_gravity * _flight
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
	_show_landing(_golem_data().throw_radius * size)
	# The pieces carry on the way it was flying.
	Rubble.burst(holder, _spot, 7, 3.5, 0.42 * size, onward * 4.0)
	Rubble.burst(holder, _spot, 9, 5.5, 0.18 * size, onward * 2.0)
	EventBus.screen_shake_requested.emit(0.65, &"cave_boss")
	var pool := Pool.new()
	pool.radius = _golem_data().throw_radius * size
	pool.for_ally = is_ally
	holder.add_child(pool)
	pool.global_position = _spot
	_thrown = true
	_strike_hero(_spot, _golem_data().throw_radius * size, _golem_data().throw_damage, 9.0)
	_thrown = false


func _drop_rock() -> void:
	if is_instance_valid(_rock):
		_rock.queue_free()
	_rock = null


## One ring: only the band between the last ring's edge and this one's is hit, so it is dodged by
## moving in behind it as well as by running out.
func _land_ring(index: int, size: float) -> void:
	_sound(&"impact")
	var holder := get_parent()
	var outer := _golem_data().erupt_rings[index] * size
	var inner := _golem_data().erupt_rings[index - 1] * size if index > 0 else 0.0
	var middle := (inner + outer) * 0.5 if index > 0 else outer * 0.6
	_show_ring(index, middle, outer)
	Rubble.burst(holder, global_position + _facing() * size, 6, 3.5, 0.2 * size)
	var cmd := _get_valid_commander()
	if cmd != null and _flat_distance(cmd.global_position) >= inner - 0.5:
		_strike_hero(global_position, outer, _golem_data().erupt_damage, 7.0)
	# The next ring's ground shows as this one goes.
	if index + 1 < _golem_data().erupt_rings.size():
		_warn_circle(ERUPT, global_position, _golem_data().erupt_rings[index + 1] * size,
				Clips.ERUPT_HITS[index + 1] - Clips.ERUPT_HITS[index])


# How its blows look, apart from what they do: the crystal golem has its own (boss_crystal.gd).

func _show_slam(radius: float, size: float) -> void:
	var holder := get_parent()
	Fx.flash(holder, _spot + Vector3.UP * 0.5, Fx.PALE, 3.4 * size, 0.2)
	Rubble.burst(holder, _spot, 10, 4.5, 0.24 * size)
	Fx.cracks(holder, _spot, radius, 2.0)
	Fx.ring(holder, _spot, radius * 1.2, Fx.PALE, 0.45)
	Fx.spikes(holder, _spot, radius * 0.45, 6, 0.9, 0.02)
	Fx.spikes(holder, _spot, radius * 0.85, 11, 1.4, 0.1)
	Fx.shards(holder, _spot + Vector3.UP * 0.3, 16, 3.2, 0.32, 0.65)
	Fx.cloud(holder, _spot + Vector3.UP * 0.2, radius * 0.7, 18, 1.0, Fx.FROST)


func _show_sweep(reach: float) -> void:
	var holder := get_parent()
	Fx.arc(holder, global_position + Vector3.UP * 1.0, rotation.y, reach, Fx.PALE, _golem_data().sweep_arc)
	Fx.cloud(holder, _ahead(reach * 0.6) + Vector3.UP * 0.4, reach * 0.4, 16, 0.9, Fx.FROST)
	Fx.shards(holder, _ahead(reach * 0.6) + Vector3.UP * 0.6, 10, 2.6, 0.25, 0.5)


func _show_landing(radius: float) -> void:
	var holder := get_parent()
	Fx.flash(holder, _spot + Vector3.UP * 0.4, Fx.PALE, 3.2, 0.18)
	Fx.ring(holder, _spot, radius * 1.25, Fx.FROST, 0.35)
	Fx.cracks(holder, _spot, radius, 2.2)
	Fx.spikes(holder, _spot, radius * 0.6, 8, 1.0, 0.02)
	Fx.shards(holder, _spot + Vector3.UP * 0.4, 18, 3.6, 0.32, 0.6)
	Fx.cloud(holder, _spot + Vector3.UP * 0.3, radius * 0.6, 16, 1.0, Fx.FROST)


## The index-th ring of the eruption, its spikes on middle, its edge at outer.
func _show_ring(index: int, middle: float, outer: float) -> void:
	var holder := get_parent()
	Fx.spikes(holder, global_position, middle, 9 + index * 6, 1.25, 0.02)
	Fx.ring(holder, global_position, outer, Fx.PALE, 0.5)
	Fx.cracks(holder, global_position, outer, 1.6)


func _clear_move() -> void:
	_drop_rock()


func _on_cut(id: StringName) -> void:
	if id == THROW:
		_throw_left = _golem_data().throw_cooldown
	elif id == ERUPT:
		_erupt_left = _golem_data().erupt_cooldown


func _play_break() -> void:
	play_anim(&"golem/Break")


func break_burst_at() -> float:
	var look := get_node_or_null(^"Model/Look")
	return Clips.BREAK_BURST.get(look.get(&"variant") if look != null else &"", 0.0)


func break_style() -> StringName:
	var look := get_node_or_null(^"Model/Look")
	var variant: StringName = look.get(&"variant") if look != null else &""
	return variant if variant != &"" else &"golem"


## A co-op player's copy that saw no burst still shows the second phase.
func _show_broken(_quiet := false) -> void:
	_burst()


## The crevices and eyes come alight with the burst.
func _burst() -> void:
	var look := get_node_or_null(^"Model/Look")
	if look != null and look.is_inside_tree():
		look.call(&"blaze")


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
