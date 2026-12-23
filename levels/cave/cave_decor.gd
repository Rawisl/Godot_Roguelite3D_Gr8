@tool
extends "res://levels/cave/cave_kit.gd"
## What fills the rock: the dwarves' old mine track and the floors of their halls, glowing seams and
## pools of ooze, mushroom groves and crystals along the edges, spires standing up out of the chasm.
## Nothing here collides, so anything inside the fighting ground stays low enough to walk through.
## The camera looks in from the near side (+z) and the wall's side, so tall things stand only on the
## far side and at the east end, where they hide no unit.

const SceneryScript := preload("res://levels/cave/cave_scenery.gd")
## Metres of ground whose still parts are joined into one mesh per material: fewer draw calls, and
## each mesh stays small enough for the lamps near it.
const CELL := 24.0
const IRON_DARK := Color(0.19, 0.231, 0.27)
const SLAB := Color(0.3, 0.371, 0.46)
const FUNGUS := Color(0.3, 0.92, 0.86)
const OOZE := Color(0.12, 0.369, 0.72)


func build() -> void:
	rng.seed = 2718
	_track(_line([Vector2(-16, 1.2), Vector2(-2, -0.6), Vector2(12, 1.6), Vector2(26, 0.4), Vector2(38, 0.0)]))
	_track(_line([Vector2(9, 1.0), Vector2(16, -5.0), Vector2(20, -13.0), Vector2(19, -22.0)]))
	# Props keep off the rails. The road itself has no cart on it.
	for line: Array in [[Vector2(-16, 1.2), Vector2(-2, -0.6), Vector2(12, 1.6), Vector2(26, 0.4), Vector2(38, 0.0)],
			[Vector2(9, 1.0), Vector2(16, -5.0), Vector2(20, -13.0), Vector2(19, -22.0)]]:
		for point in _line(line):
			taken.append(Vector3(point.x, point.z, 1.0))
	_cart(Vector3(22.5, 0.0, -9.5), 2.3, -1.4)
	claim(Vector3(22.5, 0.0, -9.5), 1.6)
	for hall: Vector3 in [Vector3(1.0, 0.0, -12.0), Vector3(13.0, 0.0, 12.0), Vector3(30.0, 0.0, -10.0), Vector3(-10.0, 0.0, 14.0)]:
		var across := rng.randf_range(4.0, 5.2)
		_hall_floor(hall, across)
		taken.append(Vector3(hall.x, hall.z, across))
	for pool: Vector3 in [Vector3(7.0, 0.0, -18.5), Vector3(-7.0, 0.0, 18.0), Vector3(34.0, 0.0, 15.0), Vector3(22.0, 0.0, -19.0),
			Vector3(18.0, 0.0, 6.5)]:
		var wide := rng.randf_range(1.5, 2.6)
		_pool(pool, wide)
		taken.append(Vector3(pool.x, pool.z, wide * 1.2))
	for seam: Array in [[Vector2(-14, -23), Vector2(-4, -9)], [Vector2(8, 22), Vector2(3, 7)], [Vector2(27, -23), Vector2(33, -14)],
			[Vector2(40, 17), Vector2(24, 8)], [Vector2(-2, -22), Vector2(14, -9)], [Vector2(24, 24), Vector2(21, 16)],
			[Vector2(-15, 12), Vector2(-3, 9)]]:
		_seam(seam[0], seam[1])
	_crystal_banks()
	_groves()
	_battle_remains()
	_spires()
	_pebbles()
	join(self, CELL)


## A smooth line through the points, stepped finely.
func _line(points: Array) -> PackedVector3Array:
	var curve := Curve2D.new()
	for i in points.size():
		var before: Vector2 = points[maxi(i - 1, 0)]
		var after: Vector2 = points[mini(i + 1, points.size() - 1)]
		var handle := (after - before) / 6.0
		curve.add_point(points[i], -handle, handle)
	var line := PackedVector3Array()
	var along := 0.0
	while along < curve.get_baked_length():
		var at := curve.sample_baked(along)
		line.append(Vector3(at.x, 0.0, at.y))
		along += 0.85
	return line


## Sleepers and two rails, broken and missing in places.
func _track(line: PackedVector3Array) -> void:
	var wood := toon(TIMBER.darkened(0.1), 0.1)
	var iron := toon(IRON_DARK, 0.6)
	for i in line.size() - 1:
		var heading := (line[i + 1] - line[i]).normalized()
		var side := Vector3(-heading.z, 0.0, heading.x)
		var yaw := atan2(heading.x, heading.z)
		if rng.randf() > 0.1:
			box(Vector3(1.7, 0.07, 0.28), line[i] + Vector3.UP * 0.035, wood, yaw + rng.randf_range(-0.1, 0.1))
		if i % 17 == 11:
			continue
		for rail: float in [-0.55, 0.55]:
			rod(line[i] + side * rail + Vector3.UP * 0.11, line[i + 1] + side * rail + Vector3.UP * 0.11, 0.055, 0.055, iron)


## A mine cart, tipped by `tip` radians, its load spilled where it went over.
func _cart(at: Vector3, yaw: float, tip: float) -> void:
	var cart := Node3D.new()
	cart.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tip), at + Vector3.UP * (0.1 if tip == 0.0 else 0.35))
	add_child(cart)
	var plank := toon(TIMBER, 0.25)
	var iron := toon(IRON_DARK, 0.6)
	box(Vector3(1.1, 0.1, 1.6), Vector3(0.0, 0.3, 0.0), plank, 0.0, cart)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.1, 0.62, 1.7), Vector3(side * 0.58, 0.66, 0.0), plank, 0.0, cart)
		box(Vector3(1.26, 0.62, 0.1), Vector3(0.0, 0.66, side * 0.82), plank, 0.0, cart)
		box(Vector3(1.34, 0.09, 0.14), Vector3(0.0, 0.98, side * 0.82), iron, 0.0, cart)
		for end: float in [-0.5, 0.5]:
			rod(Vector3(side * 0.5, 0.2, end), Vector3(side * 0.66, 0.2, end), 0.22, 0.22, iron, cart)
	var spill := at + Basis(Vector3.UP, yaw) * Vector3(-signf(tip) * 1.5, 0.0, 0.0)
	if tip == 0.0:
		spill = at + Vector3.UP * 0.75
	for i in 6:
		var spot := spill + Vector3(rng.randf_range(-0.45, 0.45), 0.0, rng.randf_range(-0.45, 0.45))
		extra("mineral", spot + Vector3.UP * 0.08, rng.randf_range(0.6, 1.0), rng.randf() * TAU)


## What is left of a dwarf hall: a round of fitted slabs, many gone, a ring of stumps, a faint seal.
func _hall_floor(centre: Vector3, radius: float) -> void:
	var y := -floorf(-radius)
	for x in range(-int(y), int(y) + 1):
		for z in range(-int(y), int(y) + 1):
			var at := Vector3(x * 1.25, 0.0, z * 1.25)
			if at.length() > radius or rng.randf() < 0.18 + 0.4 * at.length() / radius:
				continue
			box(Vector3(1.14, 0.06 + rng.randf() * 0.05, 1.14), centre + at + Vector3(0.0, 0.02, 0.0),
					toon(SLAB.darkened(rng.randi_range(0, 2) * 0.12), 0.12), rng.randf_range(-0.07, 0.07))
	for i in 12:
		if i % 4 == 1:
			continue
		var turn := TAU * i / 12.0
		var from := Vector3(cos(turn), 0.0, sin(turn)) * radius * 0.62
		var to := Vector3(cos(turn + 0.42), 0.0, sin(turn + 0.42)) * radius * 0.62
		rod(centre + from + Vector3.UP * 0.11, centre + to + Vector3.UP * 0.11, 0.05, 0.05, shine(VIOLET, 0.7))
	for i in 6:
		var turn := TAU * i / 6.0 + 0.4
		var at := centre + Vector3(cos(turn), 0.0, sin(turn)) * (radius + 0.3)
		var stump := toon(SLAB.darkened(0.25), 0.25)
		post(8, 0.55, 0.5, 0.22, at, stump)
		if i % 3 != 2:
			post(8, 0.36, 0.33, rng.randf_range(0.25, 0.55), at + Vector3.UP * 0.2, stump)
		else:
			rod(at + Vector3(0.5, 0.22, 0.2), at + Vector3(2.0, 0.2, 0.7), 0.3, 0.3, stump)
	glow(centre, radius * 1.15, VIOLET, 0.3)


## A crack in the rock with light in it, wandering from one point to the other.
func _seam(from: Vector2, to: Vector2) -> void:
	var steps := int(from.distance_to(to) / 1.3)
	var last := from
	for i in range(1, steps + 1):
		var next := from.lerp(to, float(i) / steps)
		if i < steps:
			next += (to - from).normalized().orthogonal() * rng.randf_range(-0.8, 0.8)
		var middle := last.lerp(next, 0.5)
		# A crack stops short of a hall's floor, a pool or the rails rather than running over it.
		if not is_free(Vector3(middle.x, 0.0, middle.y), 0.1):
			last = next
			continue
		var yaw := atan2(next.x - last.x, next.y - last.y)
		var width := 0.24 * sin(PI * (i - 0.5) / steps) + 0.03
		box(Vector3(width, 0.02, last.distance_to(next) + 0.05), Vector3(middle.x, 0.015, middle.y), shine(MAGENTA, 1.1), yaw)
		if i % 4 == 2 and claim(Vector3(middle.x, 0.0, middle.y), 0.6):
			glow(Vector3(middle.x, 0.0, middle.y), 2.6, VIOLET, 0.45)
			extra("crystal_cluster", Vector3(middle.x, 0.0, middle.y), rng.randf_range(0.4, 0.7), rng.randf() * TAU, self, shine(VIOLET, 1.0))
		last = next


func _pool(at: Vector3, radius: float) -> void:
	slab(round_outline(radius, 14, radius * 0.3, at.x + at.z), 0.05, 1.0, shine(OOZE, 0.55), at + Vector3.UP * 0.045)
	slab(round_outline(radius * 0.5, 10, radius * 0.2, at.x), 0.05, 1.0, shine(MAGENTA, 0.8), at + Vector3(0.15, 0.06, -0.1))
	for i in int(radius * 6.0):
		var turn := rng.randf() * TAU
		var spot := at + Vector3(cos(turn), 0.0, sin(turn)) * radius * rng.randf_range(0.95, 1.2)
		stone("Stone_lit_%03d" % rng.randi_range(1, 20), spot, rng.randf_range(0.3, 0.6), rng.randf_range(0.15, 0.3),
				toon(SLAB.darkened(0.3), 0.2), rng.randf() * TAU)
	glow(at, radius * 2.2, OOZE, 0.5)
	motes(at + Vector3.UP * 0.2, Vector3(radius * 0.6, 0.1, radius * 0.6), 14, Color(0.5, 0.683, 1.0), 0.7, 0.1)


## A spot `inward` metres in from the rock's edge, `along` of the way round the outline (0 to 1).
func _rim(along: float, inward: float) -> Vector3:
	var outline := SceneryScript.OUTLINE
	var total := 0.0
	for i in outline.size():
		total += outline[i].distance_to(outline[(i + 1) % outline.size()])
	var left := fposmod(along, 1.0) * total
	for i in outline.size():
		var from := outline[i]
		var to := outline[(i + 1) % outline.size()]
		var length := from.distance_to(to)
		if left <= length:
			var spot := from.lerp(to, left / length) - (to - from).normalized().orthogonal() * inward
			return Vector3(spot.x, 0.0, spot.y)
		left -= length
	return Vector3.ZERO


## Low toward the camera and by the wall, tall elsewhere.
func _may_tower(at: Vector3) -> bool:
	return at.z < -15.0 or at.x > 39.0


## Mushrooms in clumps round the edges, giants among them where they hide nothing.
func _groves() -> void:
	var cap := shine(FUNGUS, 0.75)
	var pale := shine(Color(0.4, 0.644, 1.0), 0.8)
	for i in 34:
		var centre := _rim(i / 34.0 + rng.randf_range(-0.01, 0.01), rng.randf_range(0.9, 2.6))
		# The wall's ground is the camp's, the east end the demon gate's.
		if absf(centre.x + 19.0) < 4.0 or (centre.x > 38.0 and absf(centre.z) < 9.0) or centre.x < -46.0:
			continue
		var giant := _may_tower(centre) and i % 2 == 0
		if not claim(centre, 1.8 if giant else 0.9):
			continue
		var light: Material = cap if i % 3 != 0 else pale
		var clump: Array[Vector3] = []
		for k in rng.randi_range(3, 6):
			var spot := centre + Vector3(rng.randf_range(-1.3, 1.3), 0.0, rng.randf_range(-1.3, 1.3))
			if clump.any(func(other: Vector3) -> bool: return other.distance_to(spot) < 0.7):
				continue
			clump.append(spot)
			extra("mushroom", spot, rng.randf_range(0.35, 0.95), rng.randf() * TAU, self, light)
		glow(centre, 3.4, FUNGUS if light == cap else VIOLET, 0.42)
		if giant:
			var foot := centre
			extra("mushroom", foot, rng.randf_range(4.5, 6.5), rng.randf() * TAU, self, light)
			extra("mushroom", foot + Vector3(2.2, 0.0, 0.7), rng.randf_range(2.4, 3.2), rng.randf() * TAU, self, light)
			taken.append(Vector3(foot.x + 2.2, foot.z + 0.7, 1.4))
			motes(foot + Vector3.UP * 2.5, Vector3(1.5, 1.5, 1.5), 16, FUNGUS, 0.3, 0.09)


func _crystal_banks() -> void:
	for i in 22:
		var at := _rim(i / 22.0 + 0.017, rng.randf_range(0.5, 1.2))
		if absf(at.x + 19.0) < 4.0 or (at.x > 38.0 and absf(at.z) < 9.0) or at.x < -46.0:
			continue
		var color := VIOLET if i % 3 != 1 else MAGENTA
		var size := rng.randf_range(1.6, 2.7) if _may_tower(at) else rng.randf_range(0.55, 0.85)
		if not claim(at, 0.5 + size * 0.5):
			continue
		extra("crystal_big", at, size, rng.randf() * TAU, self, shine(color, 0.9))
		# The small ones stand round the big one, not in it or in each other.
		var turn := rng.randf() * TAU
		for k in 3:
			var out := Vector3(cos(turn + k * TAU / 3.0), 0.0, sin(turn + k * TAU / 3.0)) * (0.6 + size * 0.55)
			extra("crystal_cluster", at + out, size * rng.randf_range(0.35, 0.55), rng.randf() * TAU, self, shine(color, 1.0))
		glow(at, 3.0 + size, color, 0.45)


## Old fights: bones and dropped arms lying in patches.
func _battle_remains() -> void:
	for patch: Vector2 in [Vector2(-6, -5), Vector2(8, 15), Vector2(17, -15), Vector2(29, 7), Vector2(37, -16), Vector2(-11, 7), Vector2(2, 6)]:
		var centre := Vector3(patch.x, 0.0, patch.y)
		if not claim(centre, 1.6):
			continue
		var laid: Array[Vector3] = [centre, centre + Vector3(1.4, 0.0, 0.7)]
		for k in 9:
			var spot := centre + Vector3(rng.randf_range(-2.2, 2.2), 0.04, rng.randf_range(-2.2, 2.2))
			if laid.any(func(other: Vector3) -> bool: return Vector2(other.x - spot.x, other.z - spot.z).length() < 0.8):
				continue
			laid.append(spot)
			kit("halloween/bone_%s" % "ABC"[rng.randi() % 3], spot, rng.randf_range(0.7, 1.2), rng.randf() * TAU, self, BONE)
		kit("halloween/skull", centre, rng.randf_range(0.4, 0.6), rng.randf() * TAU, self, BONE)
		kit("dungeon/sword_shield_broken", centre + Vector3(1.4, 0.3, 0.7), 0.5, rng.randf() * TAU)


## Teeth of rock standing up out of the chasm between the field and the cavern's walls, lit at the tip.
func _spires() -> void:
	var near_rock := toon(Color(0.17, 0.239, 0.32), 0.3, STONE_TEXTURE)
	var floor_y := SceneryScript.FLOOR_Y
	# (x, z, height of the tip over the field)
	for spire: Vector3 in [Vector3(-40, -29, 6), Vector3(-26, -31, 3), Vector3(-7, -31, 8), Vector3(12, -30, 4), Vector3(17, -33, 9),
			Vector3(33, -30, 5), Vector3(45, -27, 8), Vector3(52, -15, 4), Vector3(55, 17, 3), Vector3(48, -21, 2),
			Vector3(-30, 30, -2), Vector3(-8, 32, -4), Vector3(14, 30, -2.5), Vector3(36, 31, -3), Vector3(50, 24, -1)]:
		var at := Vector3(spire.x, floor_y, spire.y)
		var height := spire.z - floor_y
		stone("Stone_big_%03d" % rng.randi_range(1, 10), at, rng.randf_range(3.2, 4.6), height, near_rock, rng.randf() * TAU)
		var tip := Vector3(spire.x, spire.z - height * 0.1, spire.y)
		if rng.randf() < 0.55:
			extra("crystal_big", tip, rng.randf_range(1.6, 2.4), rng.randf() * TAU, self, shine(VIOLET, 1.0))
		else:
			extra("mushroom", tip, rng.randf_range(3.5, 5.0), rng.randf() * TAU, self, shine(FUNGUS, 0.75))


## Grit over the whole field, so the flat rock catches the light.
func _pebbles() -> void:
	var pebble := SphereMesh.new()
	pebble.radius = 0.5
	pebble.height = 0.6
	pebble.radial_segments = 5
	pebble.rings = 2
	var ground := Geometry2D.offset_polygon(PackedVector2Array(SceneryScript.OUTLINE), -2.0)[0]
	var places: Array[Transform3D] = []
	while places.size() < 900:
		var centre := Vector2(rng.randf_range(-52.0, 46.0), rng.randf_range(-24.0, 24.0))
		for k in rng.randi_range(1, 6):
			var flat := centre + Vector2(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.9, 0.9))
			if Geometry2D.is_point_in_polygon(flat, ground):
				var size := rng.randf_range(0.08, 0.28)
				places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * 0.7, size)),
						Vector3(flat.x, size * 0.12, flat.y)))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = pebble
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
	var scatter := MultiMeshInstance3D.new()
	scatter.multimesh = multi
	scatter.material_override = toon(SLAB.darkened(0.1), 0.25)
	scatter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(scatter)
