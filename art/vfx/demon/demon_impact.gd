class_name DemonImpact
extends MeshInstance3D
## Where a demon's blow lands: one flat mesh over the ground of the blow with a flash at the point of contact, a shock
## ring that runs out to the edge and stops there, and cracks that fade. A little dust goes with it.
## Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/demon_impact.tres")
const LIFT := 0.07
const MARGIN := 0.4
## Higher than this a blow is on top of something.
const RAISED := 0.3

## Game seconds the ring takes to the edge, and the cracks to fade.
@export var wave_time: float = 0.28
@export var crack_time: float = 1.1

var _age := 0.0


## strength scales the flash and the dust: about 0.5 for a light blow, 1 for a plain one, 1.6 for the heaviest.
static func play(parent: Node, area: DemonArea, look: DemonFxLook, strength: float = 1.0) -> DemonImpact:
	CoopMode.echo(&"demon_impact", &"play", [parent, area, look, strength])
	var impact := DemonImpact.new()
	impact.name = "Impact"
	parent.add_child(impact)
	impact._lay(area, look, strength)
	DemonDust.puff(parent, area, look, strength)
	return impact


func _lay(area: DemonArea, look: DemonFxLook, strength: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (maxf(area.reach, area.width * 0.5) + MARGIN)
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	# On the ground its height is the ground's, whatever the feet of the one who struck say.
	var height := area.origin.y if area.origin.y > RAISED else 0.0
	global_position = Vector3(area.origin.x, height + LIFT, area.origin.z)
	rotation.y = atan2(area.way.x, area.way.z)
	look.paint(self)
	ShaderParams.set_param(self, &"shape", _shape_of(area))
	ShaderParams.set_param(self, &"reach", area.reach)
	ShaderParams.set_param(self, &"half_arc", deg_to_rad(area.arc_deg) * 0.5)
	ShaderParams.set_param(self, &"box_width", area.width)
	ShaderParams.set_param(self, &"seed", randf() * 50.0)
	ShaderParams.set_param(self, &"strength", _calm(strength))
	_show()


static func _shape_of(area: DemonArea) -> int:
	match area.shape:
		DemonArea.Shape.CONE:
			return 1
		DemonArea.Shape.LINE:
			return 2
	return 0


## Reduce flashing keeps the ring and the cracks and dims the flash.
static func _calm(strength: float) -> float:
	return strength * 0.4 if GameState.get_setting(&"reduce_flash", false) == true else strength


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= maxf(wave_time, crack_time):
		queue_free()
		return
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"wave", minf(_age / wave_time, 1.0))
	ShaderParams.set_param(self, &"fade", 1.0 - minf(_age / crack_time, 1.0))
