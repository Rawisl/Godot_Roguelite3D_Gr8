class_name ThunderColumn
extends SwordFxPart
## One column of lightning the lightning sword's dragon calls down (ThunderBolts): a white beam strikes and breaks
## up into strands, its foot opens into pointed rays, a wave of crooked lines runs out over the ground as far as it
## hurts, and a black cracked mark stays for a moment.
## "Reduce flashing" makes it a dim one that holds still and leaves out the sparks.

@export var height := 10.0
@export var half_width := 0.95
## Seconds until the mark on the ground is gone.
@export var life := 1.7
## Half the size of the mark's quad.
@export var mark_quad := 1.4
## How bright it is with "Reduce flashing" on.
@export var calm_brightness := 0.5

## Seconds it takes down to the ground (see thunder_sword_column.gdshader): its foot opens then.
const FALL_TIME := 0.03

var _age := -1.0
var _built_for := -1.0

@onready var _beam := $Beam as MeshInstance3D
@onready var _ground := $Ground as MeshInstance3D
@onready var _bits := $Bits as GPUParticles3D


func _ready() -> void:
	super()
	top_level = true
	var row := MeshRows.new()
	row.quad([Vector3(-half_width, 0, 0), Vector3(half_width, 0, 0), Vector3(-half_width, height, 0), Vector3(half_width, height, 0)],
			[Vector2(-1, 0), Vector2(1, 0), Vector2(-1, height), Vector2(1, height)], Vector2.ZERO)
	_beam.mesh = row.done()
	ShaderParams.set_param(_beam, &"half_width", half_width)
	ShaderParams.set_param(_beam, &"height", height)
	ShaderParams.set_param(_ground, &"mark_size", mark_quad * 0.77)
	ShaderParams.set_param(_ground, &"scorch_time", life - FALL_TIME)
	hide()


func is_playing() -> bool:
	return _age >= 0.0


## Strikes a place on the ground; the wave runs out radius metres.
func strike(at: Vector3, radius: float) -> void:
	if radius != _built_for:
		_built_for = radius
		_ground.mesh = ThunderStrike.ground_pieces(radius, mark_quad, FALL_TIME)
		ShaderParams.set_param(_ground, &"wave_size", radius)
	global_transform = Transform3D(Basis.IDENTITY, at)
	_age = 0.0
	var calm: bool = GameState.get_setting(&"reduce_flash", false) == true
	var own := randf()
	for mesh: MeshInstance3D in [_beam, _ground]:
		ShaderParams.set_param(mesh, &"seed", own)
		ShaderParams.set_param(mesh, &"brightness", calm_brightness if calm else 1.05)
		ShaderParams.set_param(mesh, &"jumps", 0.0 if calm else 22.0)
	show()
	if not calm:
		_burst(_bits)
	_show_age()


func _process(delta: float) -> void:
	if _age < 0.0:
		return
	super(delta)
	_age += delta
	if _age >= life:
		_age = -1.0
		hide()
		return
	_show_age()


func _show_age() -> void:
	ShaderParams.set_param(_beam, &"age", _age)
	ShaderParams.set_param(_ground, &"age", _age)
