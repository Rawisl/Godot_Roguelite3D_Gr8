class_name UmbraSlash
extends MeshInstance3D
## The stroke of the dragon's jaw or claws: a crescent of torn threads swept round a point, smoke coming off it as it goes out.
## Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/umbra_slash.tres")

var _swing := 0.12
var _fade := 0.3
var _age := 0.0


## Swept round middle over way, arc_deg wide, from the left to the right or back with a negative arc. lean turns its plane
## round way.
static func sweep(parent: Node, middle: Vector3, way: Vector3, radius: float, arc_deg: float, look: DemonFxLook, band: float = 1.4,
		thick: float = 0.3, lean: float = 0.0, swing: float = 0.12, fade: float = 0.3) -> UmbraSlash:
	CoopMode.echo(&"umbra_slash", &"sweep", [parent, middle, way, radius, arc_deg, look, band, thick, lean, swing, fade])
	var slash := UmbraSlash.new()
	slash.name = "Slash"
	slash.mesh = AbyssShapes.crescent(radius, absf(arc_deg), minf(band, radius * 0.72), thick, 0.6, 0.0)
	slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slash.material_override = LOOK
	slash._swing = maxf(swing, 0.02)
	slash._fade = maxf(fade, 0.05)
	parent.add_child(slash)
	slash.global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.BACK, deg_to_rad(lean)), middle)
	look.paint(slash)
	ShaderParams.set_param(slash, &"side", signf(arc_deg))
	ShaderParams.set_param(slash, &"seed", randf() * 9.0)
	slash._show()
	return slash


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _swing + _fade:
		queue_free()
		return
	_show()


func _show() -> void:
	var share := clampf(_age / _swing, 0.0, 1.0)
	ShaderParams.set_param(self, &"share", 1.0 - (1.0 - share) * (1.0 - share))
	ShaderParams.set_param(self, &"fade", 1.0 - clampf((_age - _swing) / _fade, 0.0, 1.0))
