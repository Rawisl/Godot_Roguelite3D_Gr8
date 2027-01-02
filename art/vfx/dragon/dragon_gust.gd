class_name DragonGust
extends MeshInstance3D
## Air thrown ahead by a beat of the Black Dragon's wings: a low arched fan of facets along which three fronts run out,
## stones and lumps of dust driven before them. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_gust.tres")

static var _fans: Dictionary[String, Mesh] = {}

var _seconds := 0.5
var _age := 0.0


static func blow(parent: Node, from: Vector3, way: Vector3, reach: float, arc_deg: float, look: DemonFxLook, height: float = 1.6, seconds: float = 0.5) -> DragonGust:
	CoopMode.echo(&"dragon_gust", &"blow", [parent, from, way, reach, arc_deg, look, height, seconds])
	var gust := AbyssPool.take(parent, DragonGust) as DragonGust
	gust.name = "Gust"
	gust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if gust.material_override == null:
		gust.material_override = LOOK
	gust.mesh = _fan(reach, arc_deg, height)
	gust.global_position = from
	gust.rotation.y = atan2(way.x, way.z)
	gust._seconds = seconds
	gust._age = 0.0
	look.paint(gust)
	ShaderParams.set_param(gust, &"seed", randf() * 20.0)
	gust._show()
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 9:
		var out := way.rotated(Vector3.UP, deg_to_rad(arc_deg) * (0.45 - 0.9 * i / 8.0))
		points.append(from * Vector3(1.0, 0.0, 1.0) + out * reach * (0.25 + 0.06 * (i % 3)) + Vector3.UP * 0.2)
		ways.append((out + Vector3.UP * 0.35).normalized())
	AbyssSparks.throw_from(parent, AbyssSparks.Kind.CHIP, points, ways, 9, look, 15.0, 14.0)
	return gust


## Low at both ends and at its sides, highest a third of the way.
static func _fan(reach: float, arc_deg: float, height: float) -> Mesh:
	var key := "%.1f %.0f %.1f" % [reach, arc_deg, height]
	if _fans.has(key):
		return _fans[key]
	var at := func(u: float, v: float) -> Vector3:
		var out := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(arc_deg) * (0.5 - u))
		return out * reach * lerpf(0.1, 1.0, v) + Vector3.UP * (0.15 + height * sin(PI * u) * sin(PI * pow(v, 0.6)))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		for j in 9:
			var a := Vector2(i / 8.0, j / 9.0)
			var b := Vector2((i + 1) / 8.0, (j + 1) / 9.0)
			for tri: Array in [[a, Vector2(b.x, a.y), b], [a, b, Vector2(a.x, b.y)]]:
				var spots := tri.map(func(uv: Vector2) -> Vector3: return at.call(uv.x, uv.y))
				var normal := ((spots[2] - spots[0]) as Vector3).cross(spots[1] - spots[0]).normalized()
				for k in 3:
					tool.set_normal(normal if normal.y > 0.0 else -normal)
					tool.set_uv(tri[k])
					tool.add_vertex(spots[k])
	_fans[key] = tool.commit()
	return _fans[key]


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"share", _age / _seconds)
