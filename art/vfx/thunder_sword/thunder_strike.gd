class_name ThunderStrike
extends SwordSlam
## The lightning of the lightning sword's last blow going into the ground where the blade comes down: it bursts open
## into pointed rays, a wave of crooked lines runs outward over the ground, and a black cracked mark stays for a
## while. The dragon that leaves with it is ThunderDragon.

## Seconds until the mark on the ground is gone.
@export var life := 2.6
## Half the size of the mark's quad, and metres the wave runs.
@export var mark_quad := 2.2
@export var wave := 4.2

const GROUND_LIFT := 0.05

var _age := -1.0
var _rate := 1.0

@onready var _ground := $Ground as MeshInstance3D
@onready var _bits := $Bits as GPUParticles3D
@onready var _haze := $Haze as GPUParticles3D


func _ready() -> void:
	super()
	top_level = true
	_ground.mesh = ground_pieces(wave, mark_quad)
	ShaderParams.set_param(_ground, &"mark_size", mark_quad * 0.77)
	ShaderParams.set_param(_ground, &"wave_size", wave - 0.2)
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
	show()
	_burst(_bits)
	_burst(_haze)
	ShaderParams.set_param(_ground, &"age", _age)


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


## The wave, and over it the mark with its rays, both starting after so many seconds (see thunder_sword_ground.gdshader).
static func ground_pieces(wave_size: float, mark_size: float, delay := 0.0) -> ArrayMesh:
	var flat := MeshRows.new()
	for is_wave: bool in [true, false]:
		var size := wave_size if is_wave else mark_size
		var corners: Array[Vector2] = [Vector2(-size, -size), Vector2(size, -size), Vector2(-size, size), Vector2(size, size)]
		flat.quad(corners.map(func(c: Vector2) -> Vector3: return Vector3(c.x, GROUND_LIFT if is_wave else GROUND_LIFT + 0.01, c.y)),
				corners, Vector2(delay, -1.0 if is_wave else 0.37))
	return flat.done()
