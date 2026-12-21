class_name MirrorArraySkill
extends TimedSkill
## Mirror Array: five mirrors rise at the corners of a regular pentagon round the cursor (kept within cast_range
## of the caster), PENTAGON_RADIUS metres from the centre, the first one on the way the commander aims. After RISE_TIME seconds a beam width metres wide
## runs from the centre to the first mirror, then bounces from mirror to mirror along the star of the
## pentagon (1, 3, 5, 2, 4 and back to 1) LAPS times, LEG_TIME seconds a leg, and hits what stands on the part of
## each leg it has passed: an enemy takes at most one hit in each half lap (PASS_LEGS legs), however many legs
## cross it, so up to PASS_COUNT hits. Then the mirrors shatter from the last one to the first, SHATTER_GAP seconds apart; each blast is
## radius metres round its mirror and an enemy takes at most one of the five. The places are fixed at the cast
## (the cursor spot and aim then), so the commander walks on. The array is left on the field: it plays on
## when the commander dies or enters Commander mode. The cooldown counts from the cast. Nothing is stunned,
## slowed or moved. Its moments for the sound are "bounce" (the beam reaches a mirror) and "shatter". A single
## tier skill.

const MIRROR_COUNT := 5
## Metres from the centre to every corner of the pentagon.
const PENTAGON_RADIUS := 3.0
## Game seconds the mirrors take to stand.
const RISE_TIME := 0.3
## Game seconds the beam takes for one leg, and the mirrors between two shatters.
const LEG_TIME := 0.12
const SHATTER_GAP := 0.06
## The mirrors the beam visits, in order: the star of the pentagon, closing on the first. Leg 0 comes from the
## commander's feet, leg k runs from PATH[k - 1] to PATH[k].
const PATH: Array[int] = [0, 2, 4, 1, 3, 0, 2, 4, 1, 3, 0]
## Times the beam runs the star.
const LAPS := 2
const LEG_COUNT := 11
## Legs that share one hit per enemy, and how many such passes the beam makes.
const PASS_LEGS := 3
const PASS_COUNT := 4
## The first leg of the second lap: the legs from here on are drawn as the way back.
const BACK_FROM := 6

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
## Instance ids already hit, per pass of the beam, and by a shatter.
var _hit_passes: Array[Dictionary] = [{}, {}, {}, {}]
var _hit_shatter: Dictionary = {}
var _shattered := 0
var _finished := false
var _prepared := false


## The five mirror places for a caster at origin aiming along dir (flat): the corners of a regular pentagon
## PENTAGON_RADIUS from origin, the first on the aim and the others turning clockwise seen from above. Logic,
## picture and aim preview use this.
static func mirror_places(origin: Vector3, dir: Vector3) -> Array[Vector3]:
	var flat := _flat(dir)
	var places: Array[Vector3] = []
	for i in MIRROR_COUNT:
		places.append(origin + flat.rotated(Vector3.UP, -TAU * float(i) / float(MIRROR_COUNT)) * PENTAGON_RADIUS)
	return places


## Start and end of the beam's leg leg, for a caster at origin with these places.
static func leg_ends(leg: int, origin: Vector3, places: Array[Vector3]) -> PackedVector3Array:
	var start := origin if leg == 0 else places[PATH[leg - 1]]
	return PackedVector3Array([start, places[PATH[leg]]])


## Which mirror the beam arrives at when leg leg ends (0 is the one on the aim).
static func leg_target(leg: int) -> int:
	return PATH[leg]


## The way each mirror's face looks (flat, unit): in toward the middle of the pentagon.
static func mirror_facings(origin: Vector3, places: Array[Vector3]) -> Array[Vector3]:
	var facings: Array[Vector3] = []
	for i in MIRROR_COUNT:
		facings.append(_flat(origin - places[i]))
	return facings


## Game seconds after the cast at which leg leg starts.
static func leg_start(leg: int) -> float:
	return RISE_TIME + LEG_TIME * float(leg)


## Game seconds after the cast at which mirror index shatters: the last one first.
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
	_leg_done.resize(LEG_COUNT)
	_leg_done.fill(false)
	_beam_box = BoxShape3D.new()
	_beam_box.size = Vector3(value(&"width"), data.hit_height, 1.0)
	_beam_query = SkillGeometry.make_query(_beam_box, data.id)


## Fixes the places the first time they are asked for: the spawn puts the skill on the spot only after it is ready.
func _prepare() -> void:
	if _prepared:
		return
	_prepared = true
	_origin = global_position
	var aim: Variant = caster.get(&"aim_dir")
	_dir = _flat(aim if aim is Vector3 else Vector3.FORWARD)
	_places = mirror_places(_origin, _dir)


## The centre of the pentagon: where the cursor pointed at the cast.
func origin() -> Vector3:
	_prepare()
	return _origin


## The way the array points.
func direction() -> Vector3:
	_prepare()
	return _dir


## The five mirror places, nearest first.
func places() -> Array[Vector3]:
	_prepare()
	return _places


## True once the last mirror has shattered.
func is_done() -> bool:
	return _finished


func _advance(_from: float, to: float) -> bool:
	_prepare()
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
	var back := leg >= BACK_FROM
	var already: Dictionary = _hit_passes[mini(leg / PASS_LEGS, PASS_COUNT - 1)]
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
	bounced.emit(index, _places[index], leg >= BACK_FROM)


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
