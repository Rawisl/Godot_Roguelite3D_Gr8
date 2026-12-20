class_name MirrorArraySkill
extends TimedSkill
## Mirror Array: five mirrors rise along the way the commander aims, 1.5 m apart along it and 2 m off it, one
## side after the other starting on the left. After RISE_TIME seconds a beam width metres wide runs from the
## commander's feet to the first mirror, on to the fifth and back to the first, LEG_TIME seconds a leg, and
## hits what stands on the part of each leg it has passed: an enemy takes one hit on the way out and one on the
## way back, however many legs cross it. Then the mirrors shatter from the far one to the near one, SHATTER_GAP
## seconds apart; each blast is radius metres round its mirror and an enemy takes at most one of the five. The
## places are fixed at the cast (the commander's feet and aim then), so the commander walks on. The array is left
## on the field: it plays on when the commander dies or enters Commander mode. The cooldown counts from the
## cast. Nothing is stunned, slowed or moved. Its moments for the sound are "bounce" (the beam reaches a mirror)
## and "shatter". A single tier skill.

const MIRROR_COUNT := 5
## Metres along the aim between the commander and the first mirror, and between two mirrors.
const MIRROR_STEP := 1.5
## Metres from the aim line to every mirror; the layout does not grow with the card's meta level.
const MIRROR_OFFSET := 2.0
## Game seconds the mirrors take to stand.
const RISE_TIME := 0.3
## Game seconds the beam takes for one leg, and the mirrors between two shatters.
const LEG_TIME := 0.12
const SHATTER_GAP := 0.06
## Legs: commander to the first mirror, on to the fifth, then back to the first.
const LEG_COUNT := MIRROR_COUNT * 2 - 1
## Metres the array reaches along the aim (the farthest mirror).
const REACH := MIRROR_STEP * MIRROR_COUNT

## The beam reached the mirror index (0 nearest); back is true on the way back.
signal bounced(index: int, point: Vector3, back: bool)
## The beam hit an enemy standing at point.
signal beam_hit(point: Vector3, back: bool)
## The mirror index shattered.
signal shattered(index: int, point: Vector3)
## The last mirror shattered (not sent when the skill is cut or the run ends).
signal ended

var _origin := Vector3.ZERO
var _dir := Vector3.FORWARD
var _places: Array[Vector3] = []
var _beam_box: BoxShape3D
var _beam_query: HitboxQuery
## True once leg i has been swept to its end and its mirror announced.
var _leg_done: Array[bool] = []
## Instance ids already hit on the way out, on the way back, and by a shatter.
var _hit_out: Dictionary = {}
var _hit_back: Dictionary = {}
var _hit_shatter: Dictionary = {}
var _shattered := 0
var _finished := false


## The five mirror places for a caster at origin aiming along dir (flat): MIRROR_STEP apart along it, MIRROR_OFFSET
## off it, the first on the left and the others one side after the other. Logic, picture and aim preview use this.
static func mirror_places(origin: Vector3, dir: Vector3) -> Array[Vector3]:
	var flat := _flat(dir)
	var left := Vector3.UP.cross(flat)
	var places: Array[Vector3] = []
	for i in MIRROR_COUNT:
		var side := 1.0 if i % 2 == 0 else -1.0
		places.append(origin + flat * (MIRROR_STEP * float(i + 1)) + left * (MIRROR_OFFSET * side))
	return places


## Start and end of the beam's leg leg, for a caster at origin with these places.
## Legs 0 to 4 go out (commander, mirror 1, ... mirror 5), legs 5 to 8 come back (mirror 5 ... mirror 1).
static func leg_ends(leg: int, origin: Vector3, places: Array[Vector3]) -> PackedVector3Array:
	if leg < MIRROR_COUNT:
		return PackedVector3Array([origin if leg == 0 else places[leg - 1], places[leg]])
	var back := leg - MIRROR_COUNT
	return PackedVector3Array([places[MIRROR_COUNT - 1 - back], places[MIRROR_COUNT - 2 - back]])


## Which mirror the beam arrives at when leg leg ends (0 nearest).
static func leg_target(leg: int) -> int:
	return leg if leg < MIRROR_COUNT else LEG_COUNT - 1 - leg


## The way each mirror's face looks (flat, unit): the bisector of the beam coming in and going out, so the bounce
## in the picture is the bounce the beam makes. The farthest mirror turns the beam round, so it faces along it.
static func mirror_facings(origin: Vector3, places: Array[Vector3]) -> Array[Vector3]:
	var facings: Array[Vector3] = []
	for i in MIRROR_COUNT:
		var came_from := origin if i == 0 else places[i - 1]
		var going_to := places[i + 1] if i < MIRROR_COUNT - 1 else places[i - 1]
		var way_in := _flat(places[i] - came_from)
		var way_out := _flat(going_to - places[i])
		var bisector := way_out - way_in
		facings.append(_flat(bisector if bisector.length() > 0.001 else way_in))
	return facings


## Game seconds after the cast at which leg leg starts.
static func leg_start(leg: int) -> float:
	return RISE_TIME + LEG_TIME * float(leg)


## Game seconds after the cast at which mirror index shatters: the far one first.
static func shatter_time(index: int) -> float:
	return RISE_TIME + LEG_TIME * float(LEG_COUNT) + SHATTER_GAP * float(MIRROR_COUNT - 1 - index)


## Game seconds after the cast at which the last mirror shatters.
static func total_time() -> float:
	return shatter_time(0)


## The ground-plane part of dir, unit length; forward when it points straight up or down.
static func _flat(dir: Vector3) -> Vector3:
	var flat := Vector3(dir.x, 0.0, dir.z)
	return flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD


func effect_length() -> float:
	return 0.0


func _ready() -> void:
	super._ready()
	_origin = caster.global_position
	var aim: Variant = caster.get(&"aim_dir")
	_dir = _flat(aim if aim is Vector3 else Vector3.FORWARD)
	_places = mirror_places(_origin, _dir)
	_leg_done.resize(LEG_COUNT)
	_leg_done.fill(false)
	_beam_box = BoxShape3D.new()
	_beam_box.size = Vector3(value(&"width"), data.hit_height, 1.0)
	_beam_query = SkillGeometry.make_query(_beam_box, data.id)


## Where the commander stood at the cast.
func origin() -> Vector3:
	return _origin


## The way the array points.
func direction() -> Vector3:
	return _dir


## The five mirror places, nearest first.
func places() -> Array[Vector3]:
	return _places


## True once the last mirror has shattered.
func is_done() -> bool:
	return _finished


func _advance(_from: float, to: float) -> bool:
	for leg in LEG_COUNT:
		if to < leg_start(leg):
			break
		if _leg_done[leg]:
			continue
		var progress := clampf((to - leg_start(leg)) / LEG_TIME, 0.0, 1.0)
		_sweep(leg, progress)
		if progress >= 1.0:
			_leg_done[leg] = true
			_arrive(leg)
	while _shattered < MIRROR_COUNT and to >= shatter_time(MIRROR_COUNT - 1 - _shattered):
		_shatter(MIRROR_COUNT - 1 - _shattered)
		_shattered += 1
	if _shattered < MIRROR_COUNT:
		return true
	_finished = true
	ended.emit()
	return false


## Hits what stands on the part of leg leg the beam has passed, once per enemy on the way out and once on the way back.
func _sweep(leg: int, progress: float) -> void:
	var ends := leg_ends(leg, _origin, _places)
	var way := ends[1] - ends[0]
	way.y = 0.0
	var passed := way.length() * progress
	if passed < 0.001:
		return
	var dir := way.normalized()
	var back := leg >= MIRROR_COUNT
	var already := _hit_back if back else _hit_out
	_beam_box.size = Vector3(value(&"width"), data.hit_height, passed)
	var xform := SkillGeometry.standing_transform(ends[0] + dir * (passed * 0.5), data.hit_height, Basis.looking_at(dir, Vector3.UP))
	for enemy in _enemies_at(xform):
		if not is_instance_valid(enemy):
			continue
		var id := enemy.get_instance_id()
		if already.has(id):
			continue
		already[id] = true
		var at := enemy.global_position
		hit(enemy, value(&"damage"), dir)
		beam_hit.emit(at, back)


## The beam reached the mirror at the end of leg leg.
func _arrive(leg: int) -> void:
	var index := leg_target(leg)
	EventBus.skill_moment.emit(data.id, &"bounce", _places[index])
	bounced.emit(index, _places[index], leg >= MIRROR_COUNT)


## Mirror index bursts: every enemy within radius of it that no earlier mirror of this cast hit takes one hit.
func _shatter(index: int) -> void:
	var place := _places[index]
	EventBus.skill_moment.emit(data.id, &"shatter", place)
	shattered.emit(index, place)
	for enemy in targets_in_circle(place, value(&"radius")):
		if not is_instance_valid(enemy):
			continue
		var id := enemy.get_instance_id()
		if _hit_shatter.has(id):
			continue
		_hit_shatter[id] = true
		hit(enemy, value(&"shatter_damage"), flat_dir(place, enemy), true)


## Live, damageable enemies whose hurt box touches the beam box at xform.
func _enemies_at(xform: Transform3D) -> Array[Node3D]:
	var world := get_world_3d()
	if world == null:
		return []
	return SkillGeometry.damageable(_beam_query.hit(world.direct_space_state, xform))
