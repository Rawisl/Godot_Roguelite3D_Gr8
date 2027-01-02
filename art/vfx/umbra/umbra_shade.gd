class_name UmbraShade
extends MeshInstance3D
## The shade of a dragon's head and neck that slips over the ground ahead of it, to say which way it will come. Only a
## picture. Runs on arena time.

const LOOK := preload("res://art/materials/shadow_dragon_shade.tres")
const LIFT := 0.08

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _seconds := 1.0
var _age := 0.0


static func slip(parent: Node, from: Vector3, to: Vector3, seconds: float, size: float = 1.0) -> UmbraShade:
	CoopMode.echo(&"umbra_shade", &"slip", [parent, from, to, seconds, size])
	var shade := UmbraShade.new()
	shade.name = "Shade"
	shade.mesh = UmbraShapes.shade()
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.material_override = LOOK
	shade._from = Vector3(from.x, LIFT, from.z)
	shade._to = Vector3(to.x, LIFT, to.z)
	shade._seconds = maxf(seconds, 0.05)
	parent.add_child(shade)
	var way := to - from
	shade.rotation.y = atan2(way.x, way.z)
	shade.scale = Vector3(size, 1.0, size)
	shade._show()
	CoopMode.track(shade)
	return shade


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	_show()


func _show() -> void:
	var share := _age / _seconds
	global_position = _from.lerp(_to, share * share * (3.0 - 2.0 * share))
	ShaderParams.set_param(self, &"fade", minf(smoothstep(0.0, 0.2, share), 1.0 - smoothstep(0.85, 1.0, share)))
	ShaderParams.set_param(self, &"clock", _age)
