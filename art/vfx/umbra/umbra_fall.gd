class_name UmbraFall
extends MeshInstance3D
## A breath of shadow poured straight down out of a mouth in the air: one column, and dark ground that spreads from its foot
## to the edge of the circle it hurts in. Goes on until stop(). Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/shadow_dragon_fall.tres")
const GROUND := preload("res://art/materials/shadow_dragon_night.tres")
const LIFT := 0.07
const FADE_TIME := 0.45

## Seconds it takes to the ground, and from there to the edge of the circle.
@export var fall_time: float = 0.14
@export var spread_time: float = 0.35
@export var flow_speed: float = 14.0

var _mouth: Node3D
var _foot := Vector3.ZERO
var _reach := 7.0
var _room := 1.0
var _ground := MeshInstance3D.new()
var _age := 0.0
## Counts up from the moment it ends, below 0 before.
var _ending := -1.0


static func pour(parent: Node, mouth: Node3D, area: DemonArea, look: DemonFxLook) -> UmbraFall:
	CoopMode.echo(&"umbra_fall", &"pour", [parent, mouth, area, look])
	var fall := UmbraFall.new()
	fall.name = "Fall"
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 18
	tube.rings = 14
	tube.cap_top = false
	tube.cap_bottom = false
	fall.mesh = tube
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.material_override = LOOK
	# The shader lays the tube out: its own box says nothing about where it is.
	fall.extra_cull_margin = 20.0
	fall._mouth = mouth
	fall._foot = Vector3(area.origin.x, 0.0, area.origin.z)
	fall._reach = area.reach
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	fall._ground.mesh = plane
	fall._ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall._ground.material_override = GROUND
	fall.add_child(fall._ground)
	parent.add_child(fall)
	fall.global_position = fall._foot
	fall._ground.position.y = LIFT
	var room: Variant = ShaderParams.get_param(fall._ground, &"room")
	fall._room = room if room != null else 1.0
	look.paint(fall)
	fall._show()
	CoopMode.track(fall)
	return fall


func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	if _ending < 0.0:
		_ending = 0.0


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _ending >= 0.0:
		_ending += delta
		if _ending >= FADE_TIME:
			queue_free()
			return
	_show()


func _show() -> void:
	if is_instance_valid(_mouth) and _mouth.is_inside_tree():
		ShaderParams.set_param(self, &"top", _mouth.global_position)
	var left := 1.0 - clampf(_ending / FADE_TIME, 0.0, 1.0)
	ShaderParams.set_param(self, &"foot", _foot + Vector3.UP * LIFT)
	ShaderParams.set_param(self, &"front", minf(_age / fall_time, 1.0))
	ShaderParams.set_param(self, &"flow", _age * flow_speed)
	ShaderParams.set_param(self, &"fade", left)
	var spread := clampf((_age - fall_time) / spread_time, 0.02, 1.0)
	var wide := _reach * 2.0 * _room * (1.0 - (1.0 - spread) * (1.0 - spread))
	_ground.scale = Vector3(wide, 1.0, wide)
	ShaderParams.set_param(_ground, &"fade", left)
