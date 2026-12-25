extends MeshInstance3D
## A dragon's breath: one sheet of fire from its mouth down over the ground of the blow, a strip or a cone. It runs out,
## pours for a while and lets go of the mouth. It follows the mouth, not the ground: that stays where the blow fell.
## Only a picture; no particles. Runs on arena time. Add it to the tree first, then pour().

const LOOK := preload("res://art/materials/demon_breath.tres")
const STEPS_ALONG := 20
const STEPS_ACROSS := 8

## Game seconds it takes to the far end, and to let go of the mouth.
@export var run_time: float = 0.12
@export var gone_time: float = 0.3
@export var flow_speed: float = 16.0

var _mouth: Node3D
var _offset := Vector3.ZERO
var _seconds := 0.4
var _age := 0.0


## From offset in mouth's own space, for seconds. throat is half its width at the mouth, in metres; fill below 1 keeps it
## that much narrower than the ground, so the edges between two of them stay clear.
func pour(mouth: Node3D, offset: Vector3, area: DemonArea, look: DemonFxLook, seconds: float, throat: float = 0.35,
		fill: float = 1.0) -> void:
	_mouth = mouth
	_offset = offset
	_seconds = maxf(seconds, run_time)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	sheet.subdivide_width = STEPS_ACROSS
	sheet.subdivide_depth = STEPS_ALONG
	mesh = sheet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	# The shader lays the sheet out: the box of the mesh says nothing about where it is.
	extra_cull_margin = area.reach + 10.0
	global_position = area.origin
	rotation.y = atan2(area.way.x, area.way.z)
	look.paint(self)
	var arc := deg_to_rad(area.arc_deg) * 0.5 * fill if area.shape == DemonArea.Shape.CONE else 0.0
	ShaderParams.set_param(self, &"half_arc", arc)
	ShaderParams.set_param(self, &"half_width", area.width * 0.5 * fill)
	ShaderParams.set_param(self, &"reach", area.reach)
	ShaderParams.set_param(self, &"throat", throat)
	_show()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds + gone_time:
		queue_free()
		return
	_show()


func _show() -> void:
	if is_instance_valid(_mouth) and _mouth.is_inside_tree():
		ShaderParams.set_param(self, &"mouth", to_local(_mouth.global_transform * _offset))
	ShaderParams.set_param(self, &"flow", _age * flow_speed)
	ShaderParams.set_param(self, &"share", minf(_age / run_time, 1.0))
	ShaderParams.set_param(self, &"gone", clampf((_age - _seconds) / gone_time, 0.0, 1.0))
