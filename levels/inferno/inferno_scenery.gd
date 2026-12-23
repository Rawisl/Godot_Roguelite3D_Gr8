@tool
extends "res://levels/inferno/inferno_kit.gd"
## The field the dwarves lost: an open ash plain with no edge in sight, two trenches the enemy comes
## down, the broken-off boiler of their war engine lying between them, a toppled crucible, volcanoes
## on the horizon and the black gate to the demon realm in the east. inferno_decor.gd strews what
## was left on it.

const ASH := preload("res://levels/inferno/inferno_ash.gdshader")
const LAVA := preload("res://levels/inferno/inferno_lava.gdshader")
const PORTAL := preload("res://levels/cave/cave_portal.gdshader")
const FLAME := preload("res://levels/cave/cave_flame.gdshader")
const DecorScript := preload("res://levels/inferno/inferno_decor.gd")
const TerrainScript := preload("res://levels/inferno/inferno_terrain.gd")

## How far the commander may go, as (x, z). The ash goes on past it.
const OUTLINE: Array[Vector2] = [Vector2(-54, -14), Vector2(-46, -21), Vector2(-30, -23.5), Vector2(-14, -26),
		Vector2(8, -26), Vector2(30, -26), Vector2(44, -23), Vector2(47, -8), Vector2(47, 8), Vector2(44, 23),
		Vector2(30, 26), Vector2(8, 26), Vector2(-14, 26), Vector2(-30, 23.5), Vector2(-46, 21), Vector2(-54, 14)]
## The two trenches, from where the enemy comes out to the gate. The level's lane curves run through
## the same points.
const LANE_NORTH: Array[Vector2] = [Vector2(39, -15), Vector2(24, -14.5), Vector2(10, -10.5), Vector2(-3, -3), Vector2(-16.9, 0)]
const LANE_SOUTH: Array[Vector2] = [Vector2(39, 15), Vector2(24, 14.5), Vector2(10, 10.5), Vector2(-3, 3), Vector2(-16.9, 0)]
## The ground the fallen boiler takes: nothing walks there.
const WRECK: Array[Vector2] = [Vector2(11.5, 0), Vector2(15.5, -5), Vector2(29, -6.2), Vector2(34.5, -2.5),
		Vector2(34.5, 2.5), Vector2(28, 6), Vector2(16, 5.2)]
const GATE := Vector3(52.0, 0.0, 0.0)
const BASALT := Color(0.2, 0.155, 0.15)
const OBSIDIAN := Color(0.13, 0.09, 0.11)
const HULL := Color(0.22, 0.19, 0.2)
const RUST := Color(0.36, 0.19, 0.12)
const BRASS := Color(0.62, 0.43, 0.18)
const BONE_TINT := Color(0.72, 0.64, 0.54)
const EMBER := Color(1.0, 0.42, 0.07)
const RED := Color(1.0, 0.16, 0.06)


func outline() -> Array[Vector2]:
	return OUTLINE


## The fallen boiler and the footings of the two stone throwers.
func holes() -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = [PackedVector2Array(WRECK)]
	for site: Vector3 in DecorScript.CATAPULT_SITES:
		var at := Vector2(site.x, site.z)
		# Round the thrower's body, eight-sided.
		var ring := PackedVector2Array()
		for i in 8:
			ring.append(at + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * 2.25)
		found.append(ring)
	return found


func build() -> void:
	rng.seed = 6661
	var terrain := TerrainScript.new()
	add_child(terrain)
	terrain.build(PackedVector2Array(OUTLINE), _ash())
	_wreck()
	_boundary()
	_crucible()
	_demon_gate()
	var decor := DecorScript.new()
	add_child(decor)
	decor.build(PackedVector2Array(WRECK), PackedVector2Array(OUTLINE), [LANE_NORTH, LANE_SOUTH])
	glows.append_array(decor.glows)
	# The wreck, the stakes and the gate are hundreds of small parts: one mesh per material and patch.
	join(self, 24.0)
	motes(Vector3(0.0, 1.0, 0.0), Vector3(48.0, 3.0, 30.0), 220, Color(1.0, 0.5, 0.14), 0.7)
	# Grey flakes of ash hanging in the air.
	motes(Vector3(0.0, 5.0, 0.0), Vector3(50.0, 4.0, 30.0), 200, Color(0.42, 0.34, 0.32), 0.15, 0.09)


## The ash itself, for the land the terrain lays.
func _ash() -> Material:
	var ash := ShaderMaterial.new()
	ash.shader = ASH
	ash.set_shader_parameter(&"grain_map", GRAIN)
	var segments := PackedVector4Array()
	for lane: Array[Vector2] in [LANE_NORTH, LANE_SOUTH]:
		for i in lane.size() - 1:
			segments.append(Vector4(lane[i].x, lane[i].y, lane[i + 1].x, lane[i + 1].y))
	ash.set_shader_parameter(&"lane_count", segments.size())
	segments.resize(12)
	ash.set_shader_parameter(&"lane_segments", segments)
	rock_materials.append(ash)
	return ash


## A riveted drum lying along from `from` to `to`, banded in brass.
func _drum(from: Vector3, to: Vector3, radius: float, material: Material, parent: Node3D = self) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD).normalized()
	var turn := Basis(side, up, side.cross(up))
	var length := from.distance_to(to)
	add(prism(10, radius, radius, length), material, Transform3D(turn, from), parent)
	# The prism's ends are open: plate them.
	for end: Vector3 in [from, to]:
		add(prism(10, radius * 0.97, radius * 0.97, 0.12), material, Transform3D(turn, end - up * 0.06), parent)
	var brass := toon(BRASS, 0.4)
	var bands := int(length / 2.2) + 1
	for i in bands + 1:
		var at := from.lerp(to, float(i) / bands)
		add(prism(10, radius + 0.1, radius + 0.1, 0.26), brass, Transform3D(turn, at - up * 0.13), parent)


func _gear(at: Vector3, radius: float, turn: Basis, material: Material) -> void:
	var teeth := 12
	for i in teeth:
		var a := Vector2.from_angle(TAU * i / teeth)
		var b := Vector2.from_angle(TAU * (i + 1) / teeth)
		rod(at + turn * Vector3(a.x * radius, a.y * radius, 0.0), at + turn * Vector3(b.x * radius, b.y * radius, 0.0),
				radius * 0.13, radius * 0.13, material)
		rod(at + turn * Vector3(a.x * radius, a.y * radius, 0.0),
				at + turn * Vector3(a.x * radius * 1.28, a.y * radius * 1.28, 0.0), radius * 0.12, radius * 0.07, material)
		if i % 2 == 0:
			rod(at, at + turn * Vector3(a.x * radius, a.y * radius, 0.0), radius * 0.09, radius * 0.07, material)
	rod(at - turn.z * 0.4, at + turn.z * 0.4, radius * 0.25, radius * 0.25, toon(BRASS, 0.4))


## The engine's boiler, torn off and lying in the middle of the field, its firebox still alight.
func _wreck() -> void:
	var iron := toon(HULL, 0.45)
	var rust := toon(RUST, 0.3)
	_drum(Vector3(15.5, 1.5, 0.3), Vector3(27.0, 1.5, -0.3), 1.8, iron)
	# The torn front glows.
	add(prism(10, 1.35, 1.35, 0.16), shine(Color(1.0, 0.34, 0.04), 1.6),
			Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(15.4, 1.5, 0.3)))
	glow(Vector3(13.5, 0.0, 0.3), 5.0, EMBER, 0.7)
	lamp(Vector3(13.5, 2.0, 0.3), Color(1.0, 0.45, 0.12), 1.5, 8.0)
	motes(Vector3(15.0, 2.0, 0.3), Vector3(0.4, 0.8, 0.8), 30, Color(1.0, 0.6, 0.2), 1.3, 0.1)
	_gear(Vector3(30.5, 1.6, -2.6), 2.4, Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.35), rust)
	_gear(Vector3(31.0, 0.3, 2.6), 1.6, Basis(Vector3.RIGHT, PI / 2.0), iron)
	_drum(Vector3(19.0, 0.6, 3.8), Vector3(25.5, 0.6, 4.6), 0.75, rust)
	# Track links unspooled along its side.
	for i in 18:
		var t := i / 17.0
		var at := Vector3(16.0 + t * 13.0, 0.16, -4.0 - sin(t * PI * 1.4) * 1.2)
		box(Vector3(0.6, 0.22, 1.2), at, iron, sin(t * 7.0) * 0.35)
		box(Vector3(0.2, 0.16, 1.4), at + Vector3.UP * 0.18, rust, sin(t * 7.0) * 0.35)
	var rubble := toon(BASALT, 0.2, STONE_TEXTURE)
	for i in 40:
		var at := Vector3(rng.randf_range(13.0, 33.0), 0.0, rng.randf_range(-4.6, 4.6))
		if absf(at.z) < 2.2 and at.x > 15.0 and at.x < 27.0:
			continue
		stone("Stone_mid_%03d" % rng.randi_range(1, 10), at, rng.randf_range(0.5, 1.5), rng.randf_range(0.3, 0.9),
				rubble, rng.randf() * TAU)
	for i in WRECK.size():
		var from := WRECK[i]
		var to := WRECK[(i + 1) % WRECK.size()]
		var middle := (from + to) * 0.5
		block(Vector3(from.distance_to(to) + 0.2, 2.2, 0.4), Vector3(middle.x, 1.1, middle.y), -(to - from).angle())
	# Rock the drum ploughed up, and the barrels of its guns.
	for spot: Array in [[Vector3(13.0, -0.2, -2.8), 1.7], [Vector3(13.6, -0.2, 3.2), 1.4], [Vector3(29.0, -0.2, 3.6), 2.0],
			[Vector3(33.0, -0.2, 0.4), 1.6], [Vector3(24.0, -0.2, -5.0), 1.2]]:
		model("castle/rocks-large", spot[0], spot[1], rng.randf() * TAU, Color(0.42, 0.3, 0.28))
	model("pirate/cannon", Vector3(21.0, 2.7, -0.1), 1.7, PI / 2.0 + 0.2, CHARRED, self, 0.0)
	model("pirate/cannon", Vector3(28.6, 0.0, 1.6), 1.5, 2.4, CHARRED, self, 0.5)


## What marks how far one can go: barricades of crossed stakes, with gaps.
func _boundary() -> void:
	var wood := toon(Color(0.17, 0.115, 0.09), 0.2)
	var tip := toon(Color(0.42, 0.36, 0.33), 0.4)
	for i in OUTLINE.size():
		var from := OUTLINE[i]
		var to := OUTLINE[(i + 1) % OUTLINE.size()]
		if from.x < -30.0 and to.x < -30.0 and absf(from.y - to.y) > 20.0:
			continue
		var length := from.distance_to(to)
		var along := (to - from) / length
		var out := along.orthogonal()
		var step := 1.4
		var at_length := 0.0
		while at_length < length:
			at_length += 4.4 if rng.randf() < 0.12 else step
			var spot := from + along * minf(at_length, length) + out * rng.randf_range(0.0, 0.8)
			var at := Vector3(spot.x, 0.0, spot.y)
			var across := Vector3(out.x, 0.0, out.y)
			var run := Vector3(along.x, 0.0, along.y)
			rod(at - run * 0.7 + Vector3.UP * 0.55, at + run * 0.7 + Vector3.UP * 0.55, 0.11, 0.11, wood, self, 4)
			for k: float in [-0.45, 0.0, 0.45]:
				for side: float in [-1.0, 1.0]:
					var foot := at + run * k - across * side * 0.6
					var top := at + run * k + across * side * 0.6 + Vector3.UP * rng.randf_range(1.0, 1.35)
					rod(foot, top, 0.07, 0.06, wood, self, 4)
					rod(top, top + (top - foot).normalized() * 0.3, 0.06, 0.0, tip, self, 4)


## A foundry crucible thrown off its gantry beyond the north barricade, its melt run out on the ash.
func _crucible() -> void:
	var iron := toon(HULL, 0.45)
	var rust := toon(RUST, 0.3)
	var at := Vector3(14.0, 0.0, -33.0)
	var tip := Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, -1.15)
	add(prism(10, 2.6, 3.8, 5.0), iron, Transform3D(tip, at + Vector3(-2.0, 2.6, 0.0)))
	add(prism(10, 3.9, 3.9, 0.45), toon(BRASS, 0.4), Transform3D(tip, at + Vector3(-2.0, 2.6, 0.0) + tip.y * 4.8))
	add(prism(10, 3.7, 3.7, 0.1), shine(Color(1.0, 0.4, 0.05), 1.4),
			Transform3D(tip, at + Vector3(-2.0, 2.6, 0.0) + tip.y * 5.02))
	for side: float in [-1.0, 1.0]:
		rod(at + Vector3(-7.0, 0.0, side * 5.0), at + Vector3(-4.0, 9.0, side * 3.2), 0.5, 0.35, rust)
	rod(at + Vector3(-4.0, 9.0, -3.2), at + Vector3(-4.0, 9.0, 3.2), 0.35, 0.35, rust)
	var melt := ShaderMaterial.new()
	melt.shader = LAVA
	melt.set_shader_parameter(&"scale", 0.55)
	melt.set_shader_parameter(&"fade_from", 500.0)
	melt.set_shader_parameter(&"fade_to", 501.0)
	for i in 5:
		var pool := at + Vector3(3.0 + i * 3.0, 0.03 + i * 0.002, sin(i * 1.7) * 1.6)
		add(prism(11, 2.8 - i * 0.35, 2.7 - i * 0.35, 0.03), melt, Transform3D(Basis(), pool))
		add(prism(11, 2.7 - i * 0.35, 0.01, 0.001), melt, Transform3D(Basis(), pool + Vector3.UP * 0.031))
	glow(at + Vector3(7.0, 0.0, 0.0), 14.0, EMBER, 0.75)
	motes(at + Vector3(6.0, 0.5, 0.0), Vector3(6.0, 0.3, 2.0), 40, Color(1.0, 0.6, 0.18), 1.4, 0.14)


## The black gate far in the east, past the field: the way on to the demon realm.
func _demon_gate() -> void:
	var black := toon(OBSIDIAN, 0.35, STONE_TEXTURE)
	var iron := toon(HULL, 0.5)
	var ivory := toon(BONE_TINT, 0.25)
	for side: float in [-1.0, 1.0]:
		var foot := GATE + Vector3(0.6, 0.0, side * 5.6)
		var width := 3.0
		var height := 0.0
		for i in 4:
			var tall := 2.3 - i * 0.15
			box(Vector3(width, tall, width), foot + Vector3.UP * (height + tall * 0.5), black, rng.randf_range(-0.08, 0.08))
			box(Vector3(width + 0.25, 0.22, width + 0.25), foot + Vector3.UP * (height + tall), iron)
			height += tall
			width -= 0.45
		post(4, width * 0.7, 0.05, 1.8, foot + Vector3.UP * height, black)
		var last := foot + Vector3(0.0, height - 0.8, side * 0.6)
		for i in range(1, 6):
			var t := i / 5.0
			var next := foot + Vector3(-0.5 * t, height - 0.8 + 3.0 * t * t, side * (0.6 + 2.4 * sin(t * PI * 0.55)))
			rod(last, next, lerpf(0.55, 0.05, (i - 1) / 5.0), lerpf(0.55, 0.05, t), ivory)
			last = next
		_brazier(GATE + Vector3(-3.4, 0.0, side * 4.2))
		# Broken rock heaped at each pylon and spikes of black stone along the road to it.
		model("castle/rocks-large", foot + Vector3(-0.9, -0.2, side * 1.2), 2.6, side * 0.8, Color(0.3, 0.2, 0.2))
		model("castle/rocks-small", foot + Vector3(1.4, -0.2, side * 2.6), 2.4, side * 2.0, Color(0.3, 0.2, 0.2))
		for i in 3:
			model("graveyard/pillar-obelisk", GATE + Vector3(-5.6 - i * 0.4, -0.2, side * (6.6 + i * 2.3)), 4.2 - i * 0.8,
					side * 0.3, Color(0.26, 0.18, 0.19))
	var last := GATE + Vector3(0.6, 6.0, -4.4)
	for i in range(1, 11):
		var t := i / 10.0
		var next := GATE + Vector3(0.6, 6.0 + sin(t * PI) * 2.6, lerpf(-4.4, 4.4, t))
		rod(last, next, 0.6, 0.6, black)
		last = next
	kit("halloween/skull", GATE + Vector3(0.0, 8.3, 0.0), 2.8, -PI / 2.0, self, BONE_TINT)
	var disc := QuadMesh.new()
	disc.size = Vector2(8.2, 8.6)
	var swirl := ShaderMaterial.new()
	swirl.shader = PORTAL
	swirl.set_shader_parameter(&"core", Color(0.05, 0.0, 0.0))
	swirl.set_shader_parameter(&"arm", Color(0.75, 0.1, 0.03))
	swirl.set_shader_parameter(&"rim", Color(1.0, 0.55, 0.12))
	add(disc, swirl, Transform3D(Basis(Vector3.UP, -PI / 2.0), GATE + Vector3(1.0, 3.9, 0.0)))
	glow(GATE + Vector3(-2.5, 0.0, 0.0), 11.0, RED, 0.85)
	lamp(GATE + Vector3(-2.5, 3.5, 0.0), Color(1.0, 0.28, 0.1), 2.6, 14.0)
	motes(GATE + Vector3(-1.0, 1.0, 0.0), Vector3(1.0, 1.0, 3.0), 60, Color(1.0, 0.35, 0.1), 1.2, 0.13)


func _brazier(at: Vector3) -> void:
	var iron := toon(HULL, 0.5)
	for i in 3:
		var around := Vector2.from_angle(TAU * i / 3.0)
		rod(at + Vector3(around.x * 0.6, 0.0, around.y * 0.6), at + Vector3(around.x * 0.3, 1.2, around.y * 0.3), 0.09, 0.07, iron)
	model("graveyard/fire-basket", at + Vector3.UP * 1.08, 3.0, 0.0, Color(0.55, 0.42, 0.4))
	for i in 3:
		var tall := 1.3 - i * 0.3
		var material := ShaderMaterial.new()
		material.shader = FLAME
		material.set_shader_parameter(&"height", tall)
		material.set_shader_parameter(&"sway", 0.12)
		add(prism(7, 0.3, 0.42, tall * 0.3, tall * 0.7), material,
				Transform3D(Basis(), at + Vector3(sin(i * 2.1) * 0.18, 1.45, cos(i * 2.1) * 0.18)))
	glow(at, 4.0, EMBER, 0.6)
