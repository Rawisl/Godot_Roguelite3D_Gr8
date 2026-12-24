class_name ThunderStrike
extends SwordSlam
## The lightning the last blow of the lightning sword calls down: big columns strike at the places ThunderBolts
## chose round the commander, nearly at once, their feet open into pointed rays, a wave of crooked lines runs
## outward over the ground, and black cracked marks stay for a while. All of it stays where it struck.

## Columns and metres from the commander to each of them where nobody says where they strike.
@export var columns := 8
@export var radius := 3.9
@export var column_height := 10.0
@export var half_width := 0.95
## Seconds between the first column and the last.
@export var delays := 0.06
## Seconds until the last mark on the ground is gone.
@export var life := 2.6
## Half the size of a mark's quad, and metres the wave runs past the columns.
@export var mark_quad := 1.4
@export var wave_past := 1.9

const GROUND_LIFT := 0.05
## Seconds a column takes down to the ground (see thunder_sword_column.gdshader): its foot opens then.
const FALL_TIME := 0.03

var _age := -1.0
var _rate := 1.0

@onready var _bolts := $Columns as MeshInstance3D
@onready var _ground := $Ground as MeshInstance3D
@onready var _bits := $Bits as GPUParticles3D
@onready var _haze := $Haze as GPUParticles3D


func _ready() -> void:
	super()
	top_level = true
	ShaderParams.set_param(_bolts, &"half_width", half_width)
	ShaderParams.set_param(_bolts, &"height", column_height)
	hide()


func is_playing() -> bool:
	return _age >= 0.0


func launch(from: Vector3, way: Vector3, _distance: float, rate: float) -> void:
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	if flat.is_zero_approx():
		return
	global_transform = Transform3D(Basis(Vector3.UP.cross(flat), Vector3.UP, flat), standing(from, flat))
	_build()
	_age = 0.0
	_rate = maxf(rate, 0.1)
	ShaderParams.set_param(_ground, &"seed", randf())
	show()
	_burst(_bits)
	_burst(_haze)
	_show_age()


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
	_show_age()


func _show_age() -> void:
	ShaderParams.set_param(_bolts, &"age", _age)
	ShaderParams.set_param(_ground, &"age", _age)


## The feet of the columns in the node's own axes: places, else an even ring with the first straight ahead.
func feet() -> PackedVector3Array:
	var spots := PackedVector3Array()
	if places.is_empty():
		for i in columns:
			spots.append(Vector3.BACK.rotated(Vector3.UP, TAU * i / columns) * radius)
	for place in places:
		var spot := global_transform.affine_inverse() * place
		spots.append(Vector3(spot.x, 0.0, spot.z))
	return spots


func _build() -> void:
	var spots := feet()
	var out := 0.0
	for spot in spots:
		out += spot.length() / spots.size()
	var wave := out + wave_past
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	var flat := MeshRows.new()
	flat.quad(corners.map(func(c: Vector2) -> Vector3: return Vector3(c.x * wave, GROUND_LIFT, c.y * wave)),
			corners.map(func(c: Vector2) -> Vector2: return c * wave), Vector2(delays * 0.5, -1.0))
	var tall := SurfaceTool.new()
	tall.begin(Mesh.PRIMITIVE_TRIANGLES)
	tall.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	for foot in spots:
		var own := Vector2(randf() * delays, randf())
		flat.quad(corners.map(func(c: Vector2) -> Vector3: return foot + Vector3(c.x * mark_quad, GROUND_LIFT + 0.01, c.y * mark_quad)),
				corners.map(func(c: Vector2) -> Vector2: return c * mark_quad), own + Vector2(FALL_TIME, 0.0))
		for corner: int in [0, 1, 2, 2, 1, 3]:
			var uv := Vector2(corners[corner].x, column_height if corners[corner].y > 0.0 else 0.0)
			tall.set_uv(uv)
			tall.set_uv2(own)
			tall.set_custom(0, Color(foot.x, foot.y, foot.z))
			tall.add_vertex(foot + Vector3(uv.x * half_width, uv.y, 0.0))
	_ground.mesh = flat.done()
	_bolts.mesh = tall.commit()
	ShaderParams.set_param(_ground, &"wave_size", wave - 0.2)
	for emitter: GPUParticles3D in [_bits, _haze]:
		_set_motion(emitter, &"ring", out)
