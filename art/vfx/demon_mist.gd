extends MeshInstance3D
## A dragon's breath as mist: one sheet that pours out of its mouth, comes down on the strip the breath hits and rolls
## on to its end, dense in the middle and torn to smoke at the sides. Thins out by itself; stop() thins it at once.
## Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/demon_mist.tres")

## Game seconds it takes to the end of the strip, pours on, and thins out.
@export var run_time: float = 0.16
@export var pour_time: float = 0.34
@export var fade_time: float = 0.4
## Metres a second the mist rolls.
@export var flow_speed: float = 16.0
## How high the sheet arches and how dense it is, set before pour; below 0 keeps the material's own.
@export var vault: float = -1.0
@export var density: float = -1.0

var _mouth: Node3D
var _offset := Vector3.ZERO
var _age := 0.0


## Pours over a strip out of a mouth: a part of the model, and a point in that part's own space. Call it once it is in
## the tree.
func pour(mouth: Node3D, offset: Vector3, area: DemonArea, look: DemonFxLook) -> void:
	CoopMode.repeat(self, &"pour", [mouth, offset, area, look])
	_mouth = mouth
	_offset = offset
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	sheet.subdivide_width = 10
	sheet.subdivide_depth = 20
	mesh = sheet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	# The shader lays the sheet out: the box of the plane says nothing about where it is.
	extra_cull_margin = area.reach + 12.0
	global_position = Vector3(area.origin.x, 0.0, area.origin.z)
	rotation.y = atan2(area.way.x, area.way.z)
	look.paint(self)
	ShaderParams.set_param(self, &"reach", area.reach)
	ShaderParams.set_param(self, &"width", area.width)
	if vault >= 0.0:
		ShaderParams.set_param(self, &"vault", vault)
	if density >= 0.0:
		ShaderParams.set_param(self, &"density", density)
	_show()


## Turns to where the strip lies now; its end is drawn aside by bend metres. For a breath that sweeps.
func aim(area: DemonArea, bend: float = 0.0) -> void:
	CoopMode.refine(self, &"aim", [area, bend])
	global_position = Vector3(area.origin.x, 0.0, area.origin.z)
	rotation.y = atan2(area.way.x, area.way.z)
	ShaderParams.set_param(self, &"reach", area.reach)
	ShaderParams.set_param(self, &"bend", bend)


## Thins out from now on: the breath was cut short.
func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	# From its own clock on: what is there goes out, however long it was to pour.
	pour_time = minf(pour_time, maxf(_age - run_time, 0.0))


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= run_time + pour_time + fade_time:
		queue_free()
		return
	_show()


func _show() -> void:
	if is_instance_valid(_mouth) and _mouth.is_inside_tree():
		ShaderParams.set_param(self, &"mouth", to_local(_mouth.global_transform * _offset))
	ShaderParams.set_param(self, &"front", minf(_age / run_time, 1.0))
	ShaderParams.set_param(self, &"fade", 1.0 - clampf((_age - run_time - pour_time) / fade_time, 0.0, 1.0))
	ShaderParams.set_param(self, &"flow", _age * flow_speed)
