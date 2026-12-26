class_name FireIgnite
extends SwordFxPart
## The sword catches fire as it is taken in hand: a flash at the blade, a small ring of fire that opens and
## breaks, and lumps of coal and sparks falling away.

@export var radius := 0.85
@export var open_time := 0.16
@export var life := 0.55
@export var star_time := 0.2
@export var star_size := 1.9

## The open ring's part of its quad; the rest is room for the glow of its rim.
const RIM_SHARE := 0.78

var _age := -1.0
var _blade: SwordBlade

@onready var _ring := $Ring as MeshInstance3D
@onready var _star := $Star as MeshInstance3D
@onready var _coals := $Coals as GPUParticles3D


func _ready() -> void:
	super()
	top_level = true
	ShaderParams.set_param(_ring, &"faces_camera", true)
	ShaderParams.set_param(_ring, &"rim_width", 0.09)
	ShaderParams.set_param(_ring, &"ragged", 0.2)
	ShaderParams.set_param(_star, &"kind_of_mesh", 4.0)
	ShaderParams.set_param(_star, &"base_size", star_size * 0.5)
	hide()


func is_playing() -> bool:
	return _age >= 0.0


func play(blade: SwordBlade) -> void:
	_blade = blade
	_age = 0.0
	global_position = blade.middle()
	ShaderParams.set_param(_ring, &"seed", randf())
	blade.flare()
	show()
	_burst(_coals)
	_show_age()


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta
	if _age >= life:
		_age = -1.0
		hide()
		return
	if is_instance_valid(_blade) and _blade.is_inside_tree():
		_ring.global_position = _blade.middle()
		_star.global_position = _blade.middle()
	_show_age()


func _show_age() -> void:
	var opened := 1.0 - pow(1.0 - clampf(_age / open_time, 0.0, 1.0), 2.0)
	_ring.scale = Vector3.ONE * radius / RIM_SHARE
	ShaderParams.set_param(_ring, &"open", lerpf(0.2, 1.0, opened) * RIM_SHARE)
	ShaderParams.set_param(_ring, &"age", clampf(_age / life, 0.0, 1.0))
	_star.visible = _age < star_time
	ShaderParams.set_param(_star, &"mesh_age", clampf(_age / star_time, 0.0, 1.0))
