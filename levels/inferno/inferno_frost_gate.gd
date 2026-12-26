@tool
extends "res://levels/inferno/inferno_kit.gd"
## The way back to the ice cave, west of the camp: a dwarven arch cut into a block of rock that is
## closed on every side, a passage behind it ending in the blue swirl, and the stair up to it. The
## chase camera walks round it, so nothing here is a flat front.

const PORTAL := preload("res://levels/cave/cave_portal.gdshader")
const FLAME := preload("res://levels/cave/cave_flame.gdshader")

const FROST := Color(0.45, 0.72, 1.0)
const DEEP_BLUE := Color(0.1, 0.28, 0.55)
const SNOW := Color(0.74, 0.82, 0.9)
const CARVED := Color(0.34, 0.31, 0.36)
const CARVED_DARK := Color(0.24, 0.21, 0.26)
const COLD_ROCK := Color(0.2, 0.2, 0.27)
const BRASS := Color(0.66, 0.45, 0.18)

## The passage: half its width, its floor, where the arch springs and how deep it goes.
const HALF := 1.7
const FLOOR := 3.36
const SPRING := 5.86
const DEPTH := 2.3
## Columns of the rock's face, as distance along z from the middle. The passage's sides are two.
const COLUMNS: Array[float] = [-8.5, -7.0, -5.5, -4.2, -3.0, -1.7, -1.2, -0.6, 0.0, 0.6, 1.2, 1.7, 3.0, 4.2, 5.5, 7.0, 8.5]
const ROWS := 7
## How far behind the face the rock's back stands.
const BACK := 8.8

## The middle of the face at ground height.
var _face: Vector3


func build(face: Vector3) -> void:
	rng.seed = 4407
	_face = face
	_rock()
	_passage()
	_arch()
	for side: float in [-1.0, 1.0]:
		_pillar(side)
	_lintel()
	_stair()
	_dressing()
	join(self, 100000.0)
	_portal()


func _top(dz: float) -> float:
	return 11.6 - pow(absf(dz) / 8.5, 2.0) * 5.0 + sin(dz * 2.3) * 0.55


## A point of the face. It is flat round the passage and breaks up further out.
func _front(dz: float, y: float) -> Vector3:
	var rough := smoothstep(0.0, 2.6, absf(dz) - HALF)
	var bumps := 0.5 + 0.5 * sin(dz * 3.1 + y * 1.7) * cos(y * 2.3 - dz * 1.3)
	var back := rough * (bumps * 1.1 + pow(absf(dz) / 8.5, 2.0) * 1.3 + pow(y / 11.6, 3.0) * 1.4)
	return _face + Vector3(-back, y, dz)


func _rock() -> void:
	var warm := SurfaceTool.new()
	var cold := SurfaceTool.new()
	for surface: SurfaceTool in [warm, cold]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in COLUMNS.size() - 1:
		var a := COLUMNS[i]
		var b := COLUMNS[i + 1]
		var middle := (a + b) * 0.5
		var into := cold if absf(middle) < 4.0 else warm
		# Over the passage the face is two pieces: under its floor and above its arch.
		if absf(middle) < HALF:
			_strip(into, a, b, 0.0, 0.0, FLOOR, FLOOR)
			_strip(into, a, b, _arch_height(a), _arch_height(b), _top(a), _top(b))
		else:
			_strip(into, a, b, 0.0, 0.0, _top(a), _top(b))
		_cap(into, a, b)
	_flank(warm, COLUMNS[0], -1.0)
	_flank(warm, COLUMNS[COLUMNS.size() - 1], 1.0)
	add(warm.commit(), toon(BASALT_ROCK, 0.3, STONE_TEXTURE), Transform3D())
	add(cold.commit(), toon(COLD_ROCK, 0.35, STONE_TEXTURE), Transform3D())


## One column of the face between the heights (low, low) and (high, high) of its two sides.
func _strip(surface: SurfaceTool, a: float, b: float, low_a: float, low_b: float, high_a: float, high_b: float) -> void:
	for row in ROWS:
		var from := float(row) / ROWS
		var to := float(row + 1) / ROWS
		var p := _front(a, lerpf(low_a, high_a, from))
		var q := _front(b, lerpf(low_b, high_b, from))
		var r := _front(b, lerpf(low_b, high_b, to))
		var s := _front(a, lerpf(low_a, high_a, to))
		_tri(surface, p, q, r, Vector3.RIGHT)
		_tri(surface, p, r, s, Vector3.RIGHT)


func _rear(dz: float, height: float) -> Vector3:
	return _face + Vector3(-BACK, height, dz * 1.1)


func _ridge(dz: float) -> Vector3:
	return _face + Vector3(-BACK * 0.5, _top(dz) + 0.5 + sin(dz * 4.1) * 0.7, dz * 1.05)


## The top of one column, over the ridge to the back, and the back under it.
func _cap(surface: SurfaceTool, a: float, b: float) -> void:
	var front_a := _front(a, _top(a))
	var front_b := _front(b, _top(b))
	var rear_a := _rear(a, _top(a) * 0.8)
	var rear_b := _rear(b, _top(b) * 0.8)
	for quad: Array in [[front_a, front_b, _ridge(b), _ridge(a)], [_ridge(a), _ridge(b), rear_b, rear_a]]:
		_tri(surface, quad[0], quad[1], quad[2], Vector3.UP)
		_tri(surface, quad[0], quad[2], quad[3], Vector3.UP)
	_tri(surface, rear_a, rear_b, _rear(b, 0.0), Vector3.LEFT)
	_tri(surface, rear_a, _rear(b, 0.0), _rear(a, 0.0), Vector3.LEFT)


## One end of the block, from its face to its back.
func _flank(surface: SurfaceTool, dz: float, side: float) -> void:
	var facing := Vector3(0.0, 0.0, side)
	for row in ROWS:
		var from := float(row) / ROWS
		var to := float(row + 1) / ROWS
		var p := _front(dz, _top(dz) * from)
		var q := _rear(dz, _top(dz) * 0.8 * from)
		var r := _rear(dz, _top(dz) * 0.8 * to)
		var s := _front(dz, _top(dz) * to)
		_tri(surface, p, q, r, facing)
		_tri(surface, p, r, s, facing)
	_tri(surface, _front(dz, _top(dz)), _ridge(dz), _rear(dz, _top(dz) * 0.8), facing)


func _arch_height(dz: float) -> float:
	return SPRING + sqrt(maxf(HALF * HALF - dz * dz, 0.0))


## The walls, floor and vault of the way through.
func _passage() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deep := Vector3(-DEPTH, 0.0, 0.0)
	var outline: Array[Vector3] = [_face + Vector3(0.0, FLOOR, -HALF)]
	for dz: float in [-1.7, -1.2, -0.6, 0.0, 0.6, 1.2, 1.7]:
		outline.append(_face + Vector3(0.0, _arch_height(dz), dz))
	outline.append(_face + Vector3(0.0, FLOOR, HALF))
	var centre := _face + Vector3(0.0, (FLOOR + SPRING) * 0.5, 0.0)
	for i in outline.size():
		var from := outline[i]
		var to := outline[(i + 1) % outline.size()]
		var inward := centre - (from + to) * 0.5
		inward.x = 0.0
		_tri(surface, from, to, to + deep, inward)
		_tri(surface, from, to + deep, from + deep, inward)
	add(surface.commit(), toon(Color(0.12, 0.17, 0.27), 0.2, STONE_TEXTURE), Transform3D())


func _portal() -> void:
	var disc := QuadMesh.new()
	disc.size = Vector2(5.6, 6.8)
	var swirl := ShaderMaterial.new()
	swirl.shader = PORTAL
	add(disc, swirl, Transform3D(Basis(Vector3.UP, PI / 2.0), _face + Vector3(-DEPTH + 0.08, 5.5, 0.0)))


## A spike of ice hanging from at.
func _icicle(at: Vector3, long: float, width := 0.11) -> void:
	add(prism(5, width, width * 0.7, long * 0.3, long * 0.7), shine(FROST, 0.75), Transform3D(Basis(Vector3.RIGHT, PI), at))


## The carved stones round the mouth of the passage, each with a rune, and a brass ring outside them.
func _arch() -> void:
	var rune := shine(FROST, 1.3)
	var brass := toon(BRASS, 0.45)
	var out := HALF + 0.38
	for side: float in [-1.0, 1.0]:
		var y := FLOOR
		for i in 4:
			var tall := (SPRING - FLOOR) / 4.0
			var wide := 0.76 if i % 2 == 0 else 0.94
			box(Vector3(0.95, tall - 0.04, wide), _face + Vector3(0.12, y + tall * 0.5, side * (HALF + wide * 0.5)),
					toon(CARVED if i % 2 == 0 else CARVED_DARK, 0.3, STONE_TEXTURE))
			box(Vector3(0.06, 0.28, 0.09), _face + Vector3(0.62, y + tall * 0.5, side * out), rune)
			y += tall
	var stones := 9
	for i in stones:
		var angle := PI * (i + 0.5) / stones
		var turn := Basis(Vector3.RIGHT, PI / 2.0 - angle)
		var spoke := Vector3(0.0, sin(angle), cos(angle))
		var key := i == stones / 2
		var block_mesh := BoxMesh.new()
		block_mesh.size = Vector3(1.15, 1.05, 0.74) if key else Vector3(0.95, 0.78, PI * out / stones - 0.04)
		add(block_mesh, toon(CARVED if i % 2 == 0 else CARVED_DARK, 0.3, STONE_TEXTURE),
				Transform3D(turn, _face + Vector3(0.12, SPRING, 0.0) + spoke * (out + (0.1 if key else 0.0))))
		var mark := BoxMesh.new()
		mark.size = Vector3(0.06, 0.3, 0.09)
		if not key:
			add(mark, rune, Transform3D(turn, _face + Vector3(0.62, SPRING, 0.0) + spoke * out))
		var from := PI * i / stones
		var to := PI * (i + 1) / stones
		var ring := _face + Vector3(0.45, SPRING, 0.0)
		rod(ring + Vector3(0.0, sin(from), cos(from)) * (out + 0.5), ring + Vector3(0.0, sin(to), cos(to)) * (out + 0.5),
				0.11, 0.11, brass)
		_icicle(_face + Vector3(0.45, SPRING, 0.0) + spoke * (HALF + 0.08), rng.randf_range(0.3, 0.75))
	# The keystone's plate and the shard set in it.
	var key_at := _face + Vector3(0.72, SPRING + out + 0.1, 0.0)
	rod(key_at, key_at + Vector3(0.14, 0.0, 0.0), 0.44, 0.36, brass)
	add(prism(4, 0.02, 0.24, 0.34, 0.4), rune, Transform3D(Basis(), key_at + Vector3(0.22, -0.36, 0.0)))


func _pillar(side: float) -> void:
	var carved := toon(CARVED, 0.3, STONE_TEXTURE)
	var dark := toon(CARVED_DARK, 0.3, STONE_TEXTURE)
	var brass := toon(BRASS, 0.45)
	var foot := _face + Vector3(0.55, 0.0, side * 3.2)
	box(Vector3(1.6, 1.0, 1.6), foot + Vector3.UP * 0.5, dark)
	box(Vector3(1.35, 0.35, 1.35), foot + Vector3.UP * 1.17, carved)
	box(Vector3(1.05, 6.3, 1.05), foot + Vector3.UP * 4.5, carved)
	for height: float in [1.55, 4.4, 7.3]:
		box(Vector3(1.18, 0.2, 1.18), foot + Vector3.UP * height, brass)
	box(Vector3(1.35, 0.35, 1.35), foot + Vector3.UP * 7.82, carved)
	box(Vector3(1.65, 0.6, 1.65), foot + Vector3.UP * 8.29, dark)
	# A column of runes up the front and the outer side.
	for i in 5:
		var height := 2.2 + i * 0.95
		box(Vector3(0.05, 0.55, 0.16), foot + Vector3(0.54, height, 0.0), shine(FROST, 1.1))
		box(Vector3(0.16, 0.55, 0.05), foot + Vector3(0.0, height, side * 0.54), shine(FROST, 1.1))
	crystals(foot + Vector3.UP * 9.5, 0.75, FROST, 0.4)
	box(Vector3(0.9, 0.12, 0.9), foot + Vector3.UP * 9.55, toon(SNOW, 0.2))
	for i in 4:
		_icicle(foot + Vector3(0.82, 8.05, -0.55 + i * 0.37), rng.randf_range(0.25, 0.7))
	# Ice grown round the foot.
	crystals(foot + Vector3(0.9, 0.0, side * 0.9), 0.55, FROST, 0.6)


## The beam over the arch, from pillar to pillar.
func _lintel() -> void:
	var at := _face + Vector3(0.35, 8.95, 0.0)
	box(Vector3(1.2, 0.8, 7.4), at, toon(CARVED, 0.3, STONE_TEXTURE))
	box(Vector3(1.34, 0.18, 7.5), at + Vector3.UP * 0.45, toon(CARVED_DARK, 0.3, STONE_TEXTURE))
	box(Vector3(0.08, 0.14, 7.3), at + Vector3(0.62, 0.0, 0.0), toon(BRASS, 0.45))
	box(Vector3(1.24, 0.14, 7.2), at + Vector3(-0.05, 0.6, 0.0), toon(SNOW, 0.2))
	for i in 13:
		var z := -3.0 + i * 0.5
		if absf(z) > 0.7 and absf(z) < 2.3:
			_icicle(at + Vector3(0.55, -0.4, z), rng.randf_range(0.25, 0.8), 0.09)


## Eight steps and a landing between two stepped walls, with a cold fire at the foot of each.
func _stair() -> void:
	var foot := _face.x + 5.6
	for i in 8:
		var rise := (i + 1) * FLOOR / 8.0
		var x := foot - i * 0.6
		box(Vector3(0.62, rise, 3.2), Vector3(x, rise * 0.5, _face.z),
				toon(CARVED_DARK.darkened(rng.randf_range(0.0, 0.2)), 0.2, STONE_TEXTURE))
		box(Vector3(0.14, 0.1, 3.2), Vector3(x + 0.27, rise, _face.z), toon(CARVED, 0.3, STONE_TEXTURE))
		for side: float in [-1.0, 1.0]:
			var wall := Vector3(x, 0.0, _face.z + side * 1.86)
			box(Vector3(0.62, rise + 0.5, 0.5), wall + Vector3.UP * (rise + 0.5) * 0.5, toon(CARVED_DARK, 0.25, STONE_TEXTURE))
			box(Vector3(0.66, 0.14, 0.64), wall + Vector3.UP * (rise + 0.55), toon(CARVED, 0.3, STONE_TEXTURE))
	box(Vector3(1.4, FLOOR, 3.2), Vector3(_face.x + 0.6, FLOOR * 0.5, _face.z), toon(CARVED_DARK, 0.2, STONE_TEXTURE))
	for side: float in [-1.0, 1.0]:
		box(Vector3(1.4, FLOOR + 0.5, 0.5), Vector3(_face.x + 0.6, (FLOOR + 0.5) * 0.5, _face.z + side * 1.86),
				toon(CARVED_DARK, 0.25, STONE_TEXTURE))
		var post_at := Vector3(foot + 0.6, 0.0, _face.z + side * 1.86)
		box(Vector3(0.7, 1.3, 0.7), post_at + Vector3.UP * 0.65, toon(CARVED, 0.3, STONE_TEXTURE))
		post(7, 0.26, 0.46, 0.3, post_at + Vector3.UP * 1.3, toon(BRASS, 0.45))
		for i in 2:
			var tall := 0.95 - i * 0.35
			var fire := ShaderMaterial.new()
			fire.shader = FLAME
			fire.set_shader_parameter(&"height", tall)
			fire.set_shader_parameter(&"sway", 0.1)
			fire.set_shader_parameter(&"foot", DEEP_BLUE.lightened(0.2))
			fire.set_shader_parameter(&"head", FROST.lightened(0.5))
			add(prism(7, 0.22, 0.3, tall * 0.3, tall * 0.7), fire,
					Transform3D(Basis(), post_at + Vector3(i * 0.08, 1.55, i * -0.1)))
		glow(post_at, 3.0, FROST, 0.5)


## Fallen rock round the block, snow on its ledges and the cold coming out of it.
func _dressing() -> void:
	var rocks: Array[String] = ["nature/rock_tallA", "nature/rock_tallH", "nature/rock_tallE", "nature/rock_largeD"]
	# (in front of the face, along z, height up, size)
	for spot: Array in [[-0.5, -6.0, -0.3, 3.6], [-0.9, -8.2, -0.3, 5.2], [-3.5, -9.4, -0.4, 6.0], [-6.5, -9.0, -0.4, 5.0],
			[-0.5, 6.0, -0.3, 3.2], [-1.0, 8.3, -0.3, 4.8], [-3.6, 9.5, -0.4, 6.4], [-6.6, 8.8, -0.4, 4.6],
			[0.0, -5.0, -0.2, 1.8], [0.1, 4.9, -0.2, 1.6], [-4.0, -5.0, 9.0, 3.4], [-5.0, 2.0, 10.6, 3.8],
			[-3.5, 6.0, 8.2, 3.0]]:
		var at := _face + Vector3(spot[0], spot[2], spot[1])
		var cold: bool = absf(spot[1]) < 5.5 and spot[2] < 1.0
		model(rocks[rng.randi() % rocks.size()], at, spot[3], rng.randf() * TAU,
				Color(0.32, 0.4, 0.52) if cold else BASALT_ROCK)
	for side: float in [-1.0, 1.0]:
		crystals(_face + Vector3(1.4, 0.0, side * 5.6), 0.8, FROST, 0.7)
		# Drifts banked against the rock.
		for drift: Array in [[0.5, 4.6, 1.3], [1.5, 2.9, 0.8]]:
			add(prism(7, drift[2], drift[2] * 0.25, 0.22), toon(SNOW, 0.15),
					Transform3D(Basis(), _face + Vector3(drift[0], 0.0, side * drift[1])))
	for i in 10:
		var at := _face + Vector3(rng.randf_range(2.6, 7.0), 0.0, (1.0 if i % 2 == 0 else -1.0) * rng.randf_range(2.5, 3.4))
		add(prism(6, 0.2, 0.13, 0.26, rng.randf_range(0.2, 0.55)), shine(FROST, 0.7),
				Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at))
	glow(_face + Vector3(5.0, 0.0, 0.0), 7.0, FROST, 0.55)
	lamp(_face + Vector3(2.2, 5.6, 0.0), FROST, 1.7, 11.0)
	motes(_face + Vector3(0.9, 4.6, 0.0), Vector3(0.8, 1.2, 1.4), 40, Color(0.75, 0.9, 1.0), 0.3, 0.08)
