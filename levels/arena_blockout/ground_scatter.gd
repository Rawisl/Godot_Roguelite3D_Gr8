extends Node3D
## Scatters small ground decoration over the arena at load time, so the grass reads less bare: grass
## tufts on the turf, and pebbles, a few half-sunk rocks and old bones (skulls, arm bones) on the grass
## beside the dirt lanes. Nothing is scattered on the lanes, where the monsters walk: they carry only the
## floor shader's paving and wheel ruts. It is drawn only: nothing collides.
## Placement follows the floor shader's zones (arena_ground.gdshader): the shader reads the lanes from a picture
## baked from _dirt_distance here (lane_image), and the rivers come from the floor material's courses.
## Nothing lands in the fortress quarter, on a river or near a build slot.
## Each model is one MultiMeshInstance3D over the whole area (about 14 draw calls in all): splitting it
## into cells for culling cost far more draw calls than the few small meshes it would skip.
## A fixed seed keeps the layout the same on every run.

const SEED := 7713
## Area scattered, in metres (x from, z from, x to, z to): the arena the camera can show.
const AREA := Rect2(-21.0, -38.0, 70.0, 76.0)
## Metres kept clear round each build slot, the fortress quarter's edge and the cave mouth.
const SLOT_CLEAR := 2.6
const QUARTER_X := -19.5
const CAVE_CLEAR := 5.0
## dirt_distance limits of the scatter, all past the shader's ragged edge so it sits on grass: the band
## along a lane ("edge"), and the nearest an open-grass tuft comes to one ("turf").
const EDGE_IN := 0.9
const EDGE_OUT := 2.4
const TURF_IN := 1.2
const RIVER_CLEAR := 1.2
## The side trails follow where the monsters walk from the causeways to the gate. Per point: x, metres from the middle
## (both sides are alike) and half width there. After a change to the lanes run tools/ground/bake_ground_maps.tscn.
const SIDE_TRAIL: Array[Vector3] = [Vector3(-12.0, 2.0, 2.6), Vector3(1.0, 10.1, 2.8),
		Vector3(13.5, 17.7, 2.8), Vector3(20.5, 22.4, 3.0), Vector3(23.3, 27.0, 3.3)]

## What the picture of the lanes covers, x and z in metres, how fine it is, and the farthest distance it tells apart
## to either side of an edge. The floor shader has the same numbers: change both together.
const LANE_RECT := Rect2(-24.0, -41.0, 74.0, 82.0)
const LANE_PIXELS_PER_METRE := 4.0
const LANE_REACH := 2.0

const GRASS_DIR := "res://contents/assets/environment/bush/Grass_temp_climate/Fbx/"
const STONE_DIR := "res://contents/assets/environment/stone/Fbx/"
const GRASS_ATLAS := preload("res://contents/assets/environment/bush/Grass_temp_climate/Textures/T_Grass.png")
const BONE_ATLAS := preload("res://contents/assets/characters/enemy and boss/textures/skeleton_texture_A.png")
const STONE_MATERIAL := preload("res://contents/assets/environment/stone/Textures/stone_material_static.tres")
const SKULL := preload("res://contents/assets/environment/battlefield_debris/skeleton_skull.res")
const ARM_BONES := preload("res://contents/assets/environment/battlefield_debris/skeleton_arm_bones.res")

## Per kind: meshes, how many groups and how many in a group, how far a group spreads, scale range,
## how deep it sinks into the ground (share of its height), where it goes ("turf" anywhere on the grass,
## "edge" on the grass along a lane).
## Grass keeps to the two lightest tufts (70 and 106 vertices; 006 and 007 have 170 and 180) and few
## groups, as it is most of the scatter's triangles and is drawn whole, off screen too.
var kinds := [
	{"name": "grass", "meshes": ["Grass_004", "Grass_005"], "dir": GRASS_DIR,
		"groups": 140, "per_group": Vector2i(4, 8), "spread": 1.1, "scale": Vector2(1.6, 2.6), "sink": 0.0,
		"zone": "turf", "tilt": 8.0},
	{"name": "pebbles", "meshes": ["Stone_lit_001", "Stone_lit_005", "Stone_lit_008", "Stone_lit_012", "Stone_lit_015"],
		"dir": STONE_DIR, "groups": 90, "per_group": Vector2i(2, 4), "spread": 0.7, "scale": Vector2(0.35, 0.8),
		"sink": 0.35, "zone": "edge", "tilt": 15.0},
	{"name": "rocks", "meshes": ["Stone_mid_001", "Stone_mid_004", "Stone_mid_007"], "dir": STONE_DIR,
		"groups": 16, "per_group": Vector2i(1, 2), "spread": 1.0, "scale": Vector2(0.35, 0.6), "sink": 0.45,
		"zone": "edge", "tilt": 10.0},
	{"name": "skulls", "mesh": SKULL, "groups": 14, "per_group": Vector2i(1, 1), "spread": 0.0,
		"scale": Vector2(0.45, 0.6), "sink": 0.3, "zone": "edge", "tilt": 30.0},
	{"name": "arm_bones", "mesh": ARM_BONES, "groups": 22, "per_group": Vector2i(1, 3), "spread": 0.6,
		"scale": Vector2(1.0, 1.4), "sink": 0.25, "zone": "edge", "tilt": 12.0},
]

var _rng := RandomNumberGenerator.new()
var _north := PackedVector2Array()
var _south := PackedVector2Array()
var _crossing_x := 24.0
var _crossing_half := 3.4
var _river_half := 2.7
var _cave := Vector2(45.275, -0.8)
var _slots: Array[Vector2] = []


func _ready() -> void:
	# Build slots and the fortress join the tree with the rest of the level: wait for them.
	_scatter.call_deferred()


func _scatter() -> void:
	var ground := get_parent().get_node_or_null(^"Ground") as MeshInstance3D
	var floor_material := ground.material_override as ShaderMaterial if ground != null else null
	if floor_material != null:
		_north = floor_material.get_shader_parameter(&"north_river")
		_south = floor_material.get_shader_parameter(&"south_river")
		_crossing_x = float(floor_material.get_shader_parameter(&"crossing_x"))
		_crossing_half = float(floor_material.get_shader_parameter(&"crossing_half_width"))
		_river_half = float(floor_material.get_shader_parameter(&"river_half_width"))
		_cave = floor_material.get_shader_parameter(&"cave_origin")
	for node in get_tree().get_nodes_in_group(&"slot"):
		if node is Node3D:
			_slots.append(Vector2((node as Node3D).global_position.x, (node as Node3D).global_position.z))
	_rng.seed = SEED
	for kind: Dictionary in kinds:
		_scatter_kind(kind)


func _scatter_kind(kind: Dictionary) -> void:
	var meshes := _meshes_of(kind)
	if meshes.is_empty():
		return
	# Mesh index -> transforms.
	var batches := {}
	var placed := 0
	var tries := 0
	var groups: int = kind.groups
	while placed < groups and tries < groups * 40:
		tries += 1
		var centre := Vector2(_rng.randf_range(AREA.position.x, AREA.end.x), _rng.randf_range(AREA.position.y, AREA.end.y))
		if not _fits(centre, kind.zone):
			continue
		placed += 1
		var count := _rng.randi_range(kind.per_group.x, kind.per_group.y)
		for i in count:
			var at := centre + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * float(kind.spread)
			if i > 0 and not _fits(at, kind.zone):
				continue
			var mesh_index := _rng.randi() % meshes.size()
			var entry: Dictionary = meshes[mesh_index]
			var s := _rng.randf_range(kind.scale.x, kind.scale.y)
			var tilt := deg_to_rad(float(kind.tilt))
			var basis := Basis(Vector3.UP, _rng.randf() * TAU) \
				* Basis(Vector3.RIGHT, _rng.randf_range(-tilt, tilt)) * Basis(Vector3.FORWARD, _rng.randf_range(-tilt, tilt))
			basis = basis.scaled(Vector3.ONE * s)
			var local: Transform3D = entry.transform
			var height: float = (local * entry.mesh.get_aabb()).size.y * s
			var bottom: float = (local * entry.mesh.get_aabb()).position.y * s
			var origin := Vector3(at.x, -bottom - height * float(kind.sink), at.y)
			if not batches.has(mesh_index):
				batches[mesh_index] = []
			batches[mesh_index].append(Transform3D(basis, origin) * local)
	for mesh_index: int in batches:
		_add_batch(kind.name, meshes[mesh_index], batches[mesh_index])


## The meshes of a kind with their placement inside their model and the material to draw them with.
func _meshes_of(kind: Dictionary) -> Array:
	var result := []
	if kind.has("mesh"):
		var bones := StandardMaterial3D.new()
		bones.albedo_color = Color(0.86, 0.8, 0.71)
		bones.albedo_texture = BONE_ATLAS
		bones.roughness = 0.94
		result.append({"mesh": kind.mesh, "transform": Transform3D(), "material": bones})
		return result
	var material: Material = STONE_MATERIAL
	if kind.name == "grass":
		var grass := StandardMaterial3D.new()
		grass.cull_mode = BaseMaterial3D.CULL_DISABLED
		grass.albedo_texture = GRASS_ATLAS
		material = grass
	for mesh_name: String in kind.meshes:
		var scene := load(String(kind.dir) + mesh_name + ".fbx") as PackedScene
		if scene == null:
			continue
		var root := scene.instantiate()
		var found := root.find_children("*", "MeshInstance3D", true, false)
		var mi: MeshInstance3D = root as MeshInstance3D if root is MeshInstance3D else (found[0] if not found.is_empty() else null)
		if mi != null:
			# The mesh's place inside the model (FBX roots are often scaled or turned).
			var local := Transform3D()
			var node: Node = mi
			while node != null and node != root.get_parent():
				if node is Node3D:
					local = (node as Node3D).transform * local
				node = node.get_parent()
			result.append({"mesh": mi.mesh, "transform": local, "material": material})
		root.free()
	return result


func _add_batch(kind_name: String, entry: Dictionary, transforms: Array) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = entry.mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = "%s_%d" % [kind_name, get_child_count()]
	batch.multimesh = multimesh
	batch.material_override = entry.material
	# Only the rocks and bones cast shadows: the grass and pebbles are too small for theirs to show
	# from the camera's height, and the shadow passes drew the most of the scatter's triangles.
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind_name in ["grass", "pebbles"] \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(batch)


## True when point (x, z) suits the zone: "turf" on the grass, "edge" on the grass beside a lane.
func _fits(point: Vector2, zone: String) -> bool:
	if point.x < QUARTER_X or point.distance_to(_cave) < CAVE_CLEAR:
		return false
	for slot in _slots:
		if point.distance_to(slot) < SLOT_CLEAR:
			return false
	if _near_river(point):
		return false
	var d := _dirt_distance(point)
	match zone:
		"turf":
			return d > TURF_IN
		"edge":
			return d > EDGE_IN and d < EDGE_OUT
	return false


func _near_river(point: Vector2) -> bool:
	if absf(point.y) < 18.0 or absf(point.y) > 34.0 or _north.is_empty():
		return false
	if absf(point.x - _crossing_x) < _crossing_half + 0.5:
		return false
	var center := _river_center(point.x, _north if point.y < 0.0 else _south)
	return absf(point.y - center) < _river_half + RIVER_CLEAR


func _river_center(x: float, course: PackedVector2Array) -> float:
	var center := course[0].y
	for i in course.size() - 1:
		var progress := clampf((x - course[i].x) / (course[i + 1].x - course[i].x), 0.0, 1.0)
		center += progress * (course[i + 1].y - course[i].y)
	return center


func _main_lane(point: Vector2) -> float:
	var cave_approach := smoothstep(19.0, 33.0, point.x) * (1.0 - smoothstep(38.0, 46.0, point.x))
	var gate_approach := 1.0 - smoothstep(-15.0, -5.0, point.x)
	var center := lerpf(0.0, _cave.y, smoothstep(20.0, 42.0, point.x)) + 0.37 * sin(point.x * 0.19)
	var half_width := 3.8 + 2.9 * cave_approach + 1.9 * gate_approach + 0.35 * sin(point.x * 0.34)
	return maxf(absf(point.y - center) - half_width, maxf(-21.0 - point.x, point.x - _cave.x - 1.2))


func _segment(point: Vector2, start: Vector2, end: Vector2, half_widths: Vector2) -> float:
	var segment := end - start
	var along := clampf((point - start).dot(segment) / segment.dot(segment), 0.0, 1.0)
	return point.distance_to(start.lerp(end, along)) - lerpf(half_widths.x, half_widths.y, along)


## The lanes as the floor shader reads them: black LANE_REACH metres inside a lane, white as far outside it.
static func lane_image() -> Image:
	var scatter := new()
	var size := Vector2i(LANE_RECT.size * LANE_PIXELS_PER_METRE)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_L8)
	for y in size.y:
		for x in size.x:
			var distance: float = scatter._dirt_distance(LANE_RECT.position + (Vector2(x, y) + Vector2.ONE * 0.5) / LANE_PIXELS_PER_METRE)
			var shade := clampf(0.5 + 0.5 * distance / LANE_REACH, 0.0, 1.0)
			image.set_pixel(x, y, Color(shade, shade, shade))
	scatter.free()
	return image


## Metres to the edge of the nearest lane: below 0 on a lane, above 0 off it. The floor shader frays it with noise.
func _dirt_distance(point: Vector2) -> float:
	var main_lane := _main_lane(point)
	var side := Vector2(point.x, absf(point.y))
	var bank := Vector2(_crossing_x - 0.75, 22.0)
	var crossing := _segment(side, Vector2(_crossing_x, 32.0), bank, Vector2(_crossing_half, _crossing_half + 0.3))
	var trail := 1000.0
	for i in SIDE_TRAIL.size() - 1:
		var from := SIDE_TRAIL[i]
		var to := SIDE_TRAIL[i + 1]
		trail = minf(trail, _segment(side, Vector2(from.x, from.y), Vector2(to.x, to.y), Vector2(from.z, to.z)))
	trail -= 0.35 * sin(point.x * 0.41 + (1.3 if point.y < 0.0 else 0.0))
	var glade := ((side - Vector2(_crossing_x, 33.0)) / Vector2(1.22, 1.0)).length() - 5.0
	var branch := minf(minf(crossing, glade), trail)
	var junction := maxf(1.6 - absf(main_lane - branch), 0.0) / 1.6
	return minf(main_lane, branch) - junction * junction * 0.4
