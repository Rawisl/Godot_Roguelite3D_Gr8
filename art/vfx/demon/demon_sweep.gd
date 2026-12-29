class_name DemonSweep
extends MeshInstance3D
## The trail a claw, a tail or a blade leaves: an arc swept round the unit, or a straight cut ahead of it. The bright
## edge runs from one end to the other, then the trail thins out. One flat mesh.

const LOOK := preload("res://art/materials/demon_sweep.tres")

var _swing := 0.15
var _fade := 0.25
var _age := 0.0


## An arc of a circle round middle, height included. way is its centre line and arc_deg its whole width; it is swept from
## the left of way to the right, or the other way with a negative arc_deg. band is how deep it is, in from the radius.
static func arc(parent: Node, middle: Vector3, way: Vector3, radius: float, arc_deg: float, look: DemonFxLook,
		swing: float = 0.15, band: float = 0.9) -> DemonSweep:
	CoopMode.echo(&"demon_sweep", &"arc", [parent, middle, way, radius, arc_deg, look, swing, band])
	var sweep := _make(parent, middle, way, radius, look, swing)
	ShaderParams.set_param(sweep, &"straight", 0.0)
	ShaderParams.set_param(sweep, &"half_arc", deg_to_rad(absf(arc_deg)) * 0.5)
	ShaderParams.set_param(sweep, &"side", signf(arc_deg))
	ShaderParams.set_param(sweep, &"band", minf(band, radius))
	return sweep


## A straight cut from a point along way. lines above 1 draws that many side by side, like claws.
static func cut(parent: Node, from: Vector3, way: Vector3, length: float, width: float, look: DemonFxLook,
		swing: float = 0.12, lines: int = 1) -> DemonSweep:
	CoopMode.echo(&"demon_sweep", &"cut", [parent, from, way, length, width, look, swing, lines])
	var sweep := _make(parent, from, way, maxf(length, width), look, swing)
	ShaderParams.set_param(sweep, &"straight", 1.0)
	ShaderParams.set_param(sweep, &"length", length)
	ShaderParams.set_param(sweep, &"band", width)
	ShaderParams.set_param(sweep, &"lines", float(maxi(lines, 1)))
	return sweep


## Seconds it lingers after the swing.
func linger(seconds: float) -> DemonSweep:
	_fade = maxf(seconds, 0.05)
	return self


static func _make(parent: Node, at: Vector3, way: Vector3, reach: float, look: DemonFxLook, swing: float) -> DemonSweep:
	var sweep := DemonSweep.new()
	sweep.name = "Sweep"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * reach
	sweep.mesh = plane
	sweep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sweep.material_override = LOOK
	sweep._swing = maxf(swing, 0.02)
	parent.add_child(sweep)
	sweep.global_position = at
	sweep.rotation.y = atan2(way.x, way.z)
	look.paint(sweep)
	ShaderParams.set_param(sweep, &"radius", reach)
	sweep._show()
	return sweep


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _swing + _fade:
		queue_free()
		return
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"share", minf(_age / _swing, 1.0))
	ShaderParams.set_param(self, &"fade", 1.0 - clampf((_age - _swing) / _fade, 0.0, 1.0))
