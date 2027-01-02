class_name AbyssScar
extends MeshInstance3D
## The mark a blade leaves on the ground: a scorched band along its stroke whose embers go out one by one. Dust and a few
## sparks come up behind the stroke. Runs on arena time.

const LOOK := preload("res://art/materials/abyss_scar.tres")
const Footing := preload("res://entities/enemy/demon/demon_footing.gd")
const LIFT := 0.05
const FADE_TIME := 0.5
## Metres between two bends of it.
const STEP := 0.4

var _swing := 0.14
var _glow := 0.8
var _age := 0.0
var _points := PackedVector3Array()
var _look: DemonFxLook


## Round a middle, from the left of way to the right, or back with a negative arc.
static func arc(parent: Node, middle: Vector3, way: Vector3, radius: float, arc_deg: float, look: DemonFxLook, wide: float = 0.9,
		seconds: float = 0.14) -> AbyssScar:
	CoopMode.echo(&"abyss_scar", &"arc", [parent, middle, way, radius, arc_deg, look, wide, seconds])
	var points := PackedVector3Array()
	var steps := maxi(6, ceili(deg_to_rad(absf(arc_deg)) * radius / STEP))
	for i in steps + 1:
		points.append(middle + way.rotated(Vector3.UP, deg_to_rad(arc_deg) * (0.5 - float(i) / steps)) * radius)
	var made := _along(parent, points, look, wide, seconds)
	CoopMode.track(made)
	return made


## Straight from a point along way.
static func line(parent: Node, from: Vector3, way: Vector3, length: float, look: DemonFxLook, wide: float = 1.0, seconds: float = 0.12) -> AbyssScar:
	CoopMode.echo(&"abyss_scar", &"line", [parent, from, way, length, look, wide, seconds])
	var points := PackedVector3Array()
	var steps := maxi(4, ceili(length / STEP))
	for i in steps + 1:
		points.append(from + way * length * i / steps)
	var made := _along(parent, points, look, wide, seconds)
	CoopMode.track(made)
	return made


static func _along(parent: Node, points: PackedVector3Array, look: DemonFxLook, wide: float, seconds: float) -> AbyssScar:
	var scar := AbyssPool.take(parent, AbyssScar) as AbyssScar
	scar.name = "Scar"
	scar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if scar.material_override == null:
		scar.material_override = LOOK
	var height := points[0].y if Footing.is_raised(points[0]) else 0.0
	scar.global_position = Vector3(0.0, height + LIFT, 0.0)
	scar._points = points
	scar._look = look
	scar._swing = maxf(seconds, 0.02)
	scar._glow = 0.8
	scar._age = 0.0
	scar.mesh = _band(points, wide)
	look.paint(scar)
	var length := 0.0
	for i in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	ShaderParams.set_param(scar, &"size", Vector2(length, wide))
	ShaderParams.set_param(scar, &"seed", randf() * 30.0)
	scar._show()
	return scar


static func _band(points: PackedVector3Array, wide: float) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last := points.size() - 1
	for i in last + 1:
		var way := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]) * Vector3(1.0, 0.0, 1.0)
		var side := way.normalized().cross(Vector3.UP) * wide * 0.5
		var at := points[i] * Vector3(1.0, 0.0, 1.0)
		for edge: float in [0.0, 1.0]:
			tool.set_uv(Vector2(float(i) / last, edge))
			tool.add_vertex(at + side * (edge * 2.0 - 1.0))
	return tool.commit()


## Seconds its embers go on glowing.
func smoulder(seconds: float) -> AbyssScar:
	CoopMode.refine(self, &"smoulder", [seconds])
	_glow = maxf(seconds, 0.1)
	return self


## Dust and sparks drawn after the stroke.
func with_dust(dust: int, sparks: int = 0) -> AbyssScar:
	CoopMode.refine(self, &"with_dust", [dust, sparks])
	var ways := PackedVector3Array()
	var last := _points.size() - 1
	for i in last + 1:
		var way := (_points[mini(i + 1, last)] - _points[maxi(i - 1, 0)]).normalized()
		ways.append((way * 0.8 + Vector3.UP * 0.7).normalized())
	var level := get_parent().get_parent()
	AbyssSparks.throw_from(level, AbyssSparks.Kind.SMOKE, _points, ways, dust, _look, 2.6, 25.0)
	AbyssSparks.throw_from(level, AbyssSparks.Kind.EMBER, _points, ways, sparks, _look, 6.0, 25.0)
	return self


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _swing + _glow + FADE_TIME:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"share", clampf(_age / _swing, 0.0, 1.0) * 1.05)
	ShaderParams.set_param(self, &"heat", 1.0 - clampf((_age - _swing) / _glow, 0.0, 1.0))
	ShaderParams.set_param(self, &"fade", 1.0 - clampf((_age - _swing - _glow) / FADE_TIME, 0.0, 1.0))
