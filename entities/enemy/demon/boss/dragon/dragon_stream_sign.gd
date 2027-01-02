class_name DragonStreamSign
extends MeshInstance3D
## The red strip under a breath that turns with the head (DragonBoss.follow_breath): the same red as every mark on the ground,
## but it moves, and lies faint under the breath that shows the rest. lay() puts it where the breath hurts now.

const LOOK := preload("res://art/materials/dragon_stream_sign.tres")
const LIFT := 0.05
const MARGIN := 0.3
## The shape of a strip in the shader of the marks.
const BOX := 2

var _room := 0.0


func lay(line: DemonArea) -> void:
	# The first call makes it there, the later ones turn it.
	if mesh == null:
		CoopMode.repeat(self, &"lay", [line])
		name = "StreamSign"
		mesh = PlaneMesh.new()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		material_override = LOOK
		ShaderParams.set_param(self, &"shape", BOX)
		ShaderParams.set_param(self, &"box_width", line.width)
		ShaderParams.set_param(self, &"progress", 1.0)
	else:
		CoopMode.refine(self, &"lay", [line])
	if line.reach > _room:
		_room = line.reach
		(mesh as PlaneMesh).size = Vector2.ONE * 2.0 * (_room + MARGIN)
	ShaderParams.set_param(self, &"radius", line.reach)
	global_position = Vector3(line.origin.x, LIFT, line.origin.z)
	rotation.y = atan2(line.way.x, line.way.z)
