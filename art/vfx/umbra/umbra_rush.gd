class_name UmbraRush
extends MeshInstance3D
## What a body of shadow leaves in the air as it rushes by: ribbons that wave behind it, light in the middle and black outside,
## drawn thin as they go out. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/shadow_dragon_rush.tres")
const RIBBONS := 6

var _run := 0.4
var _fade := 0.5
var _age := 0.0


## From a point along way for length metres, run through in seconds.
static func run(parent: Node, from: Vector3, way: Vector3, length: float, width: float, look: DemonFxLook, seconds: float, linger: float = 0.5) -> UmbraRush:
	CoopMode.echo(&"umbra_rush", &"run", [parent, from, way, length, width, look, seconds, linger])
	var rush := UmbraRush.new()
	rush.name = "Rush"
	rush.mesh = UmbraShapes.ribbons(RIBBONS)
	rush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rush.material_override = LOOK
	rush.custom_aabb = AABB(Vector3(-width, -2.0, -1.0), Vector3(width * 2.0, 6.0, length + 2.0))
	rush._run = maxf(seconds, 0.02)
	rush._fade = maxf(linger, 0.05)
	parent.add_child(rush)
	rush.global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), from)
	look.paint(rush)
	ShaderParams.set_param(rush, &"length", length)
	ShaderParams.set_param(rush, &"width", width)
	rush._show()
	return rush


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _run + _fade:
		queue_free()
		return
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"share", minf(_age / _run, 1.0))
	ShaderParams.set_param(self, &"fade", 1.0 - clampf((_age - _run) / _fade, 0.0, 1.0))
	ShaderParams.set_param(self, &"clock", _age)
