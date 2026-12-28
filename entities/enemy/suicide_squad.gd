extends SkillEnemy
## The Bomber. With a skill it crouches, leaps onto its target and blows up where it lands; an elite
## leaves the ground burning. Without one (in the tutorial, a unit whose leap is for elites) it lights its fuse on
## contact.

const FirePool := preload("res://entities/enemy/skills/fire_pool.gd")
const Fx := preload("res://art/vfx/enemy_move_fx.gd")
const BLAST_LOOK := preload("res://art/materials/enemy_blast.tres")
const CROUCH_CLIP := &"move/Jump_Start"
const AIR_CLIP := &"move/Jump_Idle"
## Share of the crouch clip where the unit is lowest.
const CROUCH_SHARE := 0.4

var _from := Vector3.ZERO
var _land := Vector3.ZERO
var _airborne := false
var _leaps_at_hero := false
## Game seconds spent at the target, ready to leap but unable to.
var _stand_time := 0.0


func _update_state(delta: float) -> void:
	if not _stands_at_target():
		super(delta)
		return
	velocity.x = 0.0
	velocity.z = 0.0
	if not _is_target_valid(current_target):
		_retarget_now()
		return
	if _get_distance_to_target(current_target, global_position) > data.skill.cast_range:
		change_state(Enums.EnemyState.CHASE)
		return
	# At its target it waits for the leap instead of lighting the fuse; where no leap can be made for a
	# while it falls back on the fuse, so it never stands there for good.
	skill_cooldown = maxf(0.0, skill_cooldown - delta)
	if skill_cooldown > 0.0:
		return
	if _may_use_skill():
		_try_skill()
	if skill != &"":
		return
	_stand_time += delta
	if _stand_time >= (data.skill as BomberSkillData).fuse_after:
		_stand_time = 0.0
		_light_fuse()


func _stands_at_target() -> bool:
	return skill == &"" and has_skill() and current_state == Enums.EnemyState.ATTACK \
			and current_target != null and is_instance_valid(current_target) and not is_fuse_lit()


## Its target is usually the Fortress or a tower, not the commander.
func _may_use_skill() -> bool:
	if not has_skill() or current_target == null or not is_instance_valid(current_target):
		return false
	return has_cast_room() or not _is_hero(current_target)


func _is_free_to_act() -> bool:
	return super() or (has_skill() and current_state == Enums.EnemyState.WAIT)


func _counts_as_caster() -> bool:
	return _leaps_at_hero


## Only the leap at the commander is left to chance, not the one at a tower or the Fortress.
func _rolls_for_skill() -> bool:
	return super() and _is_hero(current_target)


func is_steady() -> bool:
	return skill == &"leap" and _airborne


func apply_stun(duration: float) -> bool:
	return false if is_steady() else super(duration)


func apply_skill_slide(offset: Vector3, duration: float, pull := false) -> bool:
	return false if is_steady() else super(offset, duration, pull)


func _try_skill() -> void:
	if not has_skill():
		return
	var target := current_target
	if target == null or not is_instance_valid(target) or not _is_target_valid(target):
		return
	if _get_distance_to_target(target, global_position) > data.skill.cast_range:
		return
	var point := _landing_point(target)
	if _get_distance_to_target(target, point) > get_explode_radius():
		return
	var numbers := data.skill as BomberSkillData
	_leaps_at_hero = _is_hero(target)
	start_skill(&"leap")
	_stand_time = 0.0
	_airborne = false
	_land = point
	face(point)
	_sound_attack(&"bomber_fuse")
	act(CROUCH_CLIP, _length_of(CROUCH_CLIP) * CROUCH_SHARE, numbers.crouch_time)
	warn_circle(&"explode", point, get_explode_radius(), numbers.crouch_time + numbers.leap_time)
	_set_model_flag(&"set_fuse", true)


## The nearest spot beside the target that a unit can stand on.
func _landing_point(target: Node3D) -> Vector3:
	var surface := _closest_point_on_target(target, global_position)
	var back := global_position - surface
	back.y = 0.0
	var point := global_position
	if back.length() > data.agent_radius:
		point = surface + back.normalized() * data.agent_radius
	if _has_navmesh():
		point = NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), point)
	point.y = global_position.y
	return point


func _tick_skill(_delta: float) -> void:
	var numbers := data.skill as BomberSkillData
	if skill_time < numbers.crouch_time:
		return
	if not _airborne:
		_airborne = true
		_from = global_position
		_clip_hold = -1.0
		play_anim(AIR_CLIP)
		_sound_attack(&"bomber_leap")
	var t := clampf((skill_time - numbers.crouch_time) / maxf(numbers.leap_time, 0.01), 0.0, 1.0)
	# Placed rather than walked, so nothing on the ground stops a unit that is in the air.
	global_position.x = lerpf(_from.x, _land.x, t)
	global_position.z = lerpf(_from.z, _land.z, t)
	set_model_height(sin(PI * t) * numbers.leap_height)
	if t >= 1.0:
		_blow_up()


func _blow_up() -> void:
	var numbers := data.skill as BomberSkillData
	_airborne = false
	set_model_height(0.0)
	# Ended first: the ring stays to the blast instead of being cancelled as the unit goes.
	end_skill(numbers.cooldown)
	if has_elite_skill():
		var pool := FirePool.new()
		pool.setup(self, sized(numbers.fire_radius), numbers.fire_seconds, numbers.fire_tick,
				maxi(1, roundi(get_explode_damage() * numbers.fire_damage)))
		get_parent().add_child(pool)
		pool.global_position = global_position
	Fx.ring(get_parent(), global_position, get_explode_radius(), BLAST_LOOK, 0.12, has_elite_skill())
	_self_destruct()


func _on_skill_cancelled() -> void:
	AudioManager.stop_sound(&"bomber_fuse")
	if is_dead:
		# Killed before it landed: the fuse goes out, and is heard to.
		_sound_attack(&"bomber_dud")
	_airborne = false
	set_model_height(0.0)
	_set_model_flag(&"set_fuse", false)

func is_lunging() -> bool:
	return is_steady() or super()
