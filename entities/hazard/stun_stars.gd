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

var _stars: Array[MeshInstance3D] = []
var _time := 0.0


## The star mesh with its material, also handed to the shader warm-up.
static func star_mesh() -> PrismMesh:
	return _star_mesh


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


func _ready() -> void:
	for i in STAR_COUNT:
		var star := MeshInstance3D.new()
		star.mesh = _star_mesh
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(star)
		_stars.append(star)
	_place(0.0)


func _process(delta: float) -> void:
	_time += delta
	_place(_time)


func _place(t: float) -> void:
	for i in _stars.size():
		var angle := t * SPIN_SPEED + TAU * float(i) / float(_stars.size())
		var star := _stars[i]
		star.position = Vector3(cos(angle) * RING_RADIUS, sin(t * 4.0 + i) * BOB_HEIGHT, sin(angle) * RING_RADIUS)
		star.rotation = Vector3(0.0, -angle, t * 6.0)
