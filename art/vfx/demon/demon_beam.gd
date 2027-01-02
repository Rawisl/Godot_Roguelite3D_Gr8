class_name DemonBeam
extends MeshInstance3D
## A thread between two things: blood, drained life, space pulled tight. One flat ribbon turned to the camera, with the
## light on it running from `from` to `to`. Follows both ends, stays where an end was once that is gone, and breaks off
## by itself. Only a picture.

const LOOK := preload("res://art/materials/demon_beam.tres")
const SOFT := preload("res://art/materials/abyss_soft_beam.tres")
const FADE_TIME := 0.2

@export var width: float = 0.34
## Metres a second the light runs.
@export var flow_speed: float = 6.0

var _from: Node3D
var _to: Node3D
var _from_lift := Vector3.UP
var _to_lift := Vector3.UP
var _start := Vector3.ZERO
var _end := Vector3.ZERO
var _left := 1.0
var _flow := 0.0


## Runs for seconds; retie() or snap_off() changes that.
static func link(parent: Node, from: Node3D, to: Node3D, look: DemonFxLook, seconds: float, thickness: float = 0.34) -> DemonBeam:
	CoopMode.echo(&"demon_beam", &"link", [parent, from, to, look, seconds, thickness])
	var beam := DemonBeam.new()
	beam.name = "Beam"
	beam.width = thickness
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.subdivide_width = 12
	beam.mesh = quad
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.material_override = SOFT if look.soft else LOOK
	# The shader lays the ribbon out: the box of the quad says nothing about where it is.
	beam.extra_cull_margin = 40.0
	parent.add_child(beam)
	look.paint(beam)
	beam._left = seconds
	beam._from = from
	beam._to = to
	beam._show()
	CoopMode.track(beam)
	return beam


## Winds it out of three strands instead of one ribbon, or out of whatever strands are given. Before the first set_lifts()
## call or after, it makes no odds.
func wind(material: Material, look: DemonFxLook, strands: Mesh = null) -> DemonBeam:
	CoopMode.refine(self, &"wind", [material, look, strands])
	mesh = strands if strands != null else AbyssShapes.strands()
	material_override = material
	look.paint(self)
	_show()
	return self


## Heights over the two ends' own positions, 1 m each unless said.
func set_lifts(from_lift: Vector3, to_lift: Vector3) -> void:
	CoopMode.refine(self, &"set_lifts", [from_lift, to_lift])
	_from_lift = from_lift
	_to_lift = to_lift
	_show()


## Takes a new far end and runs on for seconds.
func retie(to: Node3D, seconds: float) -> void:
	CoopMode.refine(self, &"retie", [to, seconds])
	_to = to
	_left = seconds


func snap_off() -> void:
	CoopMode.refine(self, &"snap_off", [])
	_left = minf(_left, FADE_TIME)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	_flow += delta * flow_speed
	if _left <= 0.0:
		queue_free()
		return
	_show()


func _show() -> void:
	if is_instance_valid(_from) and _from.is_inside_tree():
		_start = _from.global_position + _from_lift
	if is_instance_valid(_to) and _to.is_inside_tree():
		_end = _to.global_position + _to_lift
	global_position = (_start + _end) * 0.5
	ShaderParams.set_param(self, &"start", _start)
	ShaderParams.set_param(self, &"end", _end)
	ShaderParams.set_param(self, &"width", width * clampf(_left / FADE_TIME, 0.0, 1.0))
	ShaderParams.set_param(self, &"flow", _flow)
