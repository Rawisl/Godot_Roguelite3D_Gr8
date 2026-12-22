extends "res://levels/cave/enemies/cave_enemy.gd"
## Frost archer riding an ice spider. Near the commander it keeps its distance and shoots on the
## move, and leaps away when rushed. Kill the spider and the archer drops off and fights on.

const ARCHER := preload("res://levels/cave/enemies/units/frost_archer.tscn")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const SpiderDeath := preload("res://levels/cave/enemies/spider_death.gd")

const LEAP_HEIGHT := 1.8
## Where the archer's bow is.
const BOW_HEIGHT := 1.7

var _shot_left := 1.0
var _leap_left := 0.0
var _landing := Vector3.ZERO


static var _rider_data_defaults: SpiderRiderData

## This unit's numbers, from its data (SpiderRiderData). The defaults when the data is of another kind,
## as in a preview or a test.
func _rider_data() -> SpiderRiderData:
	if data is SpiderRiderData:
		return data as SpiderRiderData
	if _rider_data_defaults == null:
		_rider_data_defaults = SpiderRiderData.new()
	return _rider_data_defaults


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale_for(self)
	_shot_left = maxf(0.0, _shot_left - scaled)
	_leap_left = maxf(0.0, _leap_left - scaled)
	super(delta)


func _hold_ground(_delta: float) -> bool:
	var hero := hero_within(_rider_data().kite_range)
	if hero == null or not is_after_hero():
		return false
	change_state(Enums.EnemyState.ADVANCE)
	var to := hero.global_position - global_position
	to.y = 0.0
	var distance := to.length()
	if distance < _rider_data().leap_within and _leap_left <= 0.0:
		_leap_from(hero)
		return true
	# Closes in, backs off, or circles.
	var way := to.normalized()
	if distance < _rider_data().keep_distance - 1.5:
		way = -way
	elif distance <= _rider_data().keep_distance + 1.0:
		way = way.cross(Vector3.UP)
	walk_along(way)
	face(hero.global_position)
	keep_clip(data.anim_walk)
	if _shot_left <= 0.0:
		_shot_left = _get_attack_interval()
		shoot(hero, BOW_HEIGHT)
	return true


## Cornered, when it has stopped keeping its distance, it can still leap out.
func _try_skill() -> void:
	var hero := hero_within(_rider_data().leap_within)
	if hero != null and _leap_left <= 0.0:
		_leap_from(hero)


func _leap_from(hero: Node3D) -> void:
	start_skill(&"leap")
	_landing = _landing_away_from(hero.global_position)
	play_anim(&"Attack_01", 0.9 / _rider_data().leap_flight)
	Fx.ring(get_parent(), global_position, 1.8, Fx.PALE, 0.3)
	Fx.cloud(get_parent(), global_position + Vector3.UP * 0.2, 1.2, 10, 0.8, Fx.FROST)


## Straight back from the commander; with a wall there, to whichever side ends furthest from it.
func _landing_away_from(threat: Vector3) -> Vector3:
	var away := global_position - threat
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else -_facing()
	if not _has_navmesh():
		return global_position + away * _rider_data().leap_distance
	var map := get_world_3d().navigation_map
	var best := global_position
	var best_gap := -1.0
	for turn: float in [0.0, PI * 0.25, -PI * 0.25, PI * 0.5, -PI * 0.5, PI * 0.75, -PI * 0.75]:
		var goal := global_position + away.rotated(Vector3.UP, turn) * _rider_data().leap_distance
		var spot := NavigationServer3D.map_get_closest_point(map, goal)
		if Vector2(spot.x - goal.x, spot.z - goal.z).length() < 0.6:
			return goal
		var gap := Vector2(spot.x - threat.x, spot.z - threat.z).length()
		if gap > best_gap:
			best_gap = gap
			best = spot
	return best


func _tick_skill(delta: float) -> void:
	if skill_time < _rider_data().leap_flight:
		glide_to(_landing, _rider_data().leap_flight - skill_time, delta)
		set_model_height(sin(PI * skill_time / _rider_data().leap_flight) * LEAP_HEIGHT)
		return
	set_model_height(0.0)
	Fx.ring(get_parent(), global_position, 1.5, Fx.PALE, 0.3)
	_leap_left = _rider_data().leap_cooldown
	end_skill(0.0)


func _execute_attack_action() -> void:
	if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
		return
	play_anim(data.anim_attack)
	shoot(current_target, BOW_HEIGHT)


func is_airborne() -> bool:
	return skill == &"leap"


func _ignores_knockback() -> bool:
	return is_airborne() or super()


func apply_stun(duration: float) -> bool:
	return false if is_airborne() else super(duration)


func _on_skill_cancelled() -> void:
	set_model_height(0.0)


func _on_died() -> void:
	if is_dead or is_reviving:
		return
	var archer: Enemy = null
	if get_parent() != null:
		archer = make_offspring(ARCHER)
	super()
	if is_dead:
		SpiderDeath.play(self, get_node(^"Model/Look/Mount") as Node3D)
	if archer != null:
		get_node(^"Model/Look").call(&"drop_rider")
		get_parent().add_child.call_deferred(archer)
