extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Furnace golem. It raises both fists and splits the floor: a wide molten crack runs straight out at the
## commander, or a narrow one at the wall, and goes on burning there. Its fists stay wedged in the ground for a
## moment, and that is the time to hit it.
## An elite's crack forks in three on its way to the commander, and its fists stay in for longer.

const Fissure := preload("res://levels/inferno/enemies/fissure.gd")
const SLAM := 1.2
## Seconds into the slam at which the fists land.
const IMPACT := 0.9
## Seconds into the slam at which the line of the crack is set.
const AIMED := 0.5
const WEDGED := 1.8
const WRENCH := 0.8
## The crack starts this far ahead of it, where the fists land.
const FISTS := 1.8
const REACH := 13.0
const RANGE := 12.0
const WIDTH := 1.7
## Metres to each side of the crack aimed at the commander: more than they can walk in the warning. It burns less long.
const WIDE_HALF := 2.2
const WIDE_BURNS := 2.5
const WEDGED_TAKES := 1.5
## The fork: metres from the fists to it, and how far each side branch turns off.
const FORK_AT := 2.5
const FORK_TURN := 0.8
const ELITE_WEDGED := 2.8

var _way := Vector3.FORWARD
var _at_fortress := false
var _length := REACH
var _reaches_wall := false
## [way, length] of each side branch.
var _branches: Array[Array] = []


func _try_skill() -> void:
	_slam_if_near()


func _hold_ground(_delta: float) -> bool:
	return _slam_if_near()


func _slam_if_near() -> bool:
	if skill_cooldown > 0.0 or spawn_grace or is_in_spawn_zone:
		return false
	var keep := fortress()
	var at_hero := is_after_hero() and hero_within(RANGE) != null
	if not at_hero and (keep == null or flat_distance(keep.global_position) > RANGE):
		return false
	_at_fortress = not at_hero
	start_skill(&"slam")
	face(keep.global_position if _at_fortress else hero().global_position)
	play_timed(&"slam", SLAM)
	sfx(&"inf_golem_wind")
	return true


func _tick_skill(delta: float) -> void:
	match skill:
		&"slam":
			if skill_time < AIMED:
				var prey := hero()
				if not _at_fortress and prey != null:
					face(prey.global_position)
			elif _warnings.is_empty():
				if not _at_fortress:
					face(lead_hero())
				_way = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
				_measure()
				warn_line(&"inf_fissure", _way, _length, WIDTH if _at_fortress else WIDE_HALF * 2.0, IMPACT - AIMED)
				for branch in _branches:
					_warnings.append([&"inf_fissure_fork", _fork()])
					send_swing_warning(&"inf_fissure_fork", _fork(), branch[0], branch[1], 0.0, WIDTH, IMPACT - AIMED)
			if skill_time >= IMPACT:
				_split()
				skill = &"wedged"
				skill_time = 0.0
				play_timed(&"wedged")
		&"wedged":
			if fmod(skill_time, 0.6) < delta:
				Fx.embers(holder(), ahead(FISTS, 0.2), 8, 3.0)
			if skill_time >= (ELITE_WEDGED if has_elite_skill() else WEDGED):
				skill = &"wrench"
				skill_time = 0.0
				play_timed(&"wrench", WRENCH)
				sfx(&"inf_golem_wrench")
		&"wrench":
			# The floor gives up its fists half way through the heave.
			if skill_time >= WRENCH * 0.5 and skill_time - delta < WRENCH * 0.5:
				Fx.rocks(holder(), ahead(FISTS, 0.3), 6, 1.3, 0.26, global_position.y)
				Fx.dust(holder(), ahead(FISTS), 1.0, 8)
			if skill_time >= WRENCH:
				end_skill(7.0)


func _split() -> void:
	_warnings.clear()
	var from := ahead(FISTS)
	var main := Fissure.open(holder(), from, _way, maxf(_length - FISTS, Fissure.STEP), self,
			roundi(hit_damage() * 2.0) if _reaches_wall else 0,
			Fissure.HALF if _at_fortress else WIDE_HALF, Fissure.BURNS if _at_fortress else WIDE_BURNS)
	for branch in _branches:
		Fissure.open(holder(), _fork(), branch[0], branch[1], self, 0)._kin = main._kin
	sfx(&"inf_fissure")
	Fx.blast(holder(), from, 1.3)
	Fx.cracks(holder(), from, 2.2, 2.6)
	Fx.dust(holder(), from, 1.8, 14)
	EventBus.screen_shake_requested.emit(0.35, &"inferno_fissure")


## How far the crack can run: it stops at whatever stands in the way. What is aimed at the Fortress
## reaches it unless something else is nearer.
func _measure() -> void:
	var run := clear_run(_way, REACH)
	_length = run[0]
	_reaches_wall = _at_fortress
	var keep := fortress()
	if run[1] != null and keep != null and run[1] != keep and not keep.is_ancestor_of(run[1]):
		_reaches_wall = false
	_branches.clear()
	if _at_fortress or not has_elite_skill() or _length < FISTS + FORK_AT:
		return
	for turn: float in [FORK_TURN, -FORK_TURN]:
		var way := _way.rotated(Vector3.UP, turn)
		var reach: float = clear_run(way, REACH - FISTS - FORK_AT, _fork())[0]
		if reach >= Fissure.STEP:
			_branches.append([way, reach])


func _fork() -> Vector3:
	return ahead(FISTS + FORK_AT)


func is_steady() -> bool:
	return skill == &"slam"


func get_untyped_resist() -> float:
	return super() * (WEDGED_TAKES if skill == &"wedged" else 1.0)
