class_name HazardMountains
extends MeshInstance3D
## The islands and rock spires share one static mesh and one opaque material.

const MOUNTAIN_SHADER := preload("res://art/shaders/hazard_mountains.gdshader")
## Room-local top, then half-width, height, and half-depth. The lower shelves
## sit across the view of the underside, with open space around the trial island.
const ISLANDS := [
	[Vector3(-23.0, -6.0, -18.5), Vector3(7.0, 14.0, 5.0)],
	[Vector3(16.0, -7.5, -23.5), Vector3(6.8, 12.0, 4.9)],
	[Vector3(27.0, -5.5, -4.0), Vector3(6.0, 16.0, 4.6)],
	[Vector3(-20.5, -11.5, 6.5), Vector3(7.4, 13.0, 5.6)],
	[Vector3(14.5, -16.0, 4.0), Vector3(5.8, 10.0, 4.4)],
	[Vector3(-7.7, -15.0, 7.1), Vector3(3.1, 6.6, 2.7)],
]
const SPIRES := [
	[Vector3(-30.0, -9.0, -8.0), Vector3(3.3, 16.0, 3.5)],
	[Vector3(30.0, -15.0, 7.0), Vector3(2.6, 11.0, 2.8)],
]
## Y fraction from the summit, then XZ cross-section.
const ISLAND_PROFILE: Array[Vector2] = [
	Vector2(0.0, 0.87), Vector2(0.14, 1.0), Vector2(0.36, 0.85),
	Vector2(0.61, 0.61), Vector2(0.84, 0.36), Vector2(0.98, 0.13),
]
const SPIRE_PROFILE: Array[Vector2] = [
	Vector2(0.0, 0.24), Vector2(0.17, 0.70), Vector2(0.38, 0.98),
	Vector2(0.62, 0.82), Vector2(0.84, 0.48), Vector2(0.99, 0.14),
]
const SIDES := 7
const SKY_RADIUS_MARGIN := 57.8
const CAMERA_REACH := Vector2(24.5, 8.5)

var _mountain_material := ShaderMaterial.new()


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 9.0
	_mountain_material.shader = MOUNTAIN_SHADER
	material_override = _mountain_material
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 294071
	for island in ISLANDS:
		_add_crag(surface, island[0], island[1], ISLAND_PROFILE, rng)
	for spire in SPIRES:
		_add_crag(surface, spire[0], spire[1], SPIRE_PROFILE, rng)
	mesh = surface.commit()


func paint(theme: HazardTheme) -> void:
	_mountain_material.set_shader_parameter(&"crevices", theme.mountain_crevices)
	_mountain_material.set_shader_parameter(&"exposed_faces", theme.mountain_faces)
	_mountain_material.set_shader_parameter(&"haze", theme.mountain_haze)
	_mountain_material.set_shader_parameter(&"edge_light", theme.mountain_edge)
	_mountain_material.set_shader_parameter(&"cloud_sea", theme.mountain_sea)


func set_backdrop_sweep(sweep: Vector4, backdrop_fade: float) -> void:
	_mountain_material.set_shader_parameter(&"light_sweep", sweep)
	_mountain_material.set_shader_parameter(&"backdrop_fade", backdrop_fade)


func set_rock_motion(rise: float, seconds: float) -> void:
	_mountain_material.set_shader_parameter(&"rock_rise", rise)
	_mountain_material.set_shader_parameter(&"rock_motion_time", seconds)


func _add_crag(surface: SurfaceTool, summit: Vector3, size: Vector3, profile: Array[Vector2],
		rng: RandomNumberGenerator) -> void:
	var rings: Array[PackedVector3Array] = []
	var yaw := rng.randf_range(0.0, TAU)
	var lean := Vector2(-summit.x, -summit.z).normalized() * rng.randf_range(1.2, 4.2)
	lean += Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-1.3, 1.3))
	var seed_value := rng.randf()
	var side_widths := PackedFloat32Array()
	for side in SIDES:
		side_widths.append(rng.randf_range(0.73, 1.29))
	for tier in profile:
		var notch := rng.randf_range(-0.07, 0.07)
		var center := summit + Vector3(lean.x * tier.x, -size.y * tier.x, lean.y * tier.x)
		var ring := PackedVector3Array()
		for side in SIDES:
			var angle := yaw + TAU * float(side) / SIDES + notch + rng.randf_range(-0.14, 0.14)
			var taper := tier.y * side_widths[side] * rng.randf_range(0.78, 1.19)
			var point := center + Vector3(cos(angle) * size.x * taper,
					rng.randf_range(-0.055, 0.055) * size.y, sin(angle) * size.z * taper)
			ring.append(_within_sky(point))
		rings.append(ring)
	var tip := _within_sky(summit + Vector3(lean.x, -1.07 * size.y, lean.y))
	var crown := _within_sky(summit + Vector3(lean.x * 0.32, size.y * 0.049, lean.y * 0.32))
	for side in SIDES:
		var next := (side + 1) % SIDES
		var flank := Vector3(cos(yaw + TAU * (side + 0.5) / SIDES), 0.0, sin(yaw + TAU * (side + 0.5) / SIDES))
		_add_face(surface, crown, rings[0][side], rings[0][next],
				Vector3.UP, summit, size.y, seed_value, rng)
		for tier in rings.size() - 1:
			var upper := rings[tier]
			var lower := rings[tier + 1]
			_add_face(surface, upper[side], lower[side], upper[next], flank,
					summit, size.y, seed_value, rng)
			_add_face(surface, upper[next], lower[side], lower[next], flank,
					summit, size.y, seed_value, rng)
		_add_face(surface, rings[-1][side], tip, rings[-1][next], Vector3.DOWN,
				summit, size.y, seed_value, rng)


## Keep even the farthest tip inside the camera-centered sky while orbiting the room.
func _within_sky(point: Vector3) -> Vector3:
	var vertical := CAMERA_REACH.y - point.y
	var max_radius := sqrt(SKY_RADIUS_MARGIN * SKY_RADIUS_MARGIN - vertical * vertical) - CAMERA_REACH.x
	var flat := Vector2(point.x, point.z).limit_length(max_radius)
	return Vector3(flat.x, point.y, flat.y)


func _add_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outwards: Vector3,
		summit: Vector3, height: float, seed_value: float, rng: RandomNumberGenerator) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var points := PackedVector3Array([a, b, c])
	if normal.dot(outwards) < 0.0:
		normal = -normal
		points = PackedVector3Array([a, c, b])
	var variation := rng.randf_range(0.0, 1.0)
	for point in points:
		var depth := clampf((summit.y - point.y) / height, 0.0, 1.0)
		surface.set_normal(normal)
		var rise := smoothstep(4.0, 15.0, -summit.y)
		surface.set_color(Color(variation, seed_value, rise, 1.0))
		surface.set_uv(Vector2(0.0, depth))
		surface.add_vertex(point)
