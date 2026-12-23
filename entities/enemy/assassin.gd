extends SkillEnemy
## The Assassin. It walks past the commander to the Fortress, but cuts at them with a dash when they
## come within reach of it; an elite one dashes again and again, aimed anew each time.

const DASH_CLIP := &"melee/Melee_Dualwield_Attack_Slice"
## Second of the clip where the blades pass in front.
const DASH_HIT := 0.62
## Metres between the points checked along a dash for where the floor ends.
const END_PROBE := 0.25

enum Step { WINDUP, DASH, RECOVER }

var _step := Step.WINDUP
var _step_time := 0.0
var _windup := 0.0
var _origin := Vector3.ZERO
var _way := Vector3.FORWARD
var _end := Vector3.ZERO
var _length := 0.0
var _struck := false
var _dashes_left := 0
var _damage_mult := 1.0
## The commander's body while the dash goes through it.
var _passing: PhysicsBody3D


## Unlike other units it need not have turned on the commander: being near is enough. One holding a
## siege leaves them be.
func _may_use_skill() -> bool:
	return not spawn_grace and not _holds_its_siege() and has_skill() and has_cast_room() and hero_within(data.skill.cast_range) != null


func _try_skill() -> void:
	if not has_skill():
		return
	var numbers := data.skill as AssassinSkillData
	if hero_within(numbers.cast_range) == null:
		return
	var elite := has_elite_skill()
	_dashes_left = numbers.elite_dashes if elite else 1
	_damage_mult = numbers.elite_damage if elite else numbers.damage
	start_skill(&"dash_slash")
	_begin_dash(numbers.windup)


func _tick_skill(delta: float) -> void:
	match _step:
		Step.WINDUP:
			_tick_windup(delta)
		Step.DASH:
			_tick_dash(delta)
		Step.RECOVER:
			_tick_recover(delta)


func _tick_windup(delta: float) -> void:
	_step_time += delta
	if _step_time < _windup:
		return
	_step = Step.DASH
	_step_time = 0.0
	_warnings.clear()
	_pass_through_commander()


func _tick_dash(delta: float) -> void:
	var numbers := data.skill as AssassinSkillData
	# Checked before stepping, so the last step of the dash has been walked.
	if _step_time >= numbers.dash_time:
		_end_dash(numbers)
		return
	_step_time += delta
	glide_to(_end, numbers.dash_time - _step_time + delta, delta)
	_cut(_length * clampf(_step_time / numbers.dash_time, 0.0, 1.0))


func _tick_recover(delta: float) -> void:
	var numbers := data.skill as AssassinSkillData
	_step_time += delta
	if _step_time >= numbers.recover:
		_finish(numbers.cooldown)


func _begin_dash(windup: float) -> void:
	var numbers := data.skill as AssassinSkillData
	var hero := _get_valid_commander()
	if hero == null:
		_finish(numbers.cooldown)
		return
	_step = Step.WINDUP
	_step_time = 0.0
	_windup = windup
	_struck = false
	face(hero.global_position)
	_way = _facing()
	_origin = global_position
	_end = _dash_end(numbers.dash_length)
	_length = flat_distance(_end)
	warn_line(&"assassin_dash", _way, _length, numbers.dash_width, windup)
	_play_dash_anim(windup + numbers.dash_time * 0.5)


func _end_dash(numbers: AssassinSkillData) -> void:
	_pass_through_done()
	_dashes_left -= 1
	if _dashes_left > 0:
		_begin_dash(numbers.elite_next_windup)
		return
	_step = Step.RECOVER
	_step_time = 0.0


## Hits the commander once when the part of the line dashed so far reaches them.
func _cut(covered: float) -> void:
	if _struck:
		return
	var numbers := data.skill as AssassinSkillData
	var hero := _get_valid_commander()
	if hero == null or not in_strip(hero.global_position - _origin, _way, covered, numbers.dash_width):
		return
	_struck = true
	hurt_commander(hero, roundi(hit_damage() * _damage_mult), data.damage_type, self, data.knockback_force, _way)


## Where a dash of length metres ends: short of it where the floor stops.
func _dash_end(length: float) -> Vector3:
	if not _has_navmesh():
		return global_position + _way * length
	var map := nav.get_navigation_map()
	var reached := global_position
	for i in ceili(length / END_PROBE):
		var point := global_position + _way * minf(length, (i + 1) * END_PROBE)
		var floor_at := NavigationServer3D.map_get_closest_point(map, point)
		if Vector2(floor_at.x - point.x, floor_at.z - point.z).length() > NAVMESH_SNAP_DISTANCE:
			break
		reached = point
	return reached


func _play_dash_anim(seconds: float) -> void:
	play_anim(DASH_CLIP, DASH_HIT / maxf(seconds, 0.05))
	if anim_player != null and anim_player.current_animation == DASH_CLIP:
		anim_player.seek(0.0, true)


## The commander's body is not pushed aside by the unit going through it.
func _pass_through_commander() -> void:
	_passing = _get_valid_commander() as PhysicsBody3D
	if _passing != null:
		_passing.add_collision_exception_with(self)


func _pass_through_done() -> void:
	if is_instance_valid(_passing):
		_passing.remove_collision_exception_with(self)
	_passing = null


## The end of a skill that ran its course: a unit in frenzy goes back to it.
func _finish(cooldown: float) -> void:
	end_skill(cooldown)
	if is_frenzied:
		change_state(Enums.EnemyState.FRENZY)


func end_skill(cooldown: float) -> void:
	_pass_through_done()
	super(cooldown)


func _exit_tree() -> void:
	cancel_skill()
