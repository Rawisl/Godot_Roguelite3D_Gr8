extends Archer
## The Sniper. It shoots as the Archer does; an elite one can charge a shot at the commander: the red
## strip on the ground follows them, the direction locks, and the shot goes straight along it.

const Tracer := preload("res://entities/enemy/skills/shot_tracer.gd")
const WARNING := &"sniper_shot"
const MUZZLE_HEIGHT := 1.2
## Drawing the bow, the second it is fully drawn, how long that takes, and letting go.
const DRAW_CLIP := &"ranged/Ranged_Bow_Draw"
const FULL_DRAW_AT := 0.8
const DRAW_TIME := 0.7
const RELEASE_CLIP := &"ranged/Ranged_Bow_Release"
const TRACER_SECONDS := 0.14

var _aim := Vector3.FORWARD
var _locked := false
var _fired := false


func _try_skill() -> void:
	if not has_skill():
		return
	var hero := hero_within(data.skill.cast_range)
	if hero == null:
		return
	_locked = false
	_fired = false
	start_skill(&"aimed_shot")
	_sound_attack(&"sniper_draw")
	act(DRAW_CLIP, FULL_DRAW_AT, DRAW_TIME)
	_aim_at(hero)
	var numbers := data.skill as SniperSkillData
	warn_line(WARNING, _aim, numbers.reach, numbers.width, numbers.track_time + numbers.lock_time)


func _tick_skill(_delta: float) -> void:
	var numbers := data.skill as SniperSkillData
	if not _locked:
		_track(numbers)
		return
	if not _fired and skill_time >= numbers.track_time + numbers.lock_time:
		_fire(numbers)
	if _fired and skill_time >= numbers.track_time + numbers.lock_time + numbers.recover and is_clip_done():
		end_skill(numbers.cooldown)


func _track(numbers: SniperSkillData) -> void:
	var hero := _get_valid_commander()
	if hero == null:
		cancel_skill(numbers.cooldown)
		return
	_aim_at(hero)
	turn_warning(WARNING, _aim)
	if skill_time < numbers.track_time:
		return
	_locked = true
	_sound_attack(&"sniper_lock")


## The aim is taken from where the strip lies, which a push does not move.
func _aim_at(hero: Node3D) -> void:
	face(hero.global_position)
	var to := hero.global_position - _blow_from
	to.y = 0.0
	_aim = to.normalized() if to.length_squared() > 0.001 else _facing()


func _fire(numbers: SniperSkillData) -> void:
	_fired = true
	_warnings.clear()
	var tracer := Tracer.new()
	get_parent().add_child(tracer)
	tracer.trace(_muzzle_position(), _end_of_shot(numbers.reach), TRACER_SECONDS)
	act(RELEASE_CLIP, 0.01, 0.01)
	follow_through()
	_sound_attack(&"sniper_shot")
	strike_line(_aim, numbers.reach, numbers.width, numbers.damage, data.knockback_force)


func _muzzle_position() -> Vector3:
	var muzzle := get_node_or_null(^"Muzzle") as Marker3D
	return muzzle.global_position if muzzle != null else global_position + Vector3.UP * MUZZLE_HEIGHT


## The point reach metres along the locked aim, at the muzzle's height.
func _end_of_shot(reach: float) -> Vector3:
	var end := _blow_from + _aim * reach
	end.y = _muzzle_position().y
	return end

func is_channeling() -> bool:
	return skill == &"aimed_shot" and not _fired
