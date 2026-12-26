class_name ChainLightningLook
extends Node3D
## Draws the chains of lightning that leap from enemy to enemy (WeaponFxManager): a bolt for each leap and a star at
## each enemy struck. All bolts are one MultiMesh and all stars another, so ten chains cost no more draw calls than
## one, and none while there is none.

const STAR_MATERIAL := preload("res://art/materials/thunder_sword_bit.tres")
const BOLT_MATERIAL := preload("res://art/materials/thunder_sword_chain.tres")
## The most bolts, or stars, at once; one more takes the place of the oldest.
const MOST := 24
## Which of thunder_sword_bit.gdshader's shapes a star is.
const STAR_KIND := 5.0

@export var bolt_time := 0.3
@export var star_time := 0.22

## Under "Reduce flashing": one steady dim line for each leap, no stars.
var calm := false
var bolts: Array[Bolt] = []
var stars: Array[Star] = []

var _clock := 0.0
var _bolt_many: MultiMeshInstance3D
var _star_many: MultiMeshInstance3D


class Bolt:
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var age := 0.0


class Star:
	var at := Vector3.ZERO
	## Metres across.
	var size := 1.0
	var turn := 0.0
	var age := 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var band := MeshRows.new()
	band.quad([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3.ONE], [Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1)], Vector2.ZERO)
	_bolt_many = _many("Bolts", band.done(), BOLT_MATERIAL)
	_star_many = _many("Stars", QuadMesh.new(), STAR_MATERIAL)
	ShaderParams.set_param(_bolt_many, &"way", Vector3.ZERO)
	ShaderParams.set_param(_star_many, &"base_size", 0.5)


func _many(part_name: String, mesh: Mesh, material: Material) -> MultiMeshInstance3D:
	var part := MultiMeshInstance3D.new()
	part.name = part_name
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.material_override = material
	part.multimesh = MultiMesh.new()
	part.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	part.multimesh.use_custom_data = true
	part.multimesh.mesh = mesh
	part.multimesh.instance_count = MOST
	part.multimesh.visible_instance_count = 0
	part.visible = false
	add_child(part)
	return part


func add_bolt(from: Vector3, to: Vector3) -> void:
	var bolt := Bolt.new()
	bolt.from = from
	bolt.to = to
	if bolts.size() >= MOST:
		bolts.pop_front()
	bolts.append(bolt)


## A star of lightning at a struck unit's body, size metres across.
func add_star(at: Vector3, size: float, turn: float) -> void:
	if calm:
		return
	var star := Star.new()
	star.at = at
	star.size = size
	star.turn = turn
	if stars.size() >= MOST:
		stars.pop_front()
	stars.append(star)


## delta is game time.
func tick(delta: float) -> void:
	_clock += delta
	for bolt in bolts:
		bolt.age += delta
	for star in stars:
		star.age += delta
	bolts = bolts.filter(func(bolt: Bolt) -> bool: return bolt.age < bolt_time)
	stars = stars.filter(func(star: Star) -> bool: return star.age < star_time)
	_show_bolts()
	_show_stars()


func _show_bolts() -> void:
	_bolt_many.visible = not bolts.is_empty()
	_bolt_many.multimesh.visible_instance_count = bolts.size()
	if bolts.is_empty():
		return
	var box := AABB(bolts[0].from, Vector3.ZERO)
	for i in bolts.size():
		var bolt := bolts[i]
		var way := bolt.to - bolt.from
		_bolt_many.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, bolt.from))
		_bolt_many.multimesh.set_instance_custom_data(i, Color(way.x, way.y, way.z, bolt.age / bolt_time))
		box = box.expand(bolt.from).expand(bolt.to)
	# The shader lays each quad along its way, far from the mesh's own box.
	_bolt_many.custom_aabb = box.grow(1.0)
	ShaderParams.set_param(_bolt_many, &"calm", calm)
	ShaderParams.set_param(_bolt_many, &"clock", _clock)


func _show_stars() -> void:
	_star_many.visible = not stars.is_empty()
	_star_many.multimesh.visible_instance_count = stars.size()
	if stars.is_empty():
		return
	var box := AABB(stars[0].at, Vector3.ZERO)
	for i in stars.size():
		var star := stars[i]
		_star_many.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * star.size), star.at))
		_star_many.multimesh.set_instance_custom_data(i, Color(star.turn, star.age / star_time, 0.0, STAR_KIND))
		box = box.expand(star.at)
	_star_many.custom_aabb = box.grow(2.0)
	ShaderParams.set_param(_star_many, &"clock", _clock)
