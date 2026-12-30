class_name PassiveShapes
extends RefCounted
## The meshes of the passive cards, built once in code and shared: cut crystal, a sword, a soul, the ghost fox, arcs, flat rings, the
## petals of a flower of fire and rough slabs of rock.

## The fox's hips, the hind ones first, and the metres from hip to knee and from knee to ankle.
const FOX_HIPS: Array[Vector3] = [Vector3(-0.085, 0.5, 0.2), Vector3(0.085, 0.5, 0.2), Vector3(-0.08, 0.52, -0.27), Vector3(0.08, 0.52, -0.27)]
const FOX_THIGH := 0.25
const FOX_SHIN := 0.25
## How high its ankles stand over its soles.
const FOX_PAW := 0.035
## Where its tail grows, and how long it is.
const FOX_RUMP := Vector3(0.0, 0.6, 0.3)
const FOX_TAIL := 1.3

static var _made: Dictionary[StringName, Mesh] = {}


static func _once(key: StringName, make: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


## Skins rings of points one after the other. Each ring is [middle, half width, half height]; they stand across the Z axis, or lie across
## the Y axis when upright. UV.y runs from the first ring to the last. A ring of the fox has two numbers more, which make COLOR: how far up
## its round the fur is light (-1 its lowest point, 1 its highest; -2 none, 2 all) and how dark its fur is; leg is COLOR.a.
static func _loft(tool: SurfaceTool, rings: Array, sides: int, upright := false, at := Transform3D.IDENTITY, from := 0.0, to := 1.0,
		leg := 1.0) -> void:
	var last := rings.size() - 1
	# Seen from outside, whichever way the rings run.
	var first_at: Vector3 = rings[0][0]
	var last_at: Vector3 = rings[last][0]
	var runs_up := last_at.y > first_at.y if upright else last_at.z > first_at.z
	var corners: Array = [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]
	if runs_up != upright:
		corners.reverse()
	var point := func(ring: int, side: int) -> void:
		var turn := TAU * float(side) / sides
		var middle: Vector3 = rings[ring][0]
		var out := Vector3(cos(turn) * float(rings[ring][1]), 0.0, sin(turn) * float(rings[ring][2])) if upright \
				else Vector3(cos(turn) * float(rings[ring][1]), sin(turn) * float(rings[ring][2]), 0.0)
		if rings[ring].size() > 3:
			tool.set_color(Color(clampf((float(rings[ring][3]) - sin(turn)) * 2.0 + 0.5, 0.0, 1.0), 0.0, float(rings[ring][4]), leg))
		tool.set_uv(Vector2(float(side) / sides, lerpf(from, to, float(ring) / last)))
		tool.add_vertex(at * (middle + out))
	for ring in last:
		for side in sides:
			for corner: Array in corners:
				point.call(ring + int(corner[0]), side + int(corner[1]))


static func _finish(tool: SurfaceTool) -> ArrayMesh:
	tool.generate_normals()
	return tool.commit()


static func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## A long splinter of crystal, one metre, its middle at the origin, with two small ones grown on its side.
static func shard() -> Mesh:
	return _once(&"shard", func() -> Mesh:
		var tool := _begin()
		_splinter(tool, Transform3D(Basis.IDENTITY, Vector3.ZERO), 0.15, 1.0, 6)
		_splinter(tool, Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-0.1, -0.08, 0.02)), 0.075, 0.5, 5)
		_splinter(tool, Transform3D(Basis(Vector3.BACK, -0.62), Vector3(0.1, -0.16, -0.03)), 0.06, 0.38, 5)
		return _finish(tool))


static func _splinter(tool: SurfaceTool, at: Transform3D, radius: float, length: float, sides: int) -> void:
	_loft(tool, [[Vector3(0.0, -length * 0.5, 0.0), 0.002, 0.002], [Vector3(0.0, -length * 0.22, 0.0), radius, radius * 0.8],
			[Vector3(radius * 0.12, length * 0.16, 0.0), radius * 0.82, radius * 0.7], [Vector3(0.0, length * 0.5, 0.0), 0.002, 0.002]],
			sides, true, at)


## A sword a metre long, its pommel at the origin and its point up along Y: a blade with a ridge, a winged guard and a grip.
static func sword() -> Mesh:
	return _once(&"sword", func() -> Mesh:
		var tool := _begin()
		_loft(tool, [[Vector3(0.0, 0.24, 0.0), 0.05, 0.02], [Vector3(0.0, 0.34, 0.0), 0.075, 0.026], [Vector3(0.0, 0.7, 0.0), 0.062, 0.022],
				[Vector3(0.0, 0.86, 0.0), 0.07, 0.02], [Vector3(0.0, 1.0, 0.0), 0.001, 0.001]], 4, true)
		_loft(tool, [[Vector3(0.0, 0.0, 0.0), 0.002, 0.002], [Vector3(0.0, 0.03, 0.0), 0.035, 0.035], [Vector3(0.0, 0.07, 0.0), 0.018, 0.018],
				[Vector3(0.0, 0.22, 0.0), 0.02, 0.02]], 6, true)
		for side: float in [-1.0, 1.0]:
			_loft(tool, [[Vector3.ZERO, 0.034, 0.028], [Vector3(0.0, 0.1, 0.0), 0.024, 0.02], [Vector3(-side * 0.03, 0.19, 0.0), 0.001, 0.001]],
					4, true, Transform3D(Basis(Vector3.BACK, -side * 1.35), Vector3(0.0, 0.23, 0.0)))
		return _finish(tool))


## A soul: a round head with fox ears looking along -Z and a long tail of fire behind it.
static func soul() -> Mesh:
	return _once(&"soul", func() -> Mesh:
		var tool := _begin()
		_loft(tool, [[Vector3(0.0, -0.02, -0.2), 0.004, 0.004], [Vector3(0.0, 0.0, -0.14), 0.12, 0.1], [Vector3(0.0, 0.0, 0.0), 0.19, 0.17],
				[Vector3(0.0, 0.02, 0.16), 0.15, 0.14], [Vector3(0.0, 0.05, 0.36), 0.09, 0.09], [Vector3(0.0, 0.1, 0.58), 0.045, 0.045],
				[Vector3(0.0, 0.16, 0.8), 0.003, 0.003]], 12)
		for side: float in [-1.0, 1.0]:
			_loft(tool, [[Vector3.ZERO, 0.07, 0.035], [Vector3(side * 0.02, 0.11, 0.0), 0.04, 0.022], [Vector3(side * 0.05, 0.23, 0.02), 0.002, 0.002]],
					6, true, Transform3D(Basis.IDENTITY, Vector3(side * 0.1, 0.12, 0.0)), 0.0, 0.3)
		return _finish(tool))


## The ghost fox, looking along -Z, its feet at the ground, with the build of a red fox: a body a quarter longer than it is high
## at the shoulder, deep all along with a full chest, a thick neck, a broad head with a short slim muzzle and wide upright
## ears, strong haunches on slim dark legs, and a long brush, slim at the root and full towards the tip. COLOR.r is 1 where
## the fur is light: jaw, cheeks, throat, chest, belly and the tip of the tail; COLOR.g is 1 on the eyes; COLOR.b on dark fur.
static func fox() -> Mesh:
	return _once(&"fox_spirit", func() -> Mesh:
		var tool := _begin()
		# From the rump to the back of the head.
		_loft(tool, [[Vector3(0.0, 0.555, 0.43), 0.03, 0.035, -2.0, 0.0], [Vector3(0.0, 0.557, 0.405), 0.078, 0.092, -2.0, 0.0],
				[Vector3(0.0, 0.565, 0.35), 0.118, 0.14, -2.0, 0.0], [Vector3(0.0, 0.58, 0.25), 0.143, 0.166, -1.0, 0.0], [Vector3(0.0, 0.592, 0.13), 0.124, 0.147, -0.85, 0.0],
				[Vector3(0.0, 0.587, 0.0), 0.126, 0.155, -0.8, 0.0], [Vector3(0.0, 0.573, -0.13), 0.147, 0.182, -0.8, 0.0],
				[Vector3(0.0, 0.57, -0.26), 0.155, 0.2, -0.7, 0.0], [Vector3(0.0, 0.605, -0.35), 0.15, 0.206, -0.45, 0.0],
				[Vector3(0.0, 0.67, -0.42), 0.142, 0.2, -0.25, 0.0], [Vector3(0.0, 0.755, -0.475), 0.13, 0.18, -0.2, 0.0],
				[Vector3(0.0, 0.84, -0.515), 0.118, 0.15, -0.3, 0.0], [Vector3(0.0, 0.88, -0.56), 0.1, 0.1, -0.3, 0.0]], 16, false, Transform3D.IDENTITY, 0.5, 0.14)
		# The skull, broad at the cheeks, with a stop before the slim muzzle.
		var head := Transform3D(Basis(Vector3.RIGHT, -0.06).scaled_local(Vector3.ONE * 1.16), Vector3(0.0, 0.89, -0.55))
		_loft(tool, [[Vector3(0.0, 0.0, 0.12), 0.002, 0.002, -2.0, 0.0], [Vector3(0.0, 0.0, 0.085), 0.1, 0.09, -0.6, 0.0],
				[Vector3(0.0, 0.0, 0.015), 0.136, 0.115, -0.25, 0.0], [Vector3(0.0, -0.004, -0.05), 0.13, 0.109, -0.2, 0.0],
				[Vector3(0.0, -0.018, -0.1), 0.098, 0.088, -0.05, 0.0], [Vector3(0.0, -0.034, -0.145), 0.064, 0.064, 0.1, 0.0],
				[Vector3(0.0, -0.043, -0.19), 0.049, 0.05, 0.1, 0.0], [Vector3(0.0, -0.048, -0.23), 0.038, 0.039, 0.1, 0.0],
				[Vector3(0.0, -0.05, -0.258), 0.012, 0.014, 0.1, 0.0]], 16, false, head, 0.12, 0.0)
		# The fur of the chest stands off under the throat.
		_loft(tool, [[Vector3(0.0, 0.76, -0.55), 0.03, 0.03, 2.0, 0.0], [Vector3(0.0, 0.68, -0.51), 0.1, 0.075, 2.0, 0.0],
				[Vector3(0.0, 0.57, -0.45), 0.118, 0.09, 2.0, 0.0], [Vector3(0.0, 0.46, -0.38), 0.09, 0.08, 2.0, 0.0],
				[Vector3(0.0, 0.36, -0.32), 0.003, 0.003, 2.0, 0.0]], 12, true, Transform3D.IDENTITY, 0.12, 0.2)
		for side: float in [-1.0, 1.0]:
			# The fur of the cheeks, which makes the head as broad as it is.
			_loft(tool, [[Vector3.ZERO, 0.015, 0.025, 0.0, 0.0], [Vector3(side * 0.006, 0.0, 0.05), 0.046, 0.074, 0.0, 0.0],
					[Vector3(side * 0.02, -0.02, 0.105), 0.034, 0.06, 0.0, 0.0], [Vector3(side * 0.036, -0.055, 0.165), 0.002, 0.002, 0.0, 0.0]],
					8, false, head * Transform3D(Basis.IDENTITY, Vector3(side * 0.09, -0.045, -0.075)), 0.08, 0.16)
			# Wide ears, dark towards the points, with a light inside.
			var ear := head * Transform3D(Basis(Vector3.BACK, -side * 0.2) * Basis(Vector3.UP, -side * 0.65), Vector3(side * 0.08, 0.07, 0.025))
			_loft(tool, [[Vector3.ZERO, 0.066, 0.034, -2.0, 0.0], [Vector3(0.0, 0.06, 0.003), 0.056, 0.027, -2.0, 0.25],
					[Vector3(0.0, 0.12, 0.008), 0.037, 0.018, -2.0, 0.9], [Vector3(0.0, 0.165, 0.013), 0.018, 0.01, -2.0, 1.0],
					[Vector3(0.0, 0.195, 0.016), 0.002, 0.002, -2.0, 1.0]], 8, true, ear, 0.1, 0.16)
			_loft(tool, [[Vector3(0.0, 0.01, -0.021), 0.046, 0.018, 2.0, 0.0], [Vector3(0.0, 0.07, -0.014), 0.037, 0.017, 2.0, 0.0],
					[Vector3(0.0, 0.13, -0.002), 0.017, 0.012, 2.0, 0.0], [Vector3(0.0, 0.16, 0.004), 0.002, 0.002, 2.0, 0.0]], 6, true, ear, 0.1, 0.14)
			# Slanted eyes in dark lids.
			var eye := head * Transform3D(Basis(Vector3.UP, side * 0.75) * Basis(Vector3.RIGHT, 0.35), Vector3(side * 0.083, 0.032, -0.098))
			_loft(tool, [[Vector3(0.0, 0.0, 0.036), 0.002, 0.002, -2.0, 1.0], [Vector3.ZERO, 0.016, 0.028, -2.0, 1.0],
					[Vector3(0.0, 0.0, -0.042), 0.002, 0.002, -2.0, 1.0]], 6, false, eye, 0.02, 0.02)
			tool.set_color(Color(0.0, 1.0, 0.0))
			_loft(tool, [[Vector3(side * 0.006, 0.0, 0.024), 0.002, 0.002], [Vector3(side * 0.006, 0.0, 0.0), 0.016, 0.019],
					[Vector3(side * 0.006, 0.0, -0.026), 0.002, 0.002]], 6, false, eye, 0.02, 0.02)
		# The nose.
		_loft(tool, [[Vector3(0.0, 0.0, 0.024), 0.002, 0.002, -2.0, 1.0], [Vector3.ZERO, 0.022, 0.018, -2.0, 1.0],
				[Vector3(0.0, 0.0, -0.018), 0.002, 0.002, -2.0, 1.0]], 8, false, head * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.034, -0.254)), 0.0, 0.0)
		# The brush, straight back from the origin: spirit_fox.gdshader lays it along the bones of FoxTail.
		var rings: Array = []
		for ring: Array in [[0.0, 0.05, -2.0], [0.08, 0.062, -2.0], [0.17, 0.08, -2.0], [0.28, 0.105, -2.0], [0.39, 0.13, -2.0], [0.5, 0.148, -2.0],
				[0.6, 0.155, -2.0], [0.69, 0.15, -2.0], [0.76, 0.137, 2.0], [0.84, 0.111, 2.0], [0.92, 0.068, 2.0], [0.97, 0.032, 2.0], [1.0, 0.002, 2.0]]:
			var next := [Vector3(0.0, 0.0, float(ring[0]) * FOX_TAIL), ring[1], ring[1], ring[2], 0.0]
			# One more between every two, so a bend is round.
			if not rings.is_empty():
				var before: Array = rings[-1]
				var stout := (float(before[1]) + float(next[1])) * 0.5
				rings.append([(before[0] + next[0]) * 0.5, stout, stout, before[3], 0.0])
			rings.append(next)
		_loft(tool, rings, 14, false, Transform3D.IDENTITY, 0.5, 1.0, 5.0 / 8.0)
		# Straight legs, which spirit_fox.gdshader bends: COLOR.a tells it which leg. The haunch is broad, the front leg straight, stouter at the paw and dark higher up.
		for i in FOX_HIPS.size():
			var leg: Array = [[Vector3(0.0, 0.16, 0.0), 0.004, 0.02, -2.0, 0.0], [Vector3(0.0, 0.13, 0.0), 0.034, 0.09, -2.0, 0.0],
					[Vector3(0.0, 0.07, -0.005), 0.066, 0.138, -2.0, 0.0], [Vector3(0.0, -0.01, -0.012), 0.07, 0.136, -2.0, 0.0],
					[Vector3(0.0, -0.09, -0.014), 0.06, 0.106, -2.0, 0.0], [Vector3(0.0, -0.16, -0.006), 0.044, 0.068, -2.0, 0.0], [Vector3(0.0, -0.22, 0.004), 0.031, 0.043, -2.0, 0.1],
					[Vector3(0.0, -0.28, 0.004), 0.029, 0.037, -2.0, 0.6]]
			if i >= 2:
				leg = [[Vector3(0.0, 0.13, 0.0), 0.015, 0.03, -2.0, 0.0], [Vector3(0.0, 0.07, 0.0), 0.06, 0.1, -2.0, 0.0],
						[Vector3(0.0, -0.01, 0.0), 0.07, 0.108, -2.0, 0.0], [Vector3(0.0, -0.08, 0.0), 0.063, 0.09, -2.0, 0.0],
						[Vector3(0.0, -0.15, 0.0), 0.053, 0.068, -2.0, 0.25], [Vector3(0.0, -0.22, 0.0), 0.046, 0.054, -2.0, 0.85],
						[Vector3(0.0, -0.28, 0.0), 0.041, 0.047, -2.0, 1.0]]
			var bone := 0.029 if i < 2 else 0.037
			leg += [[Vector3(0.0, -0.36, 0.0), bone, bone + 0.005, -2.0, 1.0], [Vector3(0.0, -0.44, 0.0), bone, bone + 0.004, -2.0, 1.0],
					[Vector3(0.0, -0.485, -0.006), bone + 0.005, bone + 0.013, -2.0, 1.0],
					[Vector3(0.0, -0.512, -0.02), bone + 0.01, bone + 0.028, -2.0, 1.0],
					[Vector3(0.0, -0.531, -0.024), bone + 0.008, bone + 0.028, -2.0, 1.0], [Vector3(0.0, -0.535, -0.022), 0.004, 0.004, -2.0, 1.0]]
			_loft(tool, leg, 10, true, Transform3D(Basis.IDENTITY, FOX_HIPS[i]), 0.42, 0.1, (i + 1) / 8.0)
		return _finish(tool))


static func ball() -> Mesh:
	return _once(&"ball", func() -> Mesh:
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 24
		sphere.rings = 12
		return sphere)


## A flat ring in the XZ plane, one metre in radius, from inner outwards. UV.x round, UV.y from its inner edge out.
static func ring(inner: float) -> Mesh:
	return _once(StringName("ring%d" % roundi(inner * 100.0)), func() -> Mesh:
		return _band(TAU, inner, 72, func(turn: float, radius: float) -> Vector3: return Vector3(sin(turn), 0.0, cos(turn)) * radius))


## The same ring standing in the XY plane.
static func standing_ring(inner: float) -> Mesh:
	return _once(StringName("standing%d" % roundi(inner * 100.0)), func() -> Mesh:
		return _band(TAU, inner, 64, func(turn: float, radius: float) -> Vector3: return Vector3(sin(turn), cos(turn), 0.0) * radius))


## A flat arc of arc_deg one metre in radius that bulges towards -Z.
static func arc(arc_deg: float, inner: float) -> Mesh:
	return _once(StringName("arc%d_%d" % [roundi(arc_deg), roundi(inner * 100.0)]), func() -> Mesh:
		var wide := deg_to_rad(arc_deg)
		return _band(wide, inner, 40, func(turn: float, radius: float) -> Vector3:
			return Vector3(sin(turn - wide * 0.5), 0.0, -cos(turn - wide * 0.5)) * radius))


static func _band(wide: float, inner: float, steps: int, place: Callable) -> ArrayMesh:
	var tool := _begin()
	for i in steps:
		for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var share := float(i + int(corner[0])) / steps
			tool.set_uv(Vector2(share, float(corner[1])))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(place.call(share * wide, lerpf(inner, 1.0, float(corner[1]))))
	return tool.commit()


## Eight petals a metre long and an inner ring of eight, laid flat for passive_petal.gdshader to stand up and open.
static func petals() -> Mesh:
	return _once(&"petals", func() -> Mesh:
		var tool := _begin()
		var steps := 8
		for petal in 16:
			var inner := 1.0 if petal >= 8 else 0.0
			for i in steps:
				for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var along := float(i + int(corner[0])) / steps
					var side := float(corner[1])
					var wide := 0.27 * pow(maxf(sin(pow(along, 0.75) * PI), 0.0), 0.8) + 0.04 * (1.0 - along)
					tool.set_uv(Vector2(side, along))
					tool.set_uv2(Vector2(float(petal % 8) / 8.0, inner))
					tool.set_normal(Vector3.UP)
					tool.add_vertex(Vector3((side * 2.0 - 1.0) * wide, along, 0.0))
		var mesh := tool.commit()
		# The shader opens it: its box is that of the open flower.
		mesh.custom_aabb = AABB(Vector3(-1.1, -0.2, -1.1), Vector3(2.2, 1.6, 2.2))
		return mesh)


## A rough slab of rock about a metre high standing on the origin, one of three kinds.
static func rock(kind: int) -> Mesh:
	return _once(StringName("rock%d" % kind), func() -> Mesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 41 + kind
		var tool := _begin()
		tool.set_smooth_group(-1)
		var rings: Array = []
		var heights: Array[float] = [-0.5, 0.05, 0.55, 0.95, 1.2]
		var widths: Array[float] = [0.42, 0.46, 0.36, 0.2, 0.02]
		for i in heights.size():
			var lean := Vector3(rng.randf_range(-0.09, 0.09), heights[i], rng.randf_range(-0.05, 0.05)) + Vector3(0.1 * i * (kind - 1), 0.0, 0.0)
			rings.append([lean, widths[i] * rng.randf_range(0.85, 1.15), widths[i] * rng.randf_range(0.42, 0.62)])
		_loft(tool, rings, 6, true)
		return _finish(tool))
