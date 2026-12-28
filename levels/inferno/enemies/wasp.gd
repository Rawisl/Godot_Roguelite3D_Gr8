extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Ember wasp. It circles the commander out of reach, lines up and dives. A dive that runs into
## something solid wedges the sting in it: it hangs there, taking half as much again, until it wrenches
## free. A dive that only misses flies on, so stand with a wall behind you and step aside late.
## An elite's dive that lands leaves venom in the commander.

const Venom := preload("res://levels/inferno/enemies/wasp_venom.gd")
const ORBIT := 4.6
const AIM := 0.9
## Seconds before the dive at which its line stops following.
const LOCK := 0.3
const DIVE := 0.35
const PAST := 3.2
const STUCK := 2.2
const PULL := 0.5
const RISE := 0.35
const STUCK_TAKES := 1.5
const DIVE_MULT := 1.6

var _way := Vector3.FORWARD
var _length := 6.0
var _hit := false
var _turn := 1.0
## What the dive sheds behind it.
var _trail: CPUParticles3D


func _ready() -> void:
	super()
	_turn = 1.0 if randf() < 0.5 else -1.0
	_trail = Fx.spark_trail(2, 1.0, Fx.GOLD, 0.3)
	_trail.position.y = 0.7
	add_child(_trail)


func _hold_ground(_delta: float) -> bool:
	if not is_after_hero() or hero_within(10.0) == null:
		set_model_height(0.0)
		return false
	var target := hero()
	var out := global_position - target.global_position
	out.y = 0.0
	if out.length_squared() < 0.04:
		out = Vector3.RIGHT
	# Round it, drawn back to its distance.
	var way := out.normalized().cross(Vector3.UP) * _turn + out.normalized() * clampf(ORBIT - out.length(), -1.0, 1.0)
	walk_along(way)
	face(target.global_position)
	keep_clip(&"walk")
	set_model_height(0.5)
	if skill_cooldown <= 0.0:
		_line_up(target)
	return true


func _line_up(target: Node3D) -> void:
	start_skill(&"aim")
	face(target.global_position)
	play_timed(&"aim")
	sfx(&"inf_wasp_aim")


func _tick_skill(delta: float) -> void:
	match skill:
		&"aim":
			var target := hero()
			if skill_time < AIM - LOCK and target != null:
				face(target.global_position)
			elif _warnings.is_empty():
				_length = (flat_distance(target.global_position) if target != null else 4.0) + PAST
				_way = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
				warn_line(&"inf_dive", _way, _length, 1.1, LOCK)
			if skill_time >= AIM:
				_hit = false
				_warnings.clear()
				skill = &"dive"
				skill_time = 0.0
				play_timed(&"dive", DIVE)
				sfx(&"inf_wasp_dive")
				Blow.needle(holder(), ahead(0.6, 1.0), rotation.y, 2.4, Fx.GOLD)
		&"dive":
			# Not on the first tick: its collisions are still those of the walk before.
			if skill_time > delta * 1.5 and _hit_solid():
				_stick()
				return
			velocity = _way * (_length / DIVE)
			set_model_height(lerpf(0.5, -0.1, skill_time / DIVE))
			_trail.emitting = true
			if not _hit:
				_hit = strike_hero(global_position + _way * 0.4, 1.2, DIVE_MULT, 1.5)
			if skill_time >= DIVE:
				velocity = Vector3.ZERO
				_trail.emitting = false
				skill = &"rise"
				skill_time = 0.0
				play_timed(&"walk")
		&"rise":
			set_model_height(lerpf(-0.1, 0.5, skill_time / RISE))
			if skill_time >= RISE:
				end_skill(3.2)
		&"stuck":
			if fmod(skill_time, 0.45) < delta:
				sfx(&"inf_wasp_stuck")
				Fx.dust(holder(), ahead(0.8, 0.8), 0.45, 4)
			if skill_time >= STUCK:
				_pull_free()
		&"pull":
			set_model_height(lerpf(-0.2, 0.5, skill_time / PULL))
			if skill_time >= PULL:
				end_skill(3.2)


func _strike_foe(foe: Node3D, centre: Vector3, radius: float, damage_mult: float, knockback: float) -> bool:
	var landed := super(foe, centre, radius, damage_mult, knockback)
	if landed and skill == &"dive" and has_elite_skill() and foe.is_in_group(&"commander"):
		Venom.sting(foe, self)
	return landed


## True once the dive has run into a wall, a rock, the fortress: anything that stands, not a body.
func _hit_solid() -> bool:
	for i in get_slide_collision_count():
		var bump := get_slide_collision(i)
		var normal := bump.get_normal()
		if absf(normal.y) < 0.5 and normal.dot(_way) < -0.35 and not bump.get_collider() is Enemy:
			return true
	return false


func _stick() -> void:
	skill = &"stuck"
	skill_time = 0.0
	_trail.emitting = false
	velocity = Vector3.ZERO
	_warnings.clear()
	set_model_height(0.0)
	play_timed(&"stuck")
	sfx(&"inf_sting")
	Fx.flash(holder(), ahead(0.8, 1.2), Fx.GOLD, 1.1, 0.14)
	Fx.rocks(holder(), ahead(0.8, 1.2), 5, 1.2, 0.18, global_position.y)
	Fx.dust(holder(), ahead(0.8, 0.8), 0.8, 8)


func _pull_free() -> void:
	skill = &"pull"
	skill_time = 0.0
	play_timed(&"pull", PULL)


func get_untyped_resist() -> float:
	return super() * (STUCK_TAKES if skill == &"stuck" else 1.0)


func _on_skill_cancelled() -> void:
	set_model_height(0.0)
	_trail.emitting = false
