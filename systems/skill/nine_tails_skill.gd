class_name NineTailsSkill
extends TimedSkill
## Nine Tails: nine spirit tails open behind the caster for OPEN_TIME seconds, then the first eight stab one
## after the other, STAB_GAP seconds apart, and the ninth sweeps STAB_FINAL_GAP seconds after the eighth.
## The cone (CONE_DEG degrees, range metres) is taken at each stab from where the caster stands and looks at
## that moment, not at the cast. Stabs 1 to 8 pick an enemy in the cone, the one stabbed least so far and the
## nearest on a tie, so a crowd shares the stabs and a lone enemy takes them all. A stab is a strip width
## metres wide and range metres long from the caster through the chosen enemy, and hits every enemy it
## touches once. With no enemy in the cone the strips fan out over it from left to right and still hit
## whatever they touch. The ninth hits every enemy in the cone once for final_damage. The cooldown counts from
## the cast. The skill is carried on the commander: it goes when the commander dies or enters Commander mode,
## and the stabs not yet made are lost. It never moves or holds an enemy. Its moments for the sound are
## "stab" and "final". A single tier skill.

const TAIL_COUNT := 9
const STAB_COUNT := 8
## Game seconds the tails take to open before the first stab.
const OPEN_TIME := 0.5
const STAB_GAP := 0.15
## Game seconds between the eighth stab and the ninth tail.
const STAB_FINAL_GAP := 0.3
const CONE_DEG := 120.0

## A stab landed: its number (0 to STAB_COUNT - 1), where the strip starts, its flat direction, and where
## each enemy it touched stood.
signal stab(index: int, origin: Vector3, dir: Vector3, hit_points: PackedVector3Array)
## The ninth tail swept the cone: where it starts, the way the commander looked, and where each enemy it touched stood.
signal final_sweep(origin: Vector3, dir: Vector3, hit_points: PackedVector3Array)

## Stabs made so far; the ninth is made after the last of them.
var _stabs_done := 0
var _final_done := false
## How many stabs each enemy has taken as the chosen one: instance id -> count.
var _stabbed: Dictionary = {}
var _cone_query: HitboxQuery
var _cone_shapes: Array[ConvexPolygonShape3D] = []
var _strip_query: HitboxQuery
var _strip_shape: BoxShape3D


## Game seconds after the cast at which tail index (0 to TAIL_COUNT - 1) strikes; the last one is the ninth.
static func stab_time(index: int) -> float:
	if index >= STAB_COUNT:
		return OPEN_TIME + STAB_GAP * float(STAB_COUNT - 1) + STAB_FINAL_GAP
	return OPEN_TIME + STAB_GAP * float(index)


## Flat direction of stab index when the cone holds no enemy: the strips fan over the cone from the left of
## aim to its right.
static func fan_dir(aim: Vector3, index: int) -> Vector3:
	var half := deg_to_rad(CONE_DEG) * 0.5
	var share := float(index) / float(STAB_COUNT - 1)
	return _flat(aim).rotated(Vector3.UP, lerpf(half, -half, share))


## The ground-plane part of dir, unit length; forward when it points straight up or down.
static func _flat(dir: Vector3) -> Vector3:
	var flat := Vector3(dir.x, 0.0, dir.z)
	return flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD


func _ready() -> void:
	super._ready()
	var length := value(&"range")
	_cone_shapes = HitboxQuery.make_sector_prism(length, CONE_DEG, data.hit_height)
	_cone_query = SkillGeometry.make_query(null, data.id)
	_cone_query.set_shapes(_cone_shapes)
	_strip_shape = BoxShape3D.new()
	_strip_shape.size = Vector3(value(&"width"), data.hit_height, length)
	_strip_query = SkillGeometry.make_query(_strip_shape, data.id)


func ends_with_commander() -> bool:
	return true


## The number of stabs made so far (the ninth tail not counted).
func stabs_done() -> int:
	return _stabs_done


func _advance(_from: float, to: float) -> bool:
	global_position = caster.global_position
	while _stabs_done < STAB_COUNT and to >= stab_time(_stabs_done):
		_stab(_stabs_done)
		_stabs_done += 1
	if _stabs_done >= STAB_COUNT and not _final_done and to >= stab_time(STAB_COUNT):
		_final_done = true
		_sweep()
	return not _final_done


func _stab(index: int) -> void:
	var origin := caster.global_position
	var aim := _aim_dir()
	var chosen := _pick(_enemies_in_cone(origin, aim), origin)
	var dir := fan_dir(aim, index)
	if chosen != null:
		_stabbed[chosen.get_instance_id()] = int(_stabbed.get(chosen.get_instance_id(), 0)) + 1
		var offset := chosen.global_position - origin
		dir = _flat(offset) if Vector2(offset.x, offset.z).length() > 0.01 else _flat(aim)
	var struck := _enemies_in_strip(origin, dir)
	EventBus.skill_moment.emit(data.id, &"stab", origin + dir * value(&"range"))
	stab.emit(index, origin, dir, _points_of(struck))
	for enemy in struck:
		if is_instance_valid(enemy):
			hit(enemy, value(&"damage"), dir)


func _sweep() -> void:
	var origin := caster.global_position
	var aim := _aim_dir()
	var struck := _enemies_in_cone(origin, aim)
	EventBus.skill_moment.emit(data.id, &"final", origin + aim * value(&"range") * 0.5)
	final_sweep.emit(origin, aim, _points_of(struck))
	for enemy in struck:
		if is_instance_valid(enemy):
			hit(enemy, value(&"final_damage"), aim, true)


## The enemy of candidates that has been stabbed least, the nearest to origin on a tie; null when there is none.
func _pick(candidates: Array[Node3D], origin: Vector3) -> Node3D:
	var best: Node3D = null
	var best_count := 0
	var best_distance := 0.0
	for enemy in candidates:
		var taken := int(_stabbed.get(enemy.get_instance_id(), 0))
		var offset := enemy.global_position - origin
		var distance := Vector2(offset.x, offset.z).length()
		if best == null or taken < best_count or (taken == best_count and distance < best_distance):
			best = enemy
			best_count = taken
			best_distance = distance
	return best


## Live, damageable enemies whose hurt box touches the cone from origin along aim.
func _enemies_in_cone(origin: Vector3, aim: Vector3) -> Array[Node3D]:
	var world := get_world_3d()
	if world == null:
		return []
	var xform := Transform3D(Basis.looking_at(_flat(aim), Vector3.UP), origin)
	return SkillGeometry.damageable(_cone_query.hit(world.direct_space_state, xform))


## Live, damageable enemies whose hurt box touches the strip that starts at origin and runs along dir.
func _enemies_in_strip(origin: Vector3, dir: Vector3) -> Array[Node3D]:
	var world := get_world_3d()
	if world == null:
		return []
	var centre := origin + dir * value(&"range") * 0.5
	var xform := SkillGeometry.standing_transform(centre, data.hit_height, Basis.looking_at(dir, Vector3.UP))
	return SkillGeometry.damageable(_strip_query.hit(world.direct_space_state, xform))


static func _points_of(enemies: Array[Node3D]) -> PackedVector3Array:
	var points := PackedVector3Array()
	for enemy in enemies:
		points.append(enemy.global_position)
	return points


## The way the caster looks, flat.
func _aim_dir() -> Vector3:
	var aim: Variant = caster.get(&"aim_dir")
	return _flat(aim) if aim is Vector3 else Vector3.FORWARD
