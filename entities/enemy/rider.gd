extends SkillEnemy
## The Rider. It aims, charges straight through the commander, turns round and comes back with a fan
## slash; an elite's slash also calls a phantom that rides the charge again.

enum Phase { AIM, CHARGE, TURN, SLASH }

const Phantom := preload("res://entities/enemy/skills/rider_phantom.gd")
const CHARGE_WARNING := &"enemy_charge"
const SLASH_WARNING := &"enemy_slash"
## How finely the charge line is checked against the floor, and how far off it counts as leaving.
const FLOOR_STEP := 0.5
const FLOOR_TOLERANCE := 0.3

## Degrees the model pitches forward while charging, and degrees a second it comes round after it.
@export var lean_degrees := 12.0
@export var turn_rate_degrees := 220.0

var _phase := Phase.AIM
var _phase_time := 0.0
var _from := Vector3.ZERO
var _end := Vector3.ZERO
var _way := Vector3.FORWARD
var _travelled := 0.0
var _hit := false
var _struck := false


func _exit_tree() -> void:
	cancel_skill()


func cull(reason: StringName) -> bool:
	if not is_dead and can_be_culled():
		cancel_skill()
	return super(reason)


func is_steady() -> bool:
	return skill == &"charge" and _phase == Phase.CHARGE


func apply_stun(duration: float) -> bool:
	return false if is_steady() else super(duration)


func apply_skill_slide(offset: Vector3, duration: float, pull := false) -> bool:
	return false if is_steady() else super(offset, duration, pull)


func _try_skill() -> void:
	if not has_skill():
		return
	var numbers := data.skill as RiderSkillData
	var hero := hero_within(numbers.cast_range)
	if hero == null or flat_distance(hero.global_position) < numbers.min_range:
		return
	start_skill(&"charge")
	_enter(Phase.AIM)
	_from = global_position
	_way = _way_to(hero.global_position)
	_end = _line_end(_from, _way, numbers.charge_length)
	face(hero.global_position)
	warn_line(CHARGE_WARNING, _way, flat_distance(_end), numbers.charge_width, numbers.aim_time)


func _tick_skill(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.AIM:
			_tick_aim()
		Phase.CHARGE:
			_tick_charge()
		Phase.TURN:
			_tick_turn(delta)
		Phase.SLASH:
			_tick_slash()


func _enter(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0


func _tick_aim() -> void:
	if _phase_time < (data.skill as RiderSkillData).aim_time:
		return
	_enter(Phase.CHARGE)
	_travelled = 0.0
	_hit = false
	rotation.y = atan2(_way.x, _way.z)
	_lean(lean_degrees)


func _tick_charge() -> void:
	var numbers := data.skill as RiderSkillData
	var length := Vector2(_end.x - _from.x, _end.z - _from.z).length()
	var next := minf(_phase_time * numbers.charge_speed, length)
	_trample(next - _travelled)
	_travelled = next
	# Placed rather than walked, so it passes through the commander.
	global_position.x = _from.x + _way.x * next
	global_position.z = _from.z + _way.z * next
	if next >= length:
		_lean(0.0)
		_enter(Phase.TURN)


## Hits the commander once if this step of the charge passes over it.
func _trample(step: float) -> void:
	if _hit:
		return
	var hero := _get_valid_commander()
	if hero == null:
		return
	var numbers := data.skill as RiderSkillData
	var offset := hero.global_position - (_from + _way * _travelled)
	if not in_strip(offset, _way, step + numbers.charge_width * 0.5, numbers.charge_width):
		return
	_hit = true
	hurt_commander(hero, roundi(hit_damage() * numbers.charge_damage), data.damage_type, self,
			numbers.charge_knockback, _way)


## Comes round in a curve and rides back at the commander until it is in reach and in front.
func _tick_turn(delta: float) -> void:
	var numbers := data.skill as RiderSkillData
	var hero := _get_valid_commander()
	if hero == null or _phase_time >= numbers.turn_time_max:
		end_skill(numbers.cooldown)
		return
	var heading := _facing()
	if flat_distance(hero.global_position) <= numbers.slash_reach \
			and in_cone(hero.global_position - global_position, heading, numbers.slash_reach, numbers.slash_arc_deg):
		_start_slash(hero)
		return
	var wanted := _way_to(_next_step_to(hero.global_position))
	var limit := deg_to_rad(turn_rate_degrees) * delta
	heading = heading.rotated(Vector3.UP, clampf(heading.signed_angle_to(wanted, Vector3.UP), -limit, limit))
	# Where the curve would run off the floor it comes round at once.
	if not _on_floor_at(global_position + heading):
		heading = wanted
	rotation.y = atan2(heading.x, heading.z)
	velocity.x = heading.x * _move_speed()
	velocity.z = heading.z * _move_speed()
	keep_clip(data.anim_walk)


func _start_slash(hero: Node3D) -> void:
	var numbers := data.skill as RiderSkillData
	_enter(Phase.SLASH)
	_struck = false
	face(hero.global_position)
	warn_cone(SLASH_WARNING, _facing(), numbers.slash_reach, numbers.slash_arc_deg, numbers.slash_windup)
	var speed := 1.0
	if data.anim_attack_hit_time > 0.0:
		speed = data.anim_attack_hit_time / maxf(numbers.slash_windup, 0.05)
	play_anim(data.anim_attack if not data.anim_attack.is_empty() else &"melee/Melee_1H_Attack_Slice_Diagonal", speed)
	if has_elite_skill():
		_call_phantom(hero.global_position)


func _call_phantom(at: Vector3) -> void:
	var numbers := data.skill as RiderSkillData
	var phantom := Phantom.new()
	phantom.setup(self, _from, _line_end(_from, _way_from(_from, at), numbers.charge_length), numbers.phantom_windup,
			numbers.charge_speed, numbers.charge_width)
	phantom.damage = roundi(hit_damage() * numbers.phantom_damage)
	phantom.damage_type = data.damage_type
	phantom.knockback = numbers.charge_knockback
	get_parent().add_child(phantom)


func _tick_slash() -> void:
	var numbers := data.skill as RiderSkillData
	if not _struck and _phase_time >= numbers.slash_windup:
		_struck = true
		strike_cone(_facing(), numbers.slash_reach, numbers.slash_arc_deg, numbers.slash_damage, 0.0)
	if _phase_time >= numbers.slash_windup + numbers.recover:
		end_skill(numbers.cooldown)


func _on_skill_cancelled() -> void:
	_lean(0.0)


func _lean(degrees: float) -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.rotation.x = deg_to_rad(degrees)


func _way_to(point: Vector3) -> Vector3:
	return _way_from(global_position, point)


## Flat direction from one point to another; the way it faces when they are the same.
func _way_from(from: Vector3, to: Vector3) -> Vector3:
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	return way.normalized() if way.length_squared() > 0.001 else _facing()


## The next point of the path to goal, or goal itself where there is no navmesh.
func _next_step_to(goal: Vector3) -> Vector3:
	if not _has_navmesh():
		return goal
	if nav.target_position.distance_to(goal) > 0.5:
		nav.target_position = goal
	var next := nav.get_next_path_position()
	return next if Vector2(next.x - global_position.x, next.z - global_position.z).length_squared() > 0.04 else goal


func _on_floor_at(point: Vector3) -> bool:
	if not _has_navmesh():
		return true
	var floor_at := NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), point)
	return Vector2(floor_at.x - point.x, floor_at.z - point.z).length() <= FLOOR_TOLERANCE


## How far along way a straight ride from start gets: reach, or less where the floor ends.
func _line_end(start: Vector3, way: Vector3, reach: float) -> Vector3:
	if not _has_navmesh():
		return start + way * reach
	var last := start
	var along := 0.0
	while along < reach:
		along = minf(reach, along + FLOOR_STEP)
		if not _on_floor_at(start + way * along):
			break
		last = start + way * along
	return last
