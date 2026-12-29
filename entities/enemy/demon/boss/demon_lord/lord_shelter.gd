class_name LordShelter
extends MeshInstance3D
## The safe ground behind one pillar, shown while the Demon Lord winds up something a pillar stops. It follows the lord's
## place and goes with the pillar. Only a picture: StonePillars.between says who is safe.

const LOOK := preload("res://art/materials/demon_lord_shelter.tres")
const LENGTH := 6.0
const HEIGHT := 0.12
const FADE_TIME := 0.25

var _pillar: Node3D
var _from := Vector3.ZERO
var _left := 0.0
var _clock := 0.0


## In the tree already.
func show_behind(pillar: Node3D, from: Vector3, seconds: float) -> void:
	name = "Shelter"
	_pillar = pillar
	_from = from
	_left = seconds
	var wide := StonePillars.radius_of(pillar) * 2.0 * StonePillars.HIDES
	var plane := PlaneMesh.new()
	plane.size = Vector2(wide, LENGTH)
	mesh = plane
	material_override = LOOK
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(DarkVeil.SHOWN_GROUP)
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	ShaderParams.set_param(self, &"size", Vector2(wide, LENGTH))
	var way := ((pillar.global_position - from) * Vector3(1.0, 0.0, 1.0)).normalized()
	rotation = Vector3(0.0, atan2(way.x, way.z), 0.0)
	global_position = pillar.global_position * Vector3(1.0, 0.0, 1.0) + way * (StonePillars.radius_of(pillar) * 0.6 + LENGTH * 0.5) + Vector3.UP * HEIGHT
	_process(0.0)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_clock += delta
	_left -= delta
	if _left <= 0.0 or not is_instance_valid(_pillar):
		queue_free()
		return
	ShaderParams.set_param(self, &"clock", _clock)
	ShaderParams.set_param(self, &"fade", minf(_clock, _left) / FADE_TIME if minf(_clock, _left) < FADE_TIME else 1.0)
