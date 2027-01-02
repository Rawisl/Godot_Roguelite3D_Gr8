class_name DragonSear
extends MeshInstance3D
## The strip of ground the Black Dragon's breath is burning this very moment: just what it hurts, and it swings with the
## breath. A telegraph as much as a picture, so it is never left out.

const LOOK := preload("res://art/materials/black_dragon_ground.tres")
const LIFT := 0.07


static func lay(parent: Node, area: DemonArea) -> DragonSear:
	CoopMode.echo(&"dragon_sear", &"lay", [parent, area])
	var sear := DragonSear.new()
	sear.name = "Sear"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	sear.mesh = plane
	sear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sear.material_override = LOOK
	sear.add_to_group(DarkVeil.SHOWN_GROUP)
	parent.add_child(sear)
	sear.move_to(area)
	CoopMode.track(sear)
	return sear


func move_to(area: DemonArea) -> void:
	CoopMode.refine(self, &"move_to", [area])
	global_position = area.origin * Vector3(1.0, 0.0, 1.0) + area.way * area.reach * 0.5 + Vector3.UP * LIFT
	rotation.y = atan2(area.way.x, area.way.z)
	scale = Vector3(area.width, 1.0, area.reach)
	ShaderParams.set_param(self, &"strip", area.reach / maxf(area.width, 0.01))
