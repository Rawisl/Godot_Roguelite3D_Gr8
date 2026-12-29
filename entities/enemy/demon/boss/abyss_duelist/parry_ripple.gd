extends MeshInstance3D
## A ring that runs out from a point in the air, turned to the camera, with a short flash in its middle: steel caught on
## steel, a soul drawn in, something let out of a gate. One quad.

const LOOK := preload("res://art/materials/abyss_duelist_ripple.tres")
const SOFT := preload("res://art/materials/abyss_soft_ripple.tres")

## Game seconds it takes to its full size.
@export var run_time: float = 0.3

var _age := 0.0


## In the tree already. width is its full size in metres.
func play(at: Vector3, look: DemonFxLook, width: float) -> void:
	CoopMode.repeat(self, &"play", [at, look, width])
	name = "Ripple"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = SOFT if look.soft else LOOK
	global_position = at
	look.paint(self)
	ShaderParams.set_param(self, &"flash", 0.35 if GameState.get_setting(&"reduce_flash", false) == true else 1.0)
	ShaderParams.set_param(self, &"share", 0.0)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= run_time:
		queue_free()
		return
	ShaderParams.set_param(self, &"share", _age / run_time)
