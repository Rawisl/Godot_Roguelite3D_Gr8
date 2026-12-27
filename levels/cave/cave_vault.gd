@tool
extends "res://levels/cave/cave_kit.gd"
## What closes the cave overhead for the chase view: a low-poly roof hung with stalactites and
## crystals, and the walls that run from it down into the abyss. Drawn by perspective cameras only
## (see cave_vault.gdshader). It has no collision, casts no shadow and takes no lamp.

const VAULT := preload("res://levels/cave/cave_vault.gdshader")
const CENTRE := Vector2(-3.0, 0.0)
## Where the roof meets the walls, outside the cavern's two rows of rock.
const RADII := Vector2(75.0, 51.0)
const CROWN := 21.0
const RIM := 12.0
const BOTTOM := -15.0
const AROUND := 120
const ROOF_STEPS := 22
const WALL_STEPS := 8

var _noise := _rough()


## The height of the roof over (x, z), for what hangs from it.
static func height_at(x: float, z: float) -> float:
	var out := minf(((Vector2(x, z) - CENTRE) / RADII).length(), 1.0)
	var base := _roof(out)
	return base + _rough().get_noise_3d(x, base, z) * 4.5


static func _rough() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.075
	return noise


func build() -> void:
	rng.seed = 9031
	var shell := _begin()
	var rings: Array[PackedVector3Array] = []
	for step in ROOF_STEPS + 1:
		rings.append(_ring(float(step) / ROOF_STEPS, 0.0))
	for step in range(1, WALL_STEPS + 1):
		rings.append(_ring(1.0, float(step) / WALL_STEPS))
	for k in rings.size() - 1:
		for i in AROUND:
			var j := (i + 1) % AROUND
			_face(shell, rings[k][i], rings[k][j], rings[k + 1][j])
			_face(shell, rings[k][i], rings[k + 1][j], rings[k + 1][i])
	var rock_material := _material(0.0)
	_finish(shell, rock_material)
	_stalactites(rock_material)
	_crystals()


## One ring of the shell: along the roof by out (0 the crown, 1 the rim), then down the wall.
func _ring(out: float, down: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in AROUND:
		var direction := Vector2.from_angle(TAU * i / AROUND)
		var flat := CENTRE + direction * RADII * out
		var height := _roof(out)
		if down > 0.0:
			height = lerpf(RIM, BOTTOM, down)
		var rough := _noise.get_noise_3d(flat.x, height, flat.y)
		if down > 0.0:
			flat += direction * (rough * 7.0 + down * 2.0)
		elif out > 0.0:
			height += rough * 4.5
		ring.append(Vector3(flat.x, height, flat.y))
	return ring


static func _roof(out: float) -> float:
	return CROWN - (CROWN - RIM) * pow(out, 2.5)


## Stone teeth in clusters: long toward the walls, short over the field and none in the shaft.
func _stalactites(material: ShaderMaterial) -> void:
	var surface := _begin()
	var frozen := _begin()
	for cluster in 130:
		var out := sqrt(rng.randf()) * 0.95
		var flat := CENTRE + Vector2.from_angle(rng.randf() * TAU) * RADII * out
		if flat.distance_to(Vector2(-48.0, 4.5)) < 8.0:
			continue
		var longest := lerpf(2.4, 7.0, out)
		for i in rng.randi_range(2, 5):
			var at := flat + Vector2(rng.randf_range(-2.2, 2.2), rng.randf_range(-2.2, 2.2))
			var length := rng.randf_range(longest * 0.25, longest)
			_tooth(surface, at, length, length * rng.randf_range(0.13, 0.22), 6)
		# Thin icicles crowd round the stone teeth.
		for i in rng.randi_range(2, 6):
			var at := flat + Vector2(rng.randf_range(-2.6, 2.6), rng.randf_range(-2.6, 2.6))
			var length := rng.randf_range(longest * 0.2, longest * 0.75)
			_tooth(frozen, at, length, length * rng.randf_range(0.05, 0.09), 5)
	_finish(surface, material)
	var ice := _material(0.0)
	ice.set_shader_parameter(&"ice", 1.0)
	_finish(frozen, ice)


func _crystals() -> void:
	var surface := _begin()
	for cluster in 26:
		var out := sqrt(rng.randf()) * 0.85
		var flat := CENTRE + Vector2.from_angle(rng.randf() * TAU) * RADII * out
		for i in rng.randi_range(3, 6):
			var at := flat + Vector2(rng.randf_range(-1.1, 1.1), rng.randf_range(-1.1, 1.1))
			_tooth(surface, at, rng.randf_range(0.7, 2.4), rng.randf_range(0.18, 0.4), 4)
	_finish(surface, _material(1.1))


## A cone hanging from the roof above at, its root sunk into the rock.
func _tooth(surface: SurfaceTool, at: Vector2, length: float, radius: float, sides: int) -> void:
	var out := ((at - CENTRE) / RADII).length()
	var top := _roof(minf(out, 1.0)) + _noise.get_noise_3d(at.x, _roof(minf(out, 1.0)), at.y) * 4.5 + 0.9
	var tip := Vector3(at.x + rng.randf_range(-0.3, 0.3), top - length - 0.9, at.y + rng.randf_range(-0.3, 0.3))
	var turn := rng.randf() * TAU
	for i in sides:
		var a := Vector2.from_angle(turn + TAU * i / sides) * radius
		var b := Vector2.from_angle(turn + TAU * (i + 1) / sides) * radius
		var from := Vector3(at.x + a.x, top, at.y + a.y)
		var to := Vector3(at.x + b.x, top, at.y + b.y)
		var centre := (from + to + tip) / 3.0
		_face(surface, from, to, tip, Vector3(centre.x - at.x, 0.0, centre.z - at.y), Vector3(0.0, 0.0, 1.0))


func _begin() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


## One facet with its own tone, lit as seen from facing; by default from inside the cave.
## along is what each corner carries in COLOR.g: how far toward a hanging tip it is.
func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing := Vector3.ZERO,
		along := Vector3.ZERO) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.000001:
		return
	if facing == Vector3.ZERO:
		facing = Vector3(CENTRE.x, 0.0, CENTRE.y) - (a + b + c) / 3.0
	if normal.dot(facing) < 0.0:
		normal = -normal
	surface.set_normal(normal.normalized())
	var tone := rng.randf()
	var corners: Array[Vector3] = [a, b, c]
	for i in 3:
		surface.set_color(Color(tone, along[i], 0.0))
		surface.add_vertex(corners[i])


func _material(crystal: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = VAULT
	material.set_shader_parameter(&"cell_noise", CELL_NOISE)
	material.set_shader_parameter(&"crystal", crystal)
	return material


func _finish(surface: SurfaceTool, material: ShaderMaterial) -> void:
	var drawn := add(surface.commit(), material, Transform3D.IDENTITY)
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.layers = GROUND_LAYER
