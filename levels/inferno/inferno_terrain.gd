@tool
extends "res://levels/inferno/inferno_kit.gd"
## The land round the field, so the chase camera finds no edge of the world: flat ash under the
## field, drifts beyond the barricades rising into ridges, a cliff behind the camp with the way back
## to the ice cave, a mountain behind the demon gate and rock strewn between. Nothing collides: the
## level's walls keep the commander in.

## Metres between the ground's points.
const STEP := 4.0
const FROM := Vector2(-232.0, -200.0)
const CELLS := Vector2i(116, 100)
## Cells of ground along each side of one mesh, so what is behind the camera is not drawn.
const CHUNK := 24
## Nothing rises within this of the field: a cell may not tilt up inside it.
const FLAT := 6.0

var _rim: PackedVector2Array
var _noise := FastNoiseLite.new()


## The outline is the field's edge; ground is the material of the ash.
func build(outline: PackedVector2Array, ground: Material) -> void:
	rng.seed = 5150
	_rim = outline
	_noise.seed = 88
	_noise.frequency = 1.0
	_ground(ground)
	_rocks()
	_west_cliff()
	_east_mountain()


## Merges the land's rock and leaves it out of the shadow pass.
func _settle(holder: Node3D, cell: float) -> void:
	join(holder, cell)
	for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## How far (x, z) is outside the field; 0 inside.
func _outside(point: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(point, _rim):
		return 0.0
	var near := 1000.0
	for i in _rim.size():
		near = minf(near, Geometry2D.get_closest_point_to_segment(point, _rim[i], _rim[(i + 1) % _rim.size()]).distance_to(point))
	return near


func height_at(x: float, z: float) -> float:
	var out := _outside(Vector2(x, z))
	if out <= FLAT:
		return 0.0
	var drift := smoothstep(FLAT, 18.0, out) * (absf(_noise.get_noise_2d(x * 0.055, z * 0.055)) * 5.0
			+ absf(_noise.get_noise_2d(x * 0.17, z * 0.17)) * 1.6)
	var crest := 1.0 - absf(_noise.get_noise_2d(x * 0.022, z * 0.022)) * 2.2
	var ridge := smoothstep(24.0, 75.0, out) * (2.0 + 24.0 * clampf(crest, 0.0, 1.0) * clampf(crest, 0.0, 1.0))
	# Behind the camp the land stands up: the company came down it.
	var cliff := smoothstep(-58.0, -70.0, x) * (13.0 + 5.0 * _noise.get_noise_2d(z * 0.09, 7.0)) * (1.0 - smoothstep(34.0, 52.0, absf(z)))
	return drift + ridge + cliff


func _ground(material: Material) -> void:
	var heights := PackedFloat32Array()
	for row in CELLS.y + 1:
		for column in CELLS.x + 1:
			heights.append(height_at(FROM.x + column * STEP, FROM.y + row * STEP))
	for chunk_row in ceili(float(CELLS.y) / CHUNK):
		for chunk_column in ceili(float(CELLS.x) / CHUNK):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			for row in range(chunk_row * CHUNK, mini((chunk_row + 1) * CHUNK, CELLS.y)):
				for column in range(chunk_column * CHUNK, mini((chunk_column + 1) * CHUNK, CELLS.x)):
					var corners: Array[Vector3] = []
					for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var c := column + offset.x
						var r := row + offset.y
						corners.append(Vector3(FROM.x + c * STEP, heights[r * (CELLS.x + 1) + c], FROM.y + r * STEP))
					_tri(surface, corners[0], corners[1], corners[2], Vector3.UP)
					_tri(surface, corners[0], corners[2], corners[3], Vector3.UP)
			var mesh := add(surface.commit(), material, Transform3D())
			mesh.layers = GROUND_LAYER
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Boulders and spires past the barricades, in clusters; low on the game camera's side.
func _rocks() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var shapes: Array[String] = ["nature/rock_tallA", "nature/rock_tallE", "nature/rock_tallH", "nature/rock_largeD",
			"nature/rock_largeA"]
	var placed := 0
	for attempt in 900:
		if placed >= 110:
			break
		var at := Vector2(rng.randf_range(-92.0, 90.0), rng.randf_range(-66.0, 62.0))
		var out := _outside(at)
		var size := rng.randf_range(3.0, 6.5)
		# Clear of the barricades, the demon road and the crucible's spill.
		if out < size * 0.6 + 2.0 or out > 34.0 or (at.x > 40.0 and absf(at.y) < 15.0) \
				or at.distance_to(Vector2(17.0, -33.0)) < 17.0:
			continue
		if at.y > 0.0:
			size *= 0.65
		placed += 1
		var foot := Vector3(at.x, height_at(at.x, at.y) - size * 0.08, at.y)
		var tone := BASALT_ROCK if placed % 3 else BASALT_DARK
		model(shapes[rng.randi() % shapes.size()], foot, size, rng.randf() * TAU, tone, holder)
		for i in rng.randi_range(1, 3):
			var beside := foot + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6)) * size
			if _outside(Vector2(beside.x, beside.z)) > 2.5:
				model(shapes[rng.randi() % shapes.size()], beside, size * rng.randf_range(0.3, 0.55), rng.randf() * TAU,
						tone, holder)
	_settle(holder, 40.0)


## Spires standing against the cliff behind the camp, framing the ice cave's gate.
func _west_cliff() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var z := -34.0
	while z <= 34.0:
		var mouth := absf(z - 4.5) < 7.0
		var size := rng.randf_range(7.0, 11.0)
		var x := rng.randf_range(-66.0, -63.0) if mouth else rng.randf_range(-64.0, -60.0)
		model("nature/rock_tallA" if rng.randf() < 0.6 else "nature/rock_tallH", Vector3(x, -0.6, z), size,
				rng.randf() * TAU, BASALT_ROCK if rng.randf() < 0.6 else BASALT_DARK, holder)
		model("nature/rock_largeD", Vector3(x + 3.0, -0.4, z + rng.randf_range(-2.0, 2.0)), rng.randf_range(2.5, 4.0),
				rng.randf() * TAU, BASALT_DARK, holder)
		z += rng.randf_range(4.0, 5.5)
	_settle(holder, 24.0)


## The mountain the demon gate is cut into: nothing shows behind its swirl.
func _east_mountain() -> void:
	var holder := Node3D.new()
	add_child(holder)
	for spot: Array in [[Vector3(58.0, -1.0, 0.0), 17.0], [Vector3(57.0, -1.0, -9.0), 13.0], [Vector3(57.0, -1.0, 9.0), 12.0],
			[Vector3(63.0, -1.0, -16.0), 16.0], [Vector3(63.0, -1.0, 16.0), 15.0], [Vector3(66.0, -1.0, -4.0), 24.0],
			[Vector3(68.0, -1.0, 8.0), 21.0]]:
		model("nature/rock_tallA" if rng.randf() < 0.5 else "nature/rock_tallH", spot[0], spot[1], rng.randf() * TAU,
				BASALT_DARK, holder)
	_settle(holder, 100000.0)
