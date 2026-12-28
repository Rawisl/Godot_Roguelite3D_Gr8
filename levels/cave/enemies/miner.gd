extends "res://entities/enemy/grunt.gd"
## Miner. A grunt in all it does. An elite digs itself in, runs under the floor, where nothing reaches it, and breaks
## out behind the commander: the floor cracks along its way and a red ring shows where it comes up.

const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")
const CaveFx := preload("res://levels/cave/enemies/cave_fx.gd")
const BURROW := &"burrow"
const DIG_CLIP := &"melee/Melee_2H_Attack_Chop"
const DIRT := Color(0.55, 0.5, 0.48)
const SUNK := -2.4
const TRACK_GAP := 0.16

enum Dig { DOWN, UNDER, RISING, OUT }

var _dig := Dig.OUT
var _spot := Vector3.ZERO
var _dug_from := Vector3.ZERO
var _under_for := 0.0
var _track_left := 0.0

static var _miner_data_defaults: BoneMinerData


## This unit's numbers, from its data (BoneMinerData). The defaults when the data is of another kind,
## as in a preview or a test.
func _miner_data() -> BoneMinerData:
	if data is BoneMinerData:
		return data as BoneMinerData
	if _miner_data_defaults == null:
		_miner_data_defaults = BoneMinerData.new()
	return _miner_data_defaults


func skill_size_mult() -> float:
	return CaveEnemy.elite_size_of(self)


func is_underground() -> bool:
	return skill == BURROW and (_dig == Dig.UNDER or _dig == Dig.RISING)


func _may_use_skill() -> bool:
	return is_after_hero() and CaveEnemy.may_cast(self, BURROW, _miner_data().burrow_gap)


func _try_skill() -> void:
	var hero := hero_within(_miner_data().burrow_range)
	if hero == null or flat_distance(hero.global_position) < _miner_data().burrow_min_range:
		return
	CaveEnemy.cast(self, BURROW)
	face(hero.global_position)
	_dig = Dig.DOWN
	_dug_from = global_position
	play_anim(DIG_CLIP, 1.4)
	CaveFx.cracks(get_parent(), global_position, 1.4)
	_throw_dirt(1.0)


func _tick_skill(delta: float) -> void:
	match _dig:
		Dig.DOWN:
			set_model_height(SUNK * pow(clampf(skill_time / _miner_data().dig_seconds, 0.0, 1.0), 2.0))
			if skill_time >= _miner_data().dig_seconds:
				_dig = Dig.UNDER
				_under_for = 0.0
				_release_melee_slot()
				_pass_through_commander()
				_show_model(false)
		Dig.UNDER:
			_under_for += delta
			_run_under(delta)
		Dig.RISING:
			_under_for += delta
			glide_to(_spot, _miner_data().rise_warning - _under_for, delta)
			_leave_track(delta)
			if _under_for >= _miner_data().rise_warning:
				_break_out()
		Dig.OUT:
			set_model_height(lerpf(-0.8, 0.0, clampf(skill_time / 0.15, 0.0, 1.0)))
			if skill_time >= _miner_data().burrow_recover:
				set_model_height(0.0)
				end_skill(_miner_data().burrow_cooldown)


## Past the commander, until it is close or has run long enough.
func _run_under(delta: float) -> void:
	var hero := _get_valid_commander()
	if hero == null:
		_come_up_at(global_position)
		return
	var behind := _behind(hero)
	var way := behind - global_position
	way.y = 0.0
	if way.length() < 1.0 or _under_for >= _miner_data().burrow_max_seconds:
		_come_up_at(behind if way.length() < 3.0 else global_position)
		return
	var step := way.normalized() * _miner_data().burrow_speed
	velocity.x = step.x
	velocity.z = step.z
	face(behind)
	_leave_track(delta)


## The far side of the commander from where it dug in.
func _behind(hero: Node3D) -> Vector3:
	var past := hero.global_position - _dug_from
	past.y = 0.0
	var spot := hero.global_position + past.normalized() * _miner_data().rise_behind
	spot.y = global_position.y
	if _has_navmesh():
		spot = NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), spot)
	return spot


func _come_up_at(spot: Vector3) -> void:
	_spot = Vector3(spot.x, global_position.y, spot.z)
	_dig = Dig.RISING
	_under_for = 0.0
	warn_circle(&"miner_burrow", _spot, sized(_miner_data().rise_radius), _miner_data().rise_warning)


func _break_out() -> void:
	_dig = Dig.OUT
	# Counted anew from here for the recovery.
	skill_time = 0.0
	_warnings.clear()
	_pass_through_done()
	_show_model(true)
	var hero := _get_valid_commander()
	if hero != null:
		face(hero.global_position)
	play_anim(SLASH_CLIP, 1.2)
	var radius := sized(_miner_data().rise_radius)
	CaveFx.cracks(get_parent(), global_position, radius)
	CaveFx.ring(get_parent(), global_position, radius, DIRT, 0.3)
	_throw_dirt(1.6)
	_sound_attack(&"grunt_slash")
	strike_hero(global_position, radius, _miner_data().rise_damage, _miner_data().rise_knockback)


func _leave_track(delta: float) -> void:
	_track_left -= delta
	if _track_left > 0.0:
		return
	_track_left = TRACK_GAP
	CaveFx.cracks(get_parent(), global_position, 0.8, 1.0)
	CaveFx.cloud(get_parent(), global_position + Vector3.UP * 0.1, 0.4, 5, 0.5, DIRT)


func _throw_dirt(size: float) -> void:
	CaveFx.cloud(get_parent(), global_position + Vector3.UP * 0.2, size, 14, size * 0.8, DIRT)
	CaveFx.shards(get_parent(), global_position + Vector3.UP * 0.2, 8, size * 1.6, 0.22, 0.5)


## Gone from sight, and from the sword with it.
func _show_model(on: bool) -> void:
	(get_node(^"Model") as Node3D).visible = on
	for shape in _hurt_shapes:
		shape.set_deferred(&"disabled", not on)


## Nothing reaches it under the floor.
func is_invulnerable() -> bool:
	return is_underground() or super()


func can_be_targeted() -> bool:
	return not is_underground() and super()


func is_steady() -> bool:
	return is_underground()


func apply_stun(duration: float) -> bool:
	return false if is_underground() else super(duration)


func apply_skill_slide(offset: Vector3, duration: float, pull := false) -> bool:
	return false if is_underground() else super(offset, duration, pull)


func skill_rest() -> float:
	return _miner_data().burrow_cooldown


func _on_skill_cancelled() -> void:
	super()
	set_model_height(0.0)
	_show_model(true)
	_dig = Dig.OUT
