extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Ember golem. It flings both fists out on wide curves that clap together on the commander, then they come back the
## way of a thrown blade. Until it has them again it can do nothing and takes double.
## An elite's fists dig in where they clapped and blow the ground up before they come back.

const Fist := preload("res://levels/inferno/enemies/ember_fist.gd")
const WIND := 0.8
const THROW := 0.45
## Seconds into the throw at which the fists leave the arms.
const LOOSE := 0.19
const CATCH := 0.6
const REACH := 9.0
## The nearest the fists clap: closer, their curves have no room.
const NEAREST := 3.0
## Seconds before the throw at which the spot is locked.
const LOCKED := 0.1
const HANDLESS_TAKES := 2.0

## One of this throw's two blasts has hit the commander.
var blast_struck := false
## Whether this throw has hit the commander on the way out, and on the way back.
var struck: Array[bool] = [false, false]
var _fists: Array[Node] = []
var _way := Vector3.FORWARD
var _spot := Vector3.ZERO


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
			if skill_time < WIND - LOCKED and target != null:
				face(target.global_position)
			elif _warnings.is_empty():
				_lock()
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


## Where the fists will clap: just ahead of the commander, within the golem's reach.
func _lock() -> void:
	var away := lead_hero() - global_position
	away.y = 0.0
	face(global_position + away)
	_way = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	_spot = global_position + _way * clampf(away.length(), NEAREST, REACH)
	warn_circle(&"inf_fists", _spot, Fist.CLAP, LOCKED + LOOSE + Fist.OUT)


func _loose() -> void:
	blast_struck = false
	struck = [false, false]
	_warnings.clear()
	sfx(&"inf_fist_launch")
	var side := Vector3(_way.z, 0.0, -_way.x)
	for hand: float in [1.0, -1.0]:
		var fist := Fist.new()
		fist.thrower = self
		fist.start = global_position + side * hand * 1.0 + _way * 0.8 + Vector3.UP * 1.1
		fist.spot = Vector3(_spot.x, fist.start.y, _spot.z)
		fist.side = side * hand
		fist.claps = hand > 0.0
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
			if is_leaving:
				fist.queue_free()
			else:
				fist.drop()
	_fists.clear()
