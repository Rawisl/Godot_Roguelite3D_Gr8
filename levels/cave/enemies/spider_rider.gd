extends "res://levels/cave/enemies/cave_enemy.gd"
## Frost archer riding an ice spider. Near the commander it keeps its distance and shoots on the
## move, and leaps away when rushed. Kill the spider and the archer drops off and fights on.
## An elite leaps more, and stops to aim a red arrow (deadly_arrow.gd): the strip follows the commander, then locks.

const ARCHER := preload("res://levels/cave/enemies/units/frost_archer.tscn")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const SpiderDeath := preload("res://levels/cave/enemies/spider_death.gd")

const DeadlyArrow := preload("res://levels/cave/enemies/deadly_arrow.gd")
const DEADLY := &"deadly_arrow"
const LEAP_HEIGHT := 1.8
## Where the archer's bow is.
const BOW_HEIGHT := 1.7

var _shot_left := 1.0
var _leap_left := 0.0
var _landing := Vector3.ZERO
var _deadly_left := -1.0
var _aim := Vector3.FORWARD
var _locked := false
var _fired := false
var _glow: MeshInstance3D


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
	if is_elite:
		_deadly_left = maxf(0.0, (_deadly_left if _deadly_left >= 0.0 else _rider_data().deadly_first) - scaled)
	super(delta)


func _leap_within() -> float:
	return _rider_data().elite_leap_within if has_elite_skill() else _rider_data().leap_within


func _leap_cooldown() -> float:
	return _rider_data().elite_leap_cooldown if has_elite_skill() else _rider_data().leap_cooldown


func _hold_ground(_delta: float) -> bool:
	var hero := hero_within(_rider_data().kite_range)
	if hero == null or not is_after_hero():
		return false
	change_state(Enums.EnemyState.ADVANCE)
	var to := hero.global_position - global_position
	to.y = 0.0
	var distance := to.length()
	if distance < _leap_within() and _leap_left <= 0.0:
		_leap_from(hero)
		return true
	if is_elite and _deadly_left <= 0.0 and may_use_elite_skill(DEADLY, _rider_data().deadly_gap):
		_start_deadly(hero)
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
	var hero := hero_within(_leap_within())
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


func _start_deadly(hero: Node3D) -> void:
	start_elite_skill(DEADLY)
	_locked = false
	_fired = false
	keep_clip(&"Idle")
	_blow_from = global_position
	_aim_at(hero)
	var seconds := _rider_data().deadly_track + _rider_data().deadly_lock
	warn_line(DEADLY, _aim, _rider_data().deadly_reach, _rider_data().deadly_width, seconds)
	_sound_attack(&"sniper_draw")
	_glow_at_bow(seconds)


## The aim is taken from where the strip lies, which a push does not move.
func _aim_at(hero: Node3D) -> void:
	face(hero.global_position)
	var to := hero.global_position - _blow_from
	to.y = 0.0
	_aim = to.normalized() if to.length_squared() > 0.001 else _facing()


## A red light swelling on the arrow as the bow is drawn.
func _glow_at_bow(seconds: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.3
	ball.height = 0.6
	ball.radial_segments = 8
	ball.rings = 4
	_glow = MeshInstance3D.new()
	_glow.mesh = ball
	_glow.material_override = Fx.glow_material(Color(DeadlyArrow.RED, 0.85))
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.position = Vector3(0.0, BOW_HEIGHT, 0.6)
	_glow.scale = Vector3.ONE * 0.15
	add_child(_glow)
	_glow.create_tween().tween_property(_glow, "scale", Vector3.ONE, seconds)


func _end_glow() -> void:
	if is_instance_valid(_glow):
		_glow.queue_free()
	_glow = null


func _tick_deadly() -> void:
	var numbers := _rider_data()
	if not _locked:
		var hero := _get_valid_commander()
		if hero == null:
			cancel_skill(0.0)
			return
		_aim_at(hero)
		turn_warning(DEADLY, _aim)
		if skill_time >= numbers.deadly_track:
			_locked = true
			_sound_attack(&"sniper_lock")
		return
	if not _fired and skill_time >= numbers.deadly_track + numbers.deadly_lock:
		_fired = true
		_warnings.clear()
		_end_glow()
		_sound_attack(&"sniper_shot")
		var arrow := DeadlyArrow.new()
		arrow.setup(self, numbers, _blow_from, _aim, BOW_HEIGHT * scale.y * 0.7, roundi(hit_damage() * numbers.deadly_unit_damage))
		get_parent().add_child(arrow)
		Fx.flash(get_parent(), global_position + Vector3.UP * BOW_HEIGHT * scale.y + _aim * 0.6, DeadlyArrow.RED, 2.6)
	if _fired and skill_time >= numbers.deadly_track + numbers.deadly_lock + numbers.deadly_recover:
		_deadly_left = numbers.deadly_cooldown
		end_skill(0.0)


func is_channeling() -> bool:
	return skill == DEADLY and not _fired


func _tick_skill(delta: float) -> void:
	if skill == DEADLY:
		_tick_deadly()
		return
	if skill_time < _rider_data().leap_flight:
		glide_to(_landing, _rider_data().leap_flight - skill_time, delta)
		set_model_height(sin(PI * skill_time / _rider_data().leap_flight) * LEAP_HEIGHT)
		return
	set_model_height(0.0)
	Fx.ring(get_parent(), global_position, 1.5, Fx.PALE, 0.3)
	_leap_left = _leap_cooldown()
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
	_end_glow()
	if skill == DEADLY:
		_deadly_left = _rider_data().deadly_cooldown * (1.0 if _fired else 0.5)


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
