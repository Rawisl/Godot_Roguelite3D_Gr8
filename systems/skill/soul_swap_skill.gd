class_name SoulSwapSkill
extends TimedSkill
## Soul Swap: the first press leaves a soul where the commander stands, for up to duration seconds. A second press
## of the key pulls the commander to the soul: the straight line from the place it leaves to the soul bursts
## (width metres wide, damage), and the soul bursts too (radius metres, soul_damage); an enemy in both takes both,
## each once. All of it happens in the physics step after the press, so the damage, the move and the picture
## come together and the enemies cannot step out of it.
## The string between the two snaps when the commander is more than MAX_STRING metres from the soul on the ground,
## when it has gone into or out of the Hazard room, or when the time is up: nothing moves and only the soul bursts,
## and that burst is a weaker beat. A press that finds the string snapped already does the same. The commander
## lands on the soul's place when a commander-sized body fits there, else on the nearest free spot within
## LANDING_SEARCH metres (no wall, structure, spawn zone or living enemy), at the soul's ground height; with no
## free spot it stays where it is and both bursts still happen. The move is Commander.jump_to: no i-frames, and
## no dodge, deploy or recall is announced.
## The skill is carried on the commander: its death or the town fades the soul and nothing bursts. The cooldown
## starts when the soul is gone, however it went. It never moves or holds an enemy. Its moments for the sound
## are "swap" (the second press took), "burst" (the soul bursts) and "snap" (the string broke). A single tier skill.

## Metres on the ground between the commander and the soul beyond which the string snaps.
const MAX_STRING := 15.0
## Metres round the soul in which a free landing spot is searched when the soul's own place is taken.
const LANDING_SEARCH := 2.0

## The second press took: the commander left from and the line of the burst runs to to (the soul). moved is false
## when no free spot was found, then landing is the commander's own place.
signal swapped(from: Vector3, to: Vector3, landing: Vector3, moved: bool)
## The soul burst at point. weak is true when the string snapped or the time ran out, the beat is then a lighter one.
signal soul_burst(point: Vector3, weak: bool)

var _swap_pending := false
var _ended := false
var _cast_in_room := false
var _line_shape := BoxShape3D.new()
var _line_query: HitboxQuery


func effect_length() -> float:
	return value(&"duration")


func cooldown_from_end() -> bool:
	return true


func ends_with_commander() -> bool:
	return true


func accepts_repress() -> bool:
	return not _swap_pending and not _ended


func _ready() -> void:
	super._ready()
	_cast_in_room = _caster_in_room()


## The second press: asked at once, done at the next physics step.
func repress() -> void:
	if _swap_pending or _ended or elapsed >= effect_length():
		return
	_swap_pending = true


## Where the soul stands.
func soul_point() -> Vector3:
	return global_position


## Metres on the ground from the commander to the soul.
func string_length() -> float:
	return _flat_distance(caster.global_position, global_position)


## Game seconds of the soul left, 0 once it is over.
func time_left() -> float:
	return 0.0 if _ended else maxf(effect_length() - elapsed, 0.0)


## True while the soul stands and has neither been swapped to nor burst.
func is_open() -> bool:
	return not _ended


func _advance(_from: float, to: float) -> bool:
	if _ended:
		return false
	if _swap_pending:
		_swap_pending = false
		_swap()
		return false
	if not _string_holds():
		_burst_soul(true)
		return false
	if to >= effect_length():
		_burst_soul(true)
		return false
	return true


## True while the commander is within reach of the string.
func _string_holds() -> bool:
	if _caster_in_room() != _cast_in_room:
		return false
	return string_length() <= MAX_STRING


func _caster_in_room() -> bool:
	return caster.has_method(&"is_in_hazard_room") and caster.call(&"is_in_hazard_room") == true


func _swap() -> void:
	if not _string_holds():
		_burst_soul(true)
		return
	_ended = true
	var from := caster.global_position
	var to := global_position
	var landing: Variant = _landing_spot()
	var moved := landing != null
	var spot: Vector3 = landing if moved else from
	EventBus.skill_moment.emit(data.id, &"swap", from)
	# Told before the move so the picture can copy the commander where it stood.
	swapped.emit(from, to, spot, moved)
	_hit_line(from, to)
	if moved:
		_move_caster(spot)
	_burst_soul(false)


## The nearest free spot to the soul, or null. It keeps the soul's ground height.
func _landing_spot() -> Variant:
	var locator := caster.get_node_or_null(^"DeployLocator") as DeployLocator
	if locator == null:
		return global_position
	var found: Variant = locator.find_clear_spot(global_position, LANDING_SEARCH)
	if found == null:
		return null
	return Vector3((found as Vector3).x, global_position.y, (found as Vector3).z)


func _move_caster(spot: Vector3) -> void:
	if caster.has_method(&"jump_to"):
		caster.call(&"jump_to", spot)
		return
	caster.global_position = spot


## Hits every enemy whose hurt box touches the strip width metres wide between from and to, each once.
func _hit_line(from: Vector3, to: Vector3) -> void:
	var world := get_world_3d()
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if world == null or flat.length() < 0.01:
		return
	var dir := flat.normalized()
	if _line_query == null:
		_line_query = SkillGeometry.make_query(_line_shape, data.id)
	_line_shape.size = Vector3(value(&"width"), data.hit_height, flat.length())
	var xform := SkillGeometry.standing_transform(from + flat * 0.5, data.hit_height, Basis.looking_at(dir, Vector3.UP))
	var found := _line_query.hit(world.direct_space_state, xform)
	for enemy in SkillGeometry.damageable(SkillHitOrder.order(found, caster, dir)):
		if not is_instance_valid(enemy):
			continue
		hit(enemy, value(&"damage"), dir)


## The soul bursts where it stands; weak when the string snapped or the time ran out.
func _burst_soul(weak: bool) -> void:
	_ended = true
	var point := global_position
	if weak:
		EventBus.skill_moment.emit(data.id, &"snap", point)
	EventBus.skill_moment.emit(data.id, &"burst", point)
	soul_burst.emit(point, weak)
	for enemy in targets_in_circle(point, value(&"radius")):
		if not is_instance_valid(enemy):
			continue
		hit(enemy, value(&"soul_damage"), flat_dir(point, enemy))


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
