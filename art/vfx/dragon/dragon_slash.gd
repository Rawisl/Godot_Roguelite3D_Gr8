class_name DragonSlash
extends MeshInstance3D
## The stroke of a claw, a tail or a pair of jaws of the Black Dragon: a sheet of force swept round a point or thrust ahead,
## a line of light along its edge, streaks torn out behind it. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_slash.tres")

static var _made: Dictionary[String, Mesh] = {}

var _swing := 0.14
var _fade := 0.3
var _wait := 0.0
var _age := 0.0


## Swept round middle over way, arc_deg wide, from the left to the right or back with a negative arc. band: how deep it is.
## lean turns its plane round way, 0 flat to 90 upright; curl lifts its inner side, in metres.
static func sweep(parent: Node, middle: Vector3, way: Vector3, radius: float, arc_deg: float, look: DemonFxLook, band: float, lean: float = 0.0,
		swing: float = 0.14, curl: float = 0.5) -> DragonSlash:
	CoopMode.echo(&"dragon_slash", &"sweep", [parent, middle, way, radius, arc_deg, look, band, lean, swing, curl])
	var slash := _take(parent, middle, way, lean, look, swing)
	slash.mesh = _arc(radius, absf(arc_deg), minf(band, radius * 0.85), curl)
	ShaderParams.set_param(slash, &"side", signf(arc_deg))
	ShaderParams.set_param(slash, &"length_m", deg_to_rad(absf(arc_deg)) * radius)
	CoopMode.track(slash)
	return slash


static func _take(parent: Node, at: Vector3, way: Vector3, lean: float, look: DemonFxLook, swing: float) -> DragonSlash:
	var slash := AbyssPool.take(parent, DragonSlash) as DragonSlash
	slash.name = "Slash"
	slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if slash.material_override == null:
		slash.material_override = LOOK
	slash.global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.BACK, deg_to_rad(lean)), at)
	slash._swing = maxf(swing, 0.02)
	slash._fade = 0.3
	slash._wait = 0.0
	slash._age = 0.0
	look.paint(slash)
	ShaderParams.set_param(slash, &"seed", randf())
	slash._show()
	return slash


## A sheet along an arc round +Z, thick in the middle of the stroke and gone at its ends, bowed so that it is not flat.
static func _arc(radius: float, arc_deg: float, band: float, curl: float) -> Mesh:
	var key := "%.1f %.0f %.1f %.1f" % [radius, arc_deg, band, curl]
	if _made.has(key):
		return _made[key]
	var steps := clampi(roundi(arc_deg / 4.0), 12, 48)
	var across := 5
	var at := func(i: int, j: int) -> Vector3:
		var t := float(i) / steps
		var v := float(j) / across
		var angle := deg_to_rad(arc_deg) * (0.5 - t)
		var deep := band * pow(sin(PI * clampf(t, 0.001, 0.999)), 0.6)
		return Vector3(sin(angle), 0.0, cos(angle)) * (radius - deep * v) + Vector3.UP * curl * sin(PI * v * 0.8) * sin(PI * t)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in steps:
		for j in across:
			for corner: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				tool.set_uv(Vector2(float(corner[0]) / steps, float(corner[1]) / across))
				tool.add_vertex(at.call(corner[0], corner[1]))
	_made[key] = tool.commit()
	return _made[key]


## Seconds it takes to go out after the stroke.
func linger(seconds: float) -> DragonSlash:
	CoopMode.refine(self, &"linger", [seconds])
	_fade = maxf(seconds, 0.05)
	return self


## Waits so long before it is seen.
func after(seconds: float) -> DragonSlash:
	CoopMode.refine(self, &"after", [seconds])
	_wait = seconds
	_show()
	return self


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	if _wait > 0.0:
		_wait -= delta
	else:
		_age += delta
	if _age >= _swing + _fade:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	var share := clampf(_age / _swing, 0.0, 1.0)
	ShaderParams.set_param(self, &"share", 0.0 if _wait > 0.0 else 1.0 - (1.0 - share) * (1.0 - share))
	ShaderParams.set_param(self, &"fade", 1.0 - clampf((_age - _swing) / _fade, 0.0, 1.0))
