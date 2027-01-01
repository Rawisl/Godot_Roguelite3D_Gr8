class_name ThunderHole
extends SwordFxPart
## The hole a dragon of the lightning greatsword's last blow (ThunderDragon) leaves where it went into the ground, with cracks
## round it that glow for a moment. One quad, one draw call, and none once it is gone.

const GROUND_LIFT := 0.06

## Seconds until it is gone.
@export var life := 3.4
## Metres the longest crack reaches.
@export var reach := 3.5

var _age := -1.0

@onready var _ground := $Ground as MeshInstance3D


func _ready() -> void:
	super()
	top_level = true
	var flat := MeshRows.new()
	var corners: Array[Vector3] = [Vector3(-reach, GROUND_LIFT, -reach), Vector3(reach, GROUND_LIFT, -reach), Vector3(-reach, GROUND_LIFT, reach), Vector3(reach, GROUND_LIFT, reach)]
	flat.quad(corners, [Vector2(-reach, -reach), Vector2(reach, -reach), Vector2(-reach, reach), Vector2(reach, reach)], Vector2.ZERO)
	_ground.mesh = flat.done()
	ShaderParams.set_param(_ground, &"crack_size", reach)
	ShaderParams.set_param(_ground, &"life", life)
	hide()


func is_open() -> bool:
	return _age >= 0.0


## Breaks open at a place on the ground.
func open(at: Vector3) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at)
	_age = 0.0
	ShaderParams.set_param(_ground, &"seed", randf())
	ShaderParams.set_param(_ground, &"age", _age)
	show()


func _process(delta: float) -> void:
	if _age < 0.0:
		return
	super(delta)
	_age += delta
	if _age >= life:
		_age = -1.0
		hide()
		return
	ShaderParams.set_param(_ground, &"age", _age)
