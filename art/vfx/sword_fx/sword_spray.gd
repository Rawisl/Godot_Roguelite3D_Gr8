class_name SwordSpray
extends SwordFxPart
## The bits an element's sword knocks off an enemy where it hits: they fly the way the blade goes, sideways from
## a level cut and up from a rising one. With a flash (Star) of the element's own shape over it.

@export var star_time := 0.14
@export var star_size := 1.3
## Metres a second the bits fly the way of the blade, and how much of it is turned upward when the blade comes
## down, so they do not fly into the ground.
@export var push := 7.0
@export_range(0.0, 1.0) var lift_when_down := 0.8

var _age := -1.0

@onready var _bits := $Bits as GPUParticles3D
@onready var _star := $Star as MeshInstance3D


func _ready() -> void:
	super()
	top_level = true
	ShaderParams.set_param(_star, &"kind_of_mesh", 5.0)
	ShaderParams.set_param(_star, &"base_size", star_size * 0.5)
	hide()


func is_playing() -> bool:
	return _age >= 0.0


func play(at: Vector3, way: Vector3) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at)
	_age = 0.0
	var flown := way.normalized()
	if flown.y < 0.0:
		flown.y = -flown.y * lift_when_down
	_set_motion(_bits, &"push", flown * push)
	ShaderParams.set_param(_star, &"mesh_age", 0.0)
	ShaderParams.set_param(_star, &"mesh_turn", randf())
	_star.show()
	show()
	_burst(_bits)


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta
	_star.visible = _age < star_time
	ShaderParams.set_param(_star, &"mesh_age", clampf(_age / star_time, 0.0, 1.0))
	if _age >= maxf(star_time, _bits.lifetime):
		_age = -1.0
		hide()
