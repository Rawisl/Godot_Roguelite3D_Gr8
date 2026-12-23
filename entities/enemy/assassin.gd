extends SkillEnemy
## The Assassin. It walks past the commander to the Fortress, but cuts at them with a dash when they
## come within reach of it; an elite one dashes again and again, aimed anew each time.

const Fx := preload("res://art/vfx/enemy_move_fx.gd")
const CUT_LOOK := preload("res://art/materials/enemy_cut_assassin.tres")
const SHADE_LOOK := preload("res://art/materials/enemy_shade_assassin.tres")
const SMOKE_LOOK := preload("res://art/materials/enemy_smoke_assassin.tres")
const WINE_SPARK := preload("res://art/materials/enemy_spark_wine.tres")
## Metres over the floor of the cut, and its width as a share of the ground it hits.
const CUT_HEIGHT := 0.9
const CUT_SHARE := 0.35
## Seconds a cut stays before it breaks up; long enough that an elite's first is there for its second.
const CUT_HOLD := 0.3
## Shares of the dash at which a shadow of the body stays behind.
const SHADES: Array[float] = [0.1, 0.45, 0.8]
## Seconds after the unit has gone by at which the cut shows on the commander.
const CUT_DELAY := 0.05

const DASH_CLIP := &"melee/Melee_Dualwield_Attack_Slice"
## Second of the clip where the blades pass in front.
const DASH_HIT := 0.62
## Second of the clip where both blades are drawn back, held until the dash, and how fast it plays out.
const DRAWN_AT := 0.47
const DASH_FOLLOW := 2.2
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
var _shades_left := 0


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
	var numbers := data.skill as AssassinSkillData
	var up := Vector3.UP * CUT_HEIGHT * scale.y
	_shades_left = SHADES.size()
	# The blades pass as the unit is halfway.
	follow_through((DASH_HIT - DRAWN_AT) / maxf(numbers.dash_time * 0.5, 0.01), DASH_HIT)
	Fx.cut(get_parent(), _origin + up, _end + up, sized(numbers.dash_width) * CUT_SHARE, CUT_LOOK, numbers.dash_time, CUT_HOLD, has_elite_skill())
	_sound_attack(&"assassin_dash")


func _tick_dash(delta: float) -> void:
	var numbers := data.skill as AssassinSkillData
	# Checked before stepping, so the last step of the dash has been walked.
	if _step_time >= numbers.dash_time:
		if _clip_hold >= 0.0:
			follow_through(DASH_FOLLOW)
		if is_clip_done():
			_end_dash(numbers)
		return
	_step_time += delta
	if _shades_left > 0 and _step_time / numbers.dash_time >= SHADES[SHADES.size() - _shades_left]:
		_shades_left -= 1
		Fx.shade(self, get_node_or_null(^"Model") as Node3D, SHADE_LOOK, 0.28)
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
	warn_line(&"assassin_dash", _way, _length, sized(numbers.dash_width), windup)
	act(DASH_CLIP, DRAWN_AT, windup)
	_sound_attack(&"assassin_gather")
	Fx.gather(get_parent(), global_position + Vector3.UP * 0.15, 1.0, windup, SMOKE_LOOK)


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
	if hero == null or not in_strip(hero.global_position - _origin, _way, covered, sized(numbers.dash_width)):
		return
	_struck = true
	if hurt_commander(hero, roundi(hit_damage() * _damage_mult), data.damage_type, self, data.knockback_force, _way):
		Fx.star(get_parent(), hero.global_position + Vector3.UP, 1.3, WINE_SPARK, PI * 0.5, CUT_DELAY)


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


## The end of a skill that ran its course: a unit in frenzy goes back to it.
func _finish(cooldown: float) -> void:
	end_skill(cooldown)
	if is_frenzied:
		change_state(Enums.EnemyState.FRENZY)


func _exit_tree() -> void:
	cancel_skill()
