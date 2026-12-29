extends "res://levels/cave/enemies/cave_enemy.gd"
## Frost archer riding an ice spider. Near the commander it walks backwards, facing them and shooting. Kill the spider
## and the archer drops off and fights on.
## An elite also aims a red arrow (deadly_arrow.gd) as it backs off: the strip goes with it and follows the
## commander, then it braces and the strip locks.

const ARCHER := preload("res://levels/cave/enemies/units/frost_archer.tscn")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const SpiderDeath := preload("res://levels/cave/enemies/spider_death.gd")

const DeadlyArrow := preload("res://levels/cave/enemies/deadly_arrow.gd")
const DEADLY := &"deadly_arrow"
## Past keep_distance by this much it closes in again. Between the two it stands, or it would step to and fro at
## the line with its legs going nowhere.
const CLOSE_IN_SLACK := 1.0
## Where the archer's bow is.
const BOW_HEIGHT := 1.7

var _shot_left := 1.0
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
	if is_elite:
		_deadly_left = maxf(0.0, (_deadly_left if _deadly_left >= 0.0 else _rider_data().deadly_first) - scaled)
	super(delta)
	# Out of its kiting, the walk plays forwards again.
	if _base_anim_speed < 0.0 and not holding_ground and skill != DEADLY and not is_dead:
		play_anim(data.anim_walk)


func _hold_ground(_delta: float) -> bool:
	var hero := hero_within(_rider_data().kite_range)
	if hero == null or not is_after_hero():
		return false
	change_state(Enums.EnemyState.ADVANCE)
	var to := hero.global_position - global_position
	to.y = 0.0
	var distance := to.length()
	if is_elite and _deadly_left <= 0.0 and may_use_elite_skill(DEADLY, _rider_data().deadly_gap):
		_start_deadly(hero)
		return true
	if distance > _rider_data().keep_distance + CLOSE_IN_SLACK:
		walk_along(to)
		face(hero.global_position)
		_stride(1.0)
	elif distance <= _rider_data().keep_distance:
		_back_away(hero)
	else:
		face(hero.global_position)
		_stand_still()
	if _shot_left <= 0.0:
		_shot_left = _get_attack_interval()
		shoot(hero, BOW_HEIGHT)
	return true


## Backwards from the commander with its face to them; along the wall where the floor ends.
func _back_away(hero: Node3D) -> void:
	walk_along(global_position - hero.global_position)
	face(hero.global_position)
	# Cornered, there is no floor to back onto.
	if velocity.x == 0.0 and velocity.z == 0.0:
		_stand_still()
		return
	velocity.x *= _rider_data().backpedal_speed
	velocity.z *= _rider_data().backpedal_speed
	_stride(-_rider_data().backpedal_speed)


## The walk at that speed, backwards below zero.
func _stride(speed: float) -> void:
	if anim_player != null and (anim_player.current_animation != data.anim_walk or not is_equal_approx(_base_anim_speed, speed)):
		play_anim(data.anim_walk, speed)


func _start_deadly(hero: Node3D) -> void:
	start_elite_skill(DEADLY)
	_locked = false
	_fired = false
	_blow_from = global_position
	_aim_at(hero)
	var seconds := _rider_data().deadly_track + _rider_data().deadly_lock
	warn_line(DEADLY, _aim, _rider_data().deadly_reach, sized(_rider_data().deadly_width), seconds)
	_sound_attack(&"sniper_draw")
	_glow_at_bow(seconds)


## The aim is taken from where the strip lies, which once locked a push does not move.
func _aim_at(hero: Node3D) -> void:
	face(hero.global_position)
	var to := hero.global_position - _blow_from
	to.y = 0.0
	_aim = to.normalized() if to.length_squared() > 0.001 else _facing()


## A red light swelling on the arrow as the bow is drawn.
func _glow_at_bow(seconds: float) -> void:
	_glow = MeshInstance3D.new()
	_glow.mesh = Fx.orb_mesh(0.3)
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


## On the spot: braced to loose the arrow, at its distance, or with its back to a wall.
func _stand_still() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	keep_clip(&"Idle")


func _tick_deadly() -> void:
	var numbers := _rider_data()
	if not _locked:
		var hero := _get_valid_commander()
		if hero == null:
			cancel_skill(0.0)
			return
		# Still backing off as it draws, unless the commander is already far enough.
		if flat_distance(hero.global_position) <= numbers.keep_distance:
			_back_away(hero)
		else:
			_stand_still()
		move_warning(DEADLY, skill_time)
		_aim_at(hero)
		turn_warning(DEADLY, _aim)
		if skill_time >= numbers.deadly_track:
			_locked = true
			_stand_still()
			_sound_attack(&"sniper_lock")
		return
	if not _fired and skill_time >= numbers.deadly_track + numbers.deadly_lock:
		_fired = true
		_warnings.clear()
		_end_glow()
		_sound_attack(&"sniper_shot")
		var arrow := DeadlyArrow.new()
		arrow.setup(self, numbers, _blow_from, _aim, BOW_HEIGHT * scale.y * 0.7,
				roundi(hit_damage() * numbers.deadly_unit_damage), skill_size_mult())
		get_parent().add_child(arrow)
		Fx.flash(get_parent(), global_position + Vector3.UP * BOW_HEIGHT * scale.y + _aim * 0.6, DeadlyArrow.RED, 2.6)
	if _fired and skill_time >= numbers.deadly_track + numbers.deadly_lock + numbers.deadly_recover:
		_deadly_left = numbers.deadly_cooldown
		end_skill(0.0)


func is_channeling() -> bool:
	return skill == DEADLY and not _fired


func _tick_skill(_delta: float) -> void:
	_tick_deadly()


func _execute_attack_action() -> void:
	if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
		return
	play_anim(data.anim_attack)
	shoot(current_target, BOW_HEIGHT)


func _on_skill_cancelled() -> void:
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
