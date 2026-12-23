extends Archer
## The Sniper. It shoots as the Archer does; an elite one can charge a shot at the commander: a thin
## aim follows them, the direction locks, and the shot goes straight along it.

const AimBeam := preload("res://entities/enemy/skills/aim_beam.gd")
const MUZZLE_HEIGHT := 1.2
const TRACER_SECONDS := 0.14

var _aim := Vector3.FORWARD
var _locked := false
var _fired := false
var _beam: AimBeam


func _try_skill() -> void:
	if not has_skill():
		return
	var hero := hero_within(data.skill.cast_range)
	if hero == null:
		return
	_locked = false
	_fired = false
	start_skill(&"aimed_shot")
	_play_attack_anim()
	_beam = AimBeam.new()
	get_parent().add_child(_beam)
	_aim_at(hero)


func _tick_skill(_delta: float) -> void:
	var numbers := data.skill as SniperSkillData
	if not _locked:
		_track(numbers)
		return
	if not _fired and skill_time >= numbers.track_time + numbers.lock_time:
		_fire(numbers)
	if _fired and skill_time >= numbers.track_time + numbers.lock_time + numbers.recover:
		end_skill(numbers.cooldown)


func _track(numbers: SniperSkillData) -> void:
	var hero := _get_valid_commander()
	if hero == null:
		cancel_skill(numbers.cooldown)
		return
	_aim_at(hero)
	if skill_time < numbers.track_time:
		return
	_locked = true
	warn_line(&"sniper_shot", _aim, numbers.reach, numbers.width, numbers.lock_time)


## Turns to the commander and lays the thin aim towards them.
func _aim_at(hero: Node3D) -> void:
	var numbers := data.skill as SniperSkillData
	face(hero.global_position)
	_aim = _facing()
	_beam.aim(_muzzle_position(), _end_of_shot(numbers.reach))


func _fire(numbers: SniperSkillData) -> void:
	_fired = true
	_warnings.clear()
	_free_beam()
	var tracer := AimBeam.new()
	get_parent().add_child(tracer)
	tracer.trace(_muzzle_position(), _end_of_shot(numbers.reach), TRACER_SECONDS)
	_play_shoot_anim()
	_sound_attack(&"enemy_bow")
	strike_line(_aim, numbers.reach, numbers.width, numbers.damage, data.knockback_force)


func _muzzle_position() -> Vector3:
	var muzzle := get_node_or_null(^"Muzzle") as Marker3D
	return muzzle.global_position if muzzle != null else global_position + Vector3.UP * MUZZLE_HEIGHT


## The point reach metres along the locked aim, at the muzzle's height.
func _end_of_shot(reach: float) -> Vector3:
	var end := global_position + _aim * reach
	end.y = _muzzle_position().y
	return end


func _free_beam() -> void:
	if is_instance_valid(_beam):
		_beam.queue_free()
	_beam = null


func end_skill(cooldown: float) -> void:
	_free_beam()
	super(cooldown)


func _on_skill_cancelled() -> void:
	_free_beam()
