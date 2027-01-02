class_name AllyPools
extends MultiMeshInstance3D
## What the units that fight for the commander (HeroAlly) leave on the ground: the pool of ink under each, with a rim that
## runs down with the unit's time, and where one blew up the mark of the blast. The bits the blasts throw are drawn by
## Bits. Two draw calls, however many units and blasts there are. The first ally makes it, beside the units; it goes when
## the last ally and the last blast are gone.

const GROUP := &"ally_pools"
## A path, since this scene holds this script.
const SCENE := "res://art/vfx/demon_sword/ally_pools.tscn"
## Places it makes room for at a time.
const STEP := 16
## Seconds the mark of a blast stays, and the bits it throws fly.
const MARK_TIME := 1.3
const BITS_TIME := 0.75
## How many bits of each kind one blast throws: needles of light, sparks, puffs of smoke, scraps of ink
## (rampage_sword_bit.gdshader).
const BITS: Array[int] = [5, 6, 6, 6]
## Seconds between two blasts that are heard: those called up together go off almost at once.
const HEARD_EVERY := 0.09

var _under: Array[HeroAlly] = []
var _blasts: Array[Blast] = []
var _clock := 0.0
var _quiet := 0.0

@onready var _bits := $Bits as MultiMeshInstance3D
@onready var _sound := $Blast as AudioStreamPlayer


## Lays one under an ally that is in the tree.
static func lay(ally: HeroAlly) -> void:
	var pools := _beside(ally)
	if pools != null:
		pools._under.append(ally)
		return
	pools = (load(SCENE) as PackedScene).instantiate() as AllyPools
	pools._under.append(ally)
	# The unit's parent may be busy taking the unit in.
	ally.unit.get_parent().add_child.call_deferred(pools)


## Shows an ally blow up where it stands; reach is how far the blast goes.
static func blow_up(ally: HeroAlly, reach: float) -> void:
	var pools := _beside(ally)
	if pools == null:
		return
	var blast := Blast.new()
	blast.at = ally.unit.global_position
	blast.reach = reach
	blast.own = ally.own
	pools._blasts.append(blast)
	if ally.is_heard():
		pools._be_heard()


static func _beside(ally: HeroAlly) -> AllyPools:
	for node in ally.get_tree().get_nodes_in_group(GROUP):
		if not node.is_queued_for_deletion() and (node as AllyPools).get_parent() == ally.unit.get_parent():
			return node as AllyPools
	return null


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	multimesh = _places(DemonCallBurst.ground_quad(1.25))
	_bits.multimesh = _places(_bits_of_a_blast())


## Blasts that still show.
func blasts() -> int:
	return _blasts.size()


func _process(delta: float) -> void:
	_clock += delta
	_quiet = maxf(0.0, _quiet - delta)
	_under = _under.filter(func(ally: Variant) -> bool: return is_instance_valid(ally) and is_instance_valid(ally.unit))
	for blast in _blasts:
		blast.age += delta
	_blasts = _blasts.filter(func(blast: Blast) -> bool: return blast.age < MARK_TIME)
	if _under.is_empty() and _blasts.is_empty() and not _sound.playing:
		queue_free()
		return
	_show_ground()
	_show_bits()


func _show_ground() -> void:
	_make_room(multimesh, _under.size() + _blasts.size())
	for i in _under.size():
		var ally := _under[i]
		_put(multimesh, i, ally.unit.global_position, ally.pool_radius, Color(ally.pool_radius, ally.own, ally.pool_spread(), ally.time_share()))
	for i in _blasts.size():
		var blast := _blasts[i]
		_put(multimesh, _under.size() + i, blast.at, blast.reach, Color(blast.reach, blast.own, 0.0, -maxf(blast.age, 0.001)))
	ShaderParams.set_param(self, &"clock", _clock)


func _show_bits() -> void:
	var flying := _blasts.filter(func(blast: Blast) -> bool: return blast.age < BITS_TIME)
	_bits.visible = not flying.is_empty()
	_make_room(_bits.multimesh, flying.size())
	for i in flying.size():
		var blast: Blast = flying[i]
		_put(_bits.multimesh, i, blast.at, 1.0, Color(blast.reach, blast.own, blast.age / BITS_TIME, 0.0))


func _be_heard() -> void:
	if _quiet > 0.0:
		return
	_quiet = HEARD_EVERY
	_sound.pitch_scale = randf_range(0.92, 1.1)
	_sound.play()


static func _places(mesh: Mesh) -> MultiMesh:
	var places := MultiMesh.new()
	places.transform_format = MultiMesh.TRANSFORM_3D
	places.use_custom_data = true
	places.mesh = mesh
	return places


static func _make_room(places: MultiMesh, count: int) -> void:
	if places.instance_count < count:
		places.instance_count = ceili(count / float(STEP)) * STEP
	places.visible_instance_count = count


static func _put(places: MultiMesh, i: int, at: Vector3, wide: float, told: Color) -> void:
	places.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), at))
	places.set_instance_custom_data(i, told)


## One mesh with every bit of a blast; the shader throws them.
static func _bits_of_a_blast() -> ArrayMesh:
	var rows := MeshRows.new()
	var corners: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
	var places := corners.map(func(c: Vector2) -> Vector3: return Vector3(c.x - 0.5, 0.5 - c.y, 0.0))
	var number := 0
	# Smoke and ink first, so the light is drawn over them.
	for kind: int in [2, 3, 0, 1]:
		for i in BITS[kind]:
			number += 1
			rows.quad(places, corners, Vector2(number, kind))
	return rows.done()


class Blast:
	var at := Vector3.ZERO
	var reach := 1.0
	var own := 0.0
	var age := 0.0
