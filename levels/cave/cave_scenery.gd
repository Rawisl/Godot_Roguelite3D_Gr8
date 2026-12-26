@tool
extends "res://levels/cave/cave_kit.gd"
## The field and what lies round it: a wide rock over the abyss, the cavern's walls, the demon gate
## at its east end, the clawed spots on the cliff edges, and old bones. cave_decor.gd fills the rest.

const PORTAL := preload("res://levels/cave/cave_portal.gdshader")
const ABYSS := preload("res://levels/cave/cave_abyss.gdshader")
const SHAFT := preload("res://levels/cave/cave_shaft.gdshader")
const VaultScript := preload("res://levels/cave/cave_vault.gd")
const DecorScript := preload("res://levels/cave/cave_decor.gd")
## The rock's edge before it is roughened, as (x, z).
const OUTLINE: Array[Vector2] = [Vector2(-54, -14), Vector2(-46, -21), Vector2(-30, -23.5), Vector2(-12, -25.5),
		Vector2(6, -23), Vector2(22, -26), Vector2(36, -22), Vector2(43, -14), Vector2(47, -5), Vector2(47, 5),
		Vector2(43, 14), Vector2(36, 22), Vector2(22, 25.5), Vector2(6, 23), Vector2(-12, 25.5), Vector2(-30, 23.5),
		Vector2(-46, 21), Vector2(-54, 14)]
## Where the Legion climbs up: (x, z) on the edge. All far from the wall.
const CLIMBS: Array[Vector2] = [Vector2(5, -23), Vector2(24, -25.4), Vector2(5, 23), Vector2(24, 25)]
const RIFT := Vector3(43.5, 0.0, 0.0)
const FLOOR_Y := -15.0

## Per climb spot: what lights up when the next wave comes there.
var _warnings: Array[Node3D] = []


func build() -> void:
	rng.seed = 4127
	_abyss()
	_walls()
	_field()
	# What must stand where it stands takes its ground first; the litter fills what is left.
	taken.clear()
	for i in CLIMBS.size():
		_climb_spot(CLIMBS[i])
	_rift()
	var decor := DecorScript.new()
	decor.taken = taken
	add_child(decor)
	decor.build()
	_edge_litter()
	glows.append_array(decor.glows)
	motes(Vector3(0.0, 1.0, 0.0), Vector3(48.0, 4.0, 30.0), 240, Color(0.45, 0.679, 1.0), 0.3)
	_join_still()
	# The editor's camera is a perspective one: a roof there would hide the map being worked on.
	if not Engine.is_editor_hint():
		var vault := VaultScript.new()
		add_child(vault)
		vault.build()


## The loose pieces (stones, bones, cracks) joined as the decor's are: some five hundred meshes drawn
## one by one become about a hundred. Each climb spot's warning is joined on its own, as it shows and
## hides as one; the decor has joined its own already.
func _join_still() -> void:
	var still := Node3D.new()
	add_child(still)
	for child: Node in get_children():
		var loose := child is MeshInstance3D or child.get_class() == "Node3D"
		if loose and child != still and child.get_script() == null and not child in _warnings:
			remove_child(child)
			still.add_child(child)
	join(still, DecorScript.CELL)
	for warning in _warnings:
		join(warning, 1000.0)


## Lights the spots the next wave comes from (indices into CLIMBS).
func warn(spots: Array) -> void:
	for i in _warnings.size():
		_warnings[i].visible = spots.has(i)


func _abyss() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(170.0, 130.0)
	var storm := ShaderMaterial.new()
	storm.shader = ABYSS
	storm.set_shader_parameter(&"cell_noise", CELL_NOISE)
	add(plane, storm, Transform3D(Basis(), Vector3(0.0, FLOOR_Y, 0.0)))


func _field() -> void:
	var points := PackedVector2Array()
	for i in OUTLINE.size():
		var from := OUTLINE[i]
		var to := OUTLINE[(i + 1) % OUTLINE.size()]
		var out := (to - from).normalized().orthogonal()
		var steps := int(ceilf(from.distance_to(to) / 2.6))
		for j in steps:
			var t := float(j) / steps
			points.append(from.lerp(to, t) + out * wobble(t * from.distance_to(to), i * 3.1) * 2.6 * sin(t * PI))
	var material := rock()
	material.set_shader_parameter(&"trail_road", Vector3(-50.0, 44.0, 6.0))
	slab(points, 13.0, 0.13, material).layers = GROUND_LAYER


## The cavern's sides, rising out of the abyss in an oval round the field. Tall away from the camera,
## sunk below the field on the camera's side.
func _walls() -> void:
	var near_rock := toon(Color(0.17, 0.239, 0.32), 0.18, STONE_TEXTURE)
	var far_rock := toon(Color(0.13, 0.185, 0.25), 0.14, STONE_TEXTURE)
	var toward_camera := Vector2(-0.56, 0.83)
	var centre := Vector2(-3.0, 0.0)
	for row in 2:
		var radius := Vector2(63.0 + row * 9.0, 39.0 + row * 8.0)
		var count := 52 + row * 8
		for i in count:
			var angle := TAU * (i + row * 0.5) / count
			var direction := Vector2.from_angle(angle)
			var near := smoothstep(-0.25, 0.65, direction.dot(toward_camera))
			var top := lerpf(9.0 + row * 7.0, -5.0 + row * 2.0, near) + rng.randf_range(-2.5, 2.5)
			var at := centre + direction * radius + direction * rng.randf_range(-1.5, 2.0)
			stone("Stone_big_%03d" % rng.randi_range(1, 10), Vector3(at.x, FLOOR_Y, at.y),
					rng.randf_range(8.0, 11.0), top - FLOOR_Y, near_rock if row == 0 else far_rock, rng.randf() * TAU)
	# Outcrops with crystals in the gap, on the far side.
	for at: Vector2 in [Vector2(-42, -32), Vector2(-20, -34), Vector2(2, -32), Vector2(28, -34), Vector2(50, -24), Vector2(55, 6)]:
		var foot := Vector3(at.x, rng.randf_range(-4.0, 0.0), at.y)
		slab(round_outline(2.4, 9, 1.5, at.x), 9.0, 0.75, rock(), foot)
		crystals(foot, rng.randf_range(1.6, 2.6), VIOLET if rng.randf() < 0.7 else MAGENTA, 1.1)


## Bones, rubble and crystals along the edges; the field itself stays open.
func _edge_litter() -> void:
	var rubble := toon(Color(0.25, 0.324, 0.42), 0.22, STONE_TEXTURE)
	var count := 0
	for i in OUTLINE.size():
		var from := OUTLINE[i]
		var to := OUTLINE[(i + 1) % OUTLINE.size()]
		var inward := (to - from).normalized().orthogonal() * -1.0
		for j in int(from.distance_to(to) / 2.2):
			count += 1
			var spot := from.lerp(to, (j + rng.randf()) * 2.2 / from.distance_to(to)) + inward * rng.randf_range(1.0, 2.8)
			if _near_climb(spot) or (spot.x > 38.0 and absf(spot.y) < 9.0) or absf(spot.x + 20.0) < 5.0:
				continue
			var at := Vector3(spot.x, 0.0, spot.y)
			if not claim(at, 0.9):
				continue
			match count % 9:
				0, 4:
					stone("Stone_mid_%03d" % rng.randi_range(1, 10), at, rng.randf_range(1.0, 1.8),
							rng.randf_range(0.5, 1.2), rubble, rng.randf() * TAU)
				1:
					kit("halloween/skull", at, rng.randf_range(0.5, 0.7), rng.randf() * TAU, self, BONE)
					for k in 2:
						kit("halloween/bone_%s" % "ABC"[rng.randi() % 3],
								at + Vector3(rng.randf_range(-0.8, 0.8), 0.05, rng.randf_range(-0.8, 0.8)),
								rng.randf_range(0.9, 1.4), rng.randf() * TAU, self, BONE)
				2, 6:
					for k in rng.randi_range(3, 5):
						stone("Stone_lit_%03d" % rng.randi_range(1, 20),
								at + Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(-0.8, 0.8)),
								rng.randf_range(0.25, 0.55), rng.randf_range(0.15, 0.35), rubble, rng.randf() * TAU)
				3:
					var height := rng.randf_range(0.8, 1.9)
					post(5, height * 0.24, height * 0.1, height * 0.75, at, toon(Color(0.17, 0.239, 0.32), 0.25), height * 0.3)
				5:
					if count % 27 == 5:
						crystals(at, rng.randf_range(0.7, 1.1), VIOLET, 0.8)
				7:
					if count % 2 == 0:
						kit("halloween/gravemarker_A", at, 0.9, rng.randf_range(-0.6, 0.6))
					else:
						kit("dungeon/sword_shield_broken", at + Vector3.UP * 0.4, 0.6, rng.randf() * TAU)


func _near_climb(spot: Vector2) -> bool:
	for climb in CLIMBS:
		if spot.distance_to(climb) < 5.5:
			return true
	return false


## A broken lip the dead have clawed over: cracks running in from the edge, bones, and the warning
## (brighter cracks and a shaft of blue light) that shows the next wave comes this way.
func _climb_spot(climb: Vector2) -> void:
	var at := Vector3(climb.x, 0.0, climb.y)
	var inward := Vector3(0.0, 0.0, -signf(climb.y))
	var warning := Node3D.new()
	add_child(warning)
	_warnings.append(warning)
	for i in 7:
		var heading := inward.rotated(Vector3.UP, (i - 3) * 0.33 + rng.randf_range(-0.1, 0.1))
		var from := at + Vector3((i - 3) * 0.45, 0.025, 0.0)
		for j in 4:
			var bend := heading.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
			var to := from + bend * rng.randf_range(0.7, 1.3)
			var middle := from.lerp(to, 0.5)
			var yaw := atan2(bend.x, bend.z)
			box(Vector3(0.16 - j * 0.03, 0.02, from.distance_to(to)), middle, shine(VIOLET, 0.45), yaw)
			box(Vector3(0.36 - j * 0.07, 0.02, from.distance_to(to)), middle + Vector3.UP * 0.02, shine(MAGENTA, 2.2), yaw, warning)
			from = to
	for i in 9:
		var spot := at + Vector3(rng.randf_range(-4.0, 4.0), 0.0, inward.z * rng.randf_range(-0.6, 1.4))
		if not claim(spot, 0.6):
			continue
		if i < 3:
			stone("Stone_mid_%03d" % rng.randi_range(1, 10), spot, rng.randf_range(0.7, 1.2), rng.randf_range(0.3, 0.7),
					toon(Color(0.25, 0.324, 0.42), 0.22, STONE_TEXTURE), rng.randf() * TAU)
		else:
			kit("halloween/bone_%s" % "ABC"[rng.randi() % 3], spot + Vector3.UP * 0.05, rng.randf_range(1.0, 1.6),
					rng.randf() * TAU, self, BONE)
	var pillar := CylinderMesh.new()
	pillar.top_radius = 2.8
	pillar.bottom_radius = 3.4
	pillar.height = 16.0
	pillar.radial_segments = 24
	pillar.rings = 6
	pillar.cap_top = false
	pillar.cap_bottom = false
	var light := ShaderMaterial.new()
	light.shader = SHAFT
	light.set_shader_parameter(&"light", MAGENTA)
	light.set_shader_parameter(&"strength", 0.16)
	var surface := SurfaceTool.new()
	surface.append_from(pillar, 0, Transform3D(Basis(), Vector3(0.0, pillar.height * 0.5, 0.0)))
	add(surface.commit(), light, Transform3D(Basis(), at + Vector3.DOWN * 3.0), warning)
	warning.visible = false
	glow(at + inward * 1.5, 4.5, VIOLET, 0.5)


## The demon gate at the field's east end, in a cage of ribs: where the bosses come from.
func _rift() -> void:
	var cliff := toon(Color(0.14, 0.211, 0.3), 0.18, STONE_TEXTURE)
	for side: float in [-1.0, 1.0]:
		stone("Stone_big_%03d" % rng.randi_range(1, 10), RIFT + Vector3(2.0, -6.0, side * 6.5), 4.5, 13.0, cliff, rng.randf())
		stone("Stone_big_%03d" % rng.randi_range(1, 10), RIFT + Vector3(0.0, -5.0, side * 9.0), 3.5, 8.0, cliff, rng.randf())
	stone("Stone_big_004", RIFT + Vector3(5.5, -8.0, 0.0), 8.0, 17.0, cliff, 1.2)

	var disc := QuadMesh.new()
	disc.size = Vector2(8.4, 7.2)
	var swirl := ShaderMaterial.new()
	swirl.shader = PORTAL
	add(disc, swirl, Transform3D(Basis(Vector3.UP, -PI / 2.0), RIFT + Vector3(0.8, 3.1, 0.0)))

	var ivory := toon(BONE, 0.25)
	for row in 3:
		var x := RIFT.x - row * 1.6
		var span := 4.8 - row * 0.1
		var rise := 7.2 - row * 1.4
		for side: float in [-1.0, 1.0]:
			var last := Vector3(x, 0.0, side * span)
			for i in range(1, 8):
				var t := i / 7.0
				var next := Vector3(x - 0.6 * t, rise * sin(t * PI * 0.56),
						side * span * (cos(t * PI * 0.47) + 0.09 * sin(t * PI)))
				rod(last, next, lerpf(0.52, 0.07, (i - 1) / 7.0) * (1.0 - row * 0.2),
						lerpf(0.52, 0.07, t) * (1.0 - row * 0.2), ivory)
				last = next
	kit("halloween/skull", RIFT + Vector3(-0.6, 6.4, 0.0), 2.9, -PI / 2.0, self, BONE)

	# Heaps of bone either side of the way out.
	for side: float in [-1.0, 1.0]:
		for fixed: Vector3 in [Vector3(34.0, 0.0, side * 6.0), Vector3(40.0, 0.0, side * 5.2),
				Vector3(37.0, 0.0, side * 11.0), Vector3(41.0, 0.0, side * 10.5)]:
			claim(fixed, 1.1)
	for i in 70:
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(rng.randf_range(34.0, 42.0), 0.0, side * rng.randf_range(5.5, 10.0))
		if not claim(at, 1.1 if i % 15 == 1 else 0.65):
			continue
		if i % 9 == 0:
			kit("halloween/skull", at, rng.randf_range(0.6, 1.0), -PI / 2.0 + rng.randf_range(-0.9, 0.9), self, BONE)
		elif i % 15 == 1:
			kit("halloween/ribcage", at + Vector3.UP * 0.4, rng.randf_range(1.3, 2.0), rng.randf() * TAU, self, BONE)
		else:
			kit("halloween/bone_%s" % "ABC"[rng.randi() % 3], at, rng.randf_range(1.0, 1.9), rng.randf() * TAU, self, BONE)
	for side: float in [-1.0, 1.0]:
		kit("halloween/post_skull", Vector3(34.0, 0.0, side * 6.0), 1.0, side * 0.3)
		kit("halloween/shrine_candles", Vector3(40.0, 0.0, side * 5.2), 1.2, -PI / 2.0)
		kit("halloween/tree_dead_large", Vector3(37.0, 0.0, side * 11.0), 1.0, side)
		crystals(Vector3(41.0, 0.0, side * 10.5), 1.7, MAGENTA, 1.2)
	glow(RIFT + Vector3(-2.5, 0.0, 0.0), 11.0, VIOLET, 0.85)
	lamp(RIFT + Vector3(-2.5, 3.5, 0.0), Color(0.3, 0.598, 1.0), 2.6, 14.0)
	motes(RIFT + Vector3(-1.5, 1.0, 0.0), Vector3(1.5, 1.0, 3.2), 70, Color(0.5, 0.658, 1.0), 1.1, 0.13)
	block(Vector3(1.0, 4.0, 11.0), RIFT + Vector3(0.6, 2.0, 0.0))
