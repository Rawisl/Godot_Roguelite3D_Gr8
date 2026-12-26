class_name StunStars
extends Node3D
## A ring of small yellow stars that spin over a stunned unit's head. Built in code; the owner
## places it and frees it when the stun ends.

const STAR_COUNT := 5
const RING_RADIUS := 0.75
const SPIN_SPEED := 3.5
const BOB_HEIGHT := 0.12
const STAR_SIZE := 0.28
const STAR_COLOR := Color("#ffd84a")

## One star mesh for every ring, made as the game loads: a material built in code only when a
## unit was stunned compiled its shader then, a freeze of a second or more on the web.
static var _star_mesh: PrismMesh = _make_star_mesh()

## All five in one draw call: a stunned crowd shows many rings at once.
var _ring := MultiMeshInstance3D.new()
var _time := 0.0


static func _make_star_mesh() -> PrismMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = STAR_COLOR
	material.emission_enabled = true
	material.emission = STAR_COLOR
	material.emission_energy_multiplier = 2.0
	var mesh := PrismMesh.new()
	mesh.size = Vector3.ONE * STAR_SIZE
	mesh.material = material
	return mesh


func _init() -> void:
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.mesh = _star_mesh
	stars.instance_count = STAR_COUNT
	_ring.multimesh = stars
	_ring.custom_aabb = AABB(-Vector3.ONE * (RING_RADIUS + STAR_SIZE), Vector3.ONE * (RING_RADIUS + STAR_SIZE) * 2.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


func _ready() -> void:
	_place(0.0)


func _process(delta: float) -> void:
	_time += delta
	_place(_time)


func _place(t: float) -> void:
	for i in STAR_COUNT:
		var angle := t * SPIN_SPEED + TAU * float(i) / float(STAR_COUNT)
		var at := Vector3(cos(angle) * RING_RADIUS, sin(t * 4.0 + i) * BOB_HEIGHT, sin(angle) * RING_RADIUS)
		_ring.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0.0, -angle, t * 6.0)), at))
