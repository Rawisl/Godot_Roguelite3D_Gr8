extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Ember golem. It flings both fists out on wide curves; they come back the way of a thrown blade.
## Until it has them again it can do nothing and takes double.
## An elite's fists dig in at the far end and blow the ground up before they come back.

const Fist := preload("res://levels/inferno/enemies/ember_fist.gd")
const WIND := 0.8
const THROW := 0.45
## Seconds into the throw at which the fists leave the arms.
const LOOSE := 0.19
const CATCH := 0.6
const REACH := 9.0
const HANDLESS_TAKES := 2.0

## One of this throw's two blasts has hit the commander.
var blast_struck := false
var _fists: Array[Node] = []
var _way := Vector3.FORWARD


func _try_skill() -> void:
	if hero_within(REACH) == null:
		return
	start_skill(&"wind")
	face(hero().global_position)
	play_timed(&"wind", WIND)
	sfx(&"inf_golem_wind")


func _tick_skill(delta: float) -> void:
	match skill:
		&"wind":
			var target := hero()
			if skill_time < WIND - 0.35 and target != null:
				face(target.global_position)
			elif _warnings.is_empty():
				_way = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
				warn_line(&"inf_fists", _way, REACH, 3.2, 0.35 + LOOSE)
			if skill_time >= WIND:
				skill = &"throw"
				skill_time = 0.0
				play_timed(&"throw", THROW)
		&"throw":
			if skill_time >= LOOSE and _fists.is_empty():
				_loose()
			if skill_time >= THROW:
				skill = &"handless"
				skill_time = 0.0
				play_timed(&"handless")
		&"handless":
			if _fists.all(func(fist: Variant) -> bool: return not is_instance_valid(fist)):
				_fists.clear()
				skill = &"catch"
				skill_time = 0.0
				play_timed(&"catch", CATCH)
				sfx(&"inf_fist_catch")
				Fx.flash(holder(), ahead(0.8, 1.2), Fx.GOLD, 1.8)
		&"catch":
			if skill_time >= CATCH:
				end_skill(5.0)


func _loose() -> void:
	blast_struck = false
	_warnings.clear()
	sfx(&"inf_fist_launch")
	var side := Vector3(_way.z, 0.0, -_way.x)
	for hand: float in [1.0, -1.0]:
		var fist := Fist.new()
		fist.thrower = self
		fist.start = global_position + side * hand * 1.0 + _way * 0.8 + Vector3.UP * 1.1
		fist.way = _way
		fist.side = side * hand
		fist.reach = REACH
		fist.plants = has_elite_skill()
		holder().add_child(fist)
		_fists.append(fist)
		# Blown off the wrist.
		Fx.flash(holder(), fist.start, Fx.FIRE, 1.3, 0.16)
	Fx.dust(holder(), global_position, 1.1, 8)


func get_untyped_resist() -> float:
	return super() * (HANDLESS_TAKES if skill == &"handless" else 1.0)


func _on_skill_cancelled() -> void:
	for fist in _fists:
		if is_instance_valid(fist):
			fist.drop()
	_fists.clear()
