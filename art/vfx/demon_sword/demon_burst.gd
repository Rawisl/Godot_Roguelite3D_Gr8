class_name DemonCallBurst
extends SwordSlam
## Ma Kiếm coming down on the ground: a mint flash, glowing cracks that shrink back and go out, needles of light
## flying off and a broken ring of black smoke that runs outward (rampage_sword_ground.gdshader). The units the blow
## calls up are DemonHost's.

## Seconds until the cracks are gone.
@export var life := 1.3
## Metres the ring runs.
@export var radius := 4.2

const GROUND_LIFT := 0.06

var _age := -1.0
var _rate := 1.0

@onready var _ground := $Ground as MeshInstance3D
@onready var _bits := $Bits as GPUParticles3D
@onready var _haze := $Haze as GPUParticles3D


func _ready() -> void:
	super()
	top_level = true
	_ground.mesh = ground_quad(radius * 1.12)
	ShaderParams.set_param(_ground, &"radius", radius)
	hide()


func is_playing() -> bool:
	return _age >= 0.0


func launch(from: Vector3, way: Vector3, _distance: float, rate: float) -> void:
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	if flat.is_zero_approx():
		return
	var lands: Vector3 = SwordFx.DATA.get_meta(&"floor_point")
	global_transform = Transform3D(Basis(Vector3.UP.cross(flat), Vector3.UP, flat), standing(from, flat) + flat * lands.z)
	_age = 0.0
	_rate = maxf(rate, 0.1)
	ShaderParams.set_param(_ground, &"seed", randf())
	ShaderParams.set_param(_ground, &"age", 0.0)
	show()
	_burst(_bits)
	_burst(_haze)


func front() -> Vector3:
	return global_position


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta * _rate
	if _age >= life:
		_age = -1.0
		hide()
		return
	ShaderParams.set_param(_ground, &"age", _age)


## A flat square whose UV is metres from its middle, as rampage_sword_ground.gdshader reads it.
static func ground_quad(half: float) -> ArrayMesh:
	var flat := MeshRows.new()
	var corners: Array[Vector2] = [Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)]
	flat.quad(corners.map(func(c: Vector2) -> Vector3: return Vector3(c.x, GROUND_LIFT, c.y)), corners, Vector2.ZERO)
	return flat.done()
