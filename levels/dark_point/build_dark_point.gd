extends Node
## Builds the dark point level from the layout below: rocks, pillars, pedestals, lane curves, spawn
## zones, slots, markers and the two navigation meshes out of plain shapes, and the models of the kit over them.
##   godot --headless --path . res://levels/dark_point/build_dark_point.tscn
## Move a lane, a pillar or a pedestal here and run it again; dark_point_level.tscn is overwritten.
##
## Lanes are numbered clockwise seen from above. Places on a lane are (metres from the middle of the
## map, degrees clockwise from +X).

const LEVEL_PATH := "res://levels/dark_point/dark_point_level.tscn"
const NAV_PATH := "res://levels/dark_point/dark_point_navmesh.tres"
const NAV_LARGE_PATH := "res://levels/dark_point/dark_point_navmesh_large.tres"

## The Hazard Trial room, in the violet it was made in: far enough past the edge of the map that its sky hides all of it,
## and turned as on the arena.
const HAZARD_ROOM := preload("res://levels/corridor/hazard_room.tscn")
const HAZARD_AT := Vector3(0.0, 0.0, 150.0)
const HAZARD_TURN_DEG := -34.0
## Radius of the barrier; barrier.tscn has the same one.
const HOME := 6.5
## Metres round the middle of the map that are always lit, the barrier and the ground about it.
const HOME_LIGHT := 15.0
## The open ground round the barrier.
const HUB := 19.0
## The way round that joins the lanes halfway out, so a defender crosses to the next one without running
## back to the middle: how far out it lies, how much that wanders, and half its width.
const CROSSWAY := 32.0
const CROSSWAY_WANDER := 1.5
const CROSSWAY_HALF_WIDTH := 4.5
## Half the side of the square the map is cut from, and of one block of rock.
const HALF_MAP := 63.0
const CELL := 1.5
const ROCK_HEIGHT := 2.6
const MIN_CLUMP := 10
## The rock that is seen is measured in squares of GRAIN metres and cut into tiles of TILE squares; an outline may stray
## from it by OUTLINE_SLACK squares. Lower than STEP_HEIGHT it is no obstacle.
const GRAIN := 0.2
const TILE := 105
const OUTLINE_SLACK := 1.8
const STEP_HEIGHT := 0.6
## Squares a part has to be wide on the whole.
const SPLINTER := 0.35
## From this far behind the edge of the ground on, all is solid.
const EDGE_DEPTH := 1.7
## Squares of GRAIN more the units keep from an island of rock. Without them the straight way in from lane 2 hugs the
## island of W5, out of reach of the tower on W4.
const ISLAND_ROOM := 4
const PILLAR_HEIGHT := 5.0
## The two pedestals by the barrier; the island ones have ISLAND_PEDESTAL_TOP.
const PEDESTAL_HEIGHT := 0.8
## The CommandPost marker, over the middle of the map.
const COMMAND_POST_HEIGHT := 1.2
const PEDESTAL_RADIUS := 1.5

## From the spawn zone in, about a quarter turn apart: toward the four corners of the screen, up left first. Each
## sways about a metre to either side on its way and meets the barrier head on. Lane 1 is the main one.
const LANES: Array[Array] = [
	[Vector2(52, -94), Vector2(42, -92.3), Vector2(31, -95.9), Vector2(20, -94)],
	[Vector2(52, -4), Vector2(42, -5.7), Vector2(31, -2.1), Vector2(20, -4)],
	[Vector2(52, 79), Vector2(42, 80.7), Vector2(31, 77.1), Vector2(20, 79)],
	[Vector2(52, 176), Vector2(42, 174.3), Vector2(31, 177.9), Vector2(20, 176)],
]
const LANE_HALF_WIDTH: Array[float] = [6.5, 5.5, 5.5, 5.5]
## Half the width of the strip the worn track of a lane is painted on; the track itself is narrower and only opens
## out at its ends.
const ROAD_HALF_WIDTH := 6.0
## The wide openings halfway between two lanes, from the open ground to the crossway: degrees, and half the
## width. They split the rock there into one island on each side of every lane.
const GAPS: Array[float] = [-49.0, 37.5, 127.5, 221.0]
const GAP_HALF_WIDTH := 5.0

## Lane, how far along it (0 to 1), side (1 right of the way in, -1 left): a pillar on the shoulder of a lane, off
## the road.
const LANE_PILLARS: Array[Vector3] = [Vector3(1, 0.24, 1), Vector3(2, 0.24, -1), Vector3(3, 0.24, 1), Vector3(4, 0.24, -1)]
const LANE_PILLAR_OUT := 6.5
## Pillars by place on the map: two across the crossway from the altar, one across the crossway from each other opening.
const PILLARS: Array[Vector2] = [
	Vector2(39, -58), Vector2(39, -40), Vector2(37.5, 37.5), Vector2(37.5, 127.5), Vector2(37.5, 221),
]
const PILLAR_RADIUS := 1.4
## Ground kept open round a pillar.
const PILLAR_ROOM := 4.5

## The two pedestals by the barrier, far enough out for a large unit to pass behind them. The rest stand on the
## islands of rock, one on each.
const HOME_PEDESTALS: Array[Vector2] = [Vector2(12.1, -32), Vector2(12.1, 148)]
## The lane each island watches, clockwise from the first lane: its pedestal stands on the side of that one.
const ISLAND_LANES: Array[int] = [1, 2, 2, 3, 3, 4, 4, 1]
## Top of a pedestal on an island, clear of the tallest block of rock, and its least distance to a pillar.
const ISLAND_PEDESTAL_TOP := 3.7
const ISLAND_PILLAR_GAP := 3.4
## Least metres from its middle to open ground: the pedestal stands on rock all round.
const ISLAND_PEDESTAL_DEPTH := 2.9
## What a tower on it lights (DarknessData.tower_light); the spot is picked by how much of the units' way
## lies inside.
const TOWER_REACH := 11.0
## Inside this distance from the middle the lanes are narrower, which brings the islands up to them.
const INNER := 29.0
const INNER_HALF_WIDTH := 5.0

## The altar the offerlings walk to, by place on the map: in the opening between the first two lanes, with an
## island on each side. It is flat, so nothing walks round it.
const ALTAR := Vector2(24.7, -49)
## A pedestal this near the altar reaches whoever kneels there, on any side of it. The islands with room for one
## that near take it.
const ALTAR_WATCH := 9.5
## The soul lamps: a pair for every lane, one on each side of it. How far along the lane they stand (0 to 1), where the
## crossway leaves open ground, and how far from its middle, off the road.
const LAMPS_ALONG := 0.46
const LAMP_OUT := 6.2
const LAMP_RADIUS := 1.2
const LAMP_HEIGHT := 1.9
## Ground kept open where the crossway passes that opening: its middle and radius.
const CLEARING := Vector2(33, -49)
const CLEARING_RADIUS := 7.0

## What the top-down camera shows from top to bottom, in metres. The arena shows 14; units come from four sides
## here, so it stands farther out.
const CAMERA_SIZE := 20.0

## What has been left on the ground. Each entry: metres from the middle of the map, bearing, turn in degrees, size.
## Claw marks, two in each quarter of the map, off the lanes.
const CLAWS: Array[Vector4] = [
	Vector4(32.9, 13, 312, 1.0), Vector4(30.5, 58, 33, 0.9), Vector4(34.8, 125, 98, 1.1), Vector4(31.6, 159, 265, 0.9),
	Vector4(20.4, -145, 342, 1.0), Vector4(33.5, -132, 47, 1.15), Vector4(32.1, -19, 328, 1.0), Vector4(39.7, -54, 106, 0.85)]
## The floor of a hall that once stood round the altar. Its sheet is painted for this place, away from the lanes:
## moved or turned here, it has to be painted again.
const PAVING: Array[Vector4] = [Vector4(24.76, -46.6, 24, 1.0)]
## Blood dragged to the altar: the end with the pool points at it.
const DRAGS: Array[Vector4] = [Vector4(27.6, -37, 160, 1.0), Vector4(19.4, -58, 20, 0.9), Vector4(30.3, -55, -100, 1.0)]

const SLOT_SCENE := preload("res://systems/build/slot.tscn")
const CIRCLE_SCENE := preload("res://levels/arena/spawn_circle/spawn_circle.tscn")
const BARRIER_SCENE := preload("res://levels/dark_point/barrier.tscn")
const POOL_SCENE := preload("res://entities/projectile/projectile_pool.tscn")
const ALTAR_SCENE := preload("res://systems/demon/demon_altar.tscn")
const LAMP_SCENE := preload("res://systems/darkness/soul_lamp.tscn")
const CORE_SCENE := preload("res://levels/dark_point/crystal_core.tscn")
const EXPLOSION_FX := preload("res://art/vfx/enemy_explosion_fx_manager.tscn")
const SLAM_FX := preload("res://art/vfx/boss_slam_fx_manager.tscn")
## Node name -> script of the plain nodes every level carries.
const MANAGERS: Dictionary[String, Script] = {
	"OcclusionManager": preload("res://art/occlusion/occlusion_manager.gd"),
	"BuildFxManager": preload("res://art/vfx/build_fx_manager.gd"),
	"HitFxManager": preload("res://art/vfx/hit_fx_manager.gd"),
	"AuraFxManager": preload("res://art/vfx/aura_fx_manager.gd"),
	"TowerBuffFxManager": preload("res://art/vfx/tower_buff_fx_manager.gd"),
	"DestroyFxManager": preload("res://art/vfx/destroy_fx_manager.gd"),
	"QualityApplier": preload("res://art/quality/quality_applier.gd"),
	"HitReactionManager": preload("res://art/vfx/hit_reaction_manager.gd"),
	"SupplyFxManager": preload("res://art/vfx/supply_fx_manager.gd"),
	"TelegraphFxManager": preload("res://art/vfx/telegraph_fx_manager.gd"),
	"SkillFxManager": preload("res://art/vfx/skill_fx_manager.gd"),
	"TowerSkillFxManager": preload("res://art/vfx/tower_skill_fx_manager.gd"),
	"NecromancerSfx": preload("res://audio/necromancer_sfx.gd"),
	"BossFxManager": preload("res://art/vfx/boss_fx_manager.gd"),
	"ImmuneFxManager": preload("res://art/vfx/immune_fx_manager.gd"),
	"WeaponFxManager": preload("res://art/vfx/weapon_fx_manager.gd"),
	"LaneWarning": preload("res://levels/arena/spawn_circle/lane_warning.gd"),
	"SummonFxManager": preload("res://art/vfx/summon_fx_manager.gd"),
}

## Where every model of the kit stands, written by the export of the Blender file.
const PLACES_PATH := "res://contents/assets/environment/dark_point/dark_point_places.json"
## Too far back in the rock, or too low, for their shadow to be seen.
const UNSHADOWED: Array[StringName] = [&"Behind", &"Litter"]

const CHASE_CAMERA := preload("res://data/config/dark_point_chase_camera.tres")
const ROAD_MAT := preload("res://art/materials/dark_point_road.tres")
const LANE_GLOW_MAT := preload("res://art/materials/dark_point_lane_glow.tres")
const LANE_RUNE_MAT := preload("res://art/materials/dark_point_lane_rune.tres")
const LANE_FLAME_MAT := preload("res://art/materials/dark_point_lane_flame.tres")
const FLOOR_MAT := preload("res://art/materials/dark_point_floor.tres")
const CLAWS_MAT := preload("res://art/materials/dark_point_claws.tres")
const PAVING_MAT := preload("res://art/materials/dark_point_paving.tres")
const DRAG_MAT := preload("res://art/materials/dark_point_drag.tres")

var _level: Node3D
var _curves: Array[Curve3D] = []
## Circles kept open besides the lanes and the hub: x, z, radius.
var _open: Array[Vector3] = []
var _pillar_spots: Array[Vector3] = []
## The middle of each pedestal's top.
var _pedestal_spots: Array[Vector3] = []
var _walks: Array[PackedVector3Array] = []
## Rows of CELL blocks, 1 for rock.
var _rock: Array[PackedByteArray] = []


func _ready() -> void:
	_plan()
	_level = Node3D.new()
	_level.name = "Level"
	_build_look()
	_build_ground()
	_build_dressing()
	_build_marks()
	_build_lanes()
	_build_slots()
	_build_markers()
	_build_home()
	_build_managers()
	_build_darkness()
	_build_sacrifice()
	_build_lamps()
	_build_hazard_room()
	_own(_level)
	add_child(_level)
	for i in 3:
		await get_tree().physics_frame
	_bake(_level.get_node(^"NavigationRegion3D") as NavigationRegion3D, NAV_PATH)
	_bake(_level.get_node(^"NavigationRegionLarge") as NavigationRegion3D, NAV_LARGE_PATH)
	remove_child(_level)
	var scene := PackedScene.new()
	var packed := scene.pack(_level)
	print("[build] %s: %s, %s" % [LEVEL_PATH, error_string(packed), error_string(_save(scene, LEVEL_PATH))])
	_level.free()
	get_tree().quit(0 if packed == OK else 1)


## The uid in the header of a text scene or resource, a fresh one when it has none. Read from the file:
## outside the editor the loader only knows the uids of the last import.
func _uid_of(path: String) -> int:
	var header := FileAccess.open(path, FileAccess.READ)
	var found := RegEx.create_from_string("uid=\"(uid://[^\"]+)\"").search(header.get_line()) if header != null else null
	return ResourceUID.text_to_id(found.get_string(1)) if found != null else ResourceUID.create_id()


## Saves over a file and keeps its uid; a new file gets one.
func _save(resource: Resource, path: String) -> Error:
	var uid := _uid_of(path)
	var saved := ResourceSaver.save(resource, path)
	return ResourceSaver.set_uid(path, uid) if saved == OK else saved


static func at(place: Vector2) -> Vector3:
	var angle := deg_to_rad(place.y)
	return Vector3(cos(angle), 0.0, sin(angle)) * place.x


#region Layout
func _plan() -> void:
	for places: Array in LANES:
		var points: Array[Vector3] = []
		for place: Vector2 in places:
			points.append(at(place))
		points.append(points[-1].normalized() * (HOME + 0.8))
		_curves.append(_smooth_curve(points))
	_open.append(_circle(at(CLEARING), CLEARING_RADIUS))
	for spot in LANE_PILLARS:
		var pillar := _beside_lane(spot, LANE_PILLAR_OUT)
		_pillar_spots.append(pillar)
	for place in PILLARS:
		_pillar_spots.append(at(place))
	for pillar in _pillar_spots:
		_open.append(_circle(pillar, PILLAR_ROOM))
	for place in HOME_PEDESTALS:
		_pedestal_spots.append(at(place) + Vector3.UP * PEDESTAL_HEIGHT)
	_lay_rock()
	for curve in _curves:
		_walks.append(_walk_of(curve))
	var islands := _island_tops()
	if islands.size() != ISLAND_LANES.size():
		push_error("The layout leaves %d islands of rock for pedestals, not %d" % [islands.size(), ISLAND_LANES.size()])
	_pedestal_spots.append_array(islands)


func _circle(point: Vector3, radius: float) -> Vector3:
	return Vector3(point.x, point.z, radius)


## The point `out` metres to the side of a lane.
func _beside_lane(spot: Vector3, out: float) -> Vector3:
	var curve := _curves[int(spot.x) - 1]
	var offset := curve.get_baked_length() * spot.y
	var way := curve.sample_baked(offset + 0.5) - curve.sample_baked(offset - 0.5)
	return curve.sample_baked(offset) + way.normalized().cross(Vector3.UP) * out * spot.z


func _smooth_curve(points: Array[Vector3]) -> Curve3D:
	var curve := Curve3D.new()
	for i in points.size():
		var bend := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) * 0.17
		curve.add_point(points[i], Vector3.ZERO if i == 0 else -bend, Vector3.ZERO if i == points.size() - 1 else bend)
	return curve


func _is_open(point: Vector3) -> bool:
	var out := Vector2(point.x, point.z).length()
	if out <= HUB:
		return true
	var crossway := CROSSWAY + CROSSWAY_WANDER * sin(3.0 * atan2(point.z, point.x))
	if absf(out - crossway) <= CROSSWAY_HALF_WIDTH:
		return true
	if out < CROSSWAY and GAPS.any(func(degrees: float) -> bool: return _off_bearing(point, degrees) <= GAP_HALF_WIDTH):
		return true
	for i in _curves.size():
		var width := minf(LANE_HALF_WIDTH[i], INNER_HALF_WIDTH) if out < INNER else LANE_HALF_WIDTH[i]
		if _curves[i].get_closest_point(point).distance_to(point) <= width:
			return true
		# The mouth the units come out of.
		if _curves[i].get_point_position(0).distance_to(point) <= LANE_HALF_WIDTH[i] + 2.0:
			return true
	return _open.any(func(circle: Vector3) -> bool:
		return Vector2(point.x - circle.x, point.z - circle.y).length() <= circle.z)


## Metres from a point to the straight line that leaves the middle of the map at a bearing.
func _off_bearing(point: Vector3, degrees: float) -> float:
	var way := at(Vector2(1.0, degrees))
	return (point - way * maxf(point.dot(way), 0.0)).length()


func _cell_middle(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * CELL - HALF_MAP, 0.0, (cell.y + 0.5) * CELL - HALF_MAP)


func _lay_rock() -> void:
	var side := int(HALF_MAP * 2.0 / CELL)
	for row in side:
		var line := PackedByteArray()
		for column in side:
			line.append(0 if _is_open(_cell_middle(Vector2i(column, row))) else 1)
		_rock.append(line)
	for clump in _clumps():
		if clump.size() < MIN_CLUMP:
			for cell in clump:
				_rock[cell.y][cell.x] = 0


## The spot for a pedestal on each clump of rock that does not reach the edge of the map, clockwise from the
## first lane.
func _island_tops() -> Array[Vector3]:
	var first := atan2(_curves[0].get_point_position(0).z, _curves[0].get_point_position(0).x)
	var islands := _clumps().filter(func(clump: Array[Vector2i]) -> bool: return not _is_edge(clump))
	islands.sort_custom(func(a: Array[Vector2i], b: Array[Vector2i]) -> bool:
		return fposmod(_bearing_of(a) - first, TAU) < fposmod(_bearing_of(b) - first, TAU))
	var tops: Array[Vector3] = []
	for i in mini(islands.size(), ISLAND_LANES.size()):
		tops.append(_watch_spot(islands[i], _walks[ISLAND_LANES[i] - 1]) + Vector3.UP * ISLAND_PEDESTAL_TOP)
	return tops


func _bearing_of(clump: Array[Vector2i]) -> float:
	var middle := Vector3.ZERO
	for cell in clump:
		middle += _cell_middle(cell)
	return atan2(middle.z, middle.x)


func _is_edge(clump: Array[Vector2i]) -> bool:
	var last := _rock.size() - 1
	return clump.any(func(cell: Vector2i) -> bool:
		return cell.x == 0 or cell.y == 0 or cell.x == last or cell.y == last)


## The block a tower covers most of a lane's walk from, clear of the pillars and of the rock's edge. On an island
## by the altar, the best of those that cover the altar too.
func _watch_spot(clump: Array[Vector2i], walk: PackedVector3Array) -> Vector3:
	var best := Vector3.INF
	var best_score := -INF
	for cell in clump:
		var spot := _cell_middle(cell)
		var depth := _depth_of(cell)
		if depth < ISLAND_PEDESTAL_DEPTH or _pillar_spots.any(
				func(pillar: Vector3) -> bool: return pillar.distance_to(spot) < ISLAND_PILLAR_GAP):
			continue
		var score := _way_in_reach(spot, walk) + depth * 0.1
		if spot.distance_to(at(ALTAR)) <= ALTAR_WATCH:
			score += 1000.0
		if score > best_score:
			best = spot
			best_score = score
	return best


## The way units of a lane walk: its curve with every corner cut that open ground lets them cut.
func _walk_of(curve: Curve3D) -> PackedVector3Array:
	var points := curve.get_baked_points()
	var walk := PackedVector3Array()
	var from := 0
	while from < points.size() - 1:
		var to := points.size() - 1
		while to > from + 1 and not _is_way_open(points[from], points[to]):
			to -= 1
		var steps := maxi(1, ceili(points[from].distance_to(points[to]) / 0.25))
		for step in steps:
			walk.append(points[from].lerp(points[to], float(step) / steps))
		from = to
	return walk


func _is_way_open(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to))
	for step in steps + 1:
		if not _is_open(from.lerp(to, float(step) / maxi(1, steps))):
			return false
	return true


## Metres of a walk within a tower's reach of a spot.
func _way_in_reach(spot: Vector3, walk: PackedVector3Array) -> float:
	var metres := 0.0
	for i in range(1, walk.size()):
		if walk[i].distance_to(spot) <= TOWER_REACH - 0.5:
			metres += walk[i].distance_to(walk[i - 1])
	return metres


## Metres from a block of rock to the nearest open one.
func _depth_of(cell: Vector2i) -> float:
	var depth := INF
	for row in range(maxi(0, cell.y - 6), mini(_rock.size(), cell.y + 7)):
		for column in range(maxi(0, cell.x - 6), mini(_rock.size(), cell.x + 7)):
			if _rock[row][column] == 0:
				depth = minf(depth, Vector2(column - cell.x, row - cell.y).length() * CELL)
	return depth


## Every clump of rock joined side to side. Clumps under MIN_CLUMP blocks are not kept: they only catch the
## feet of whoever runs past.
func _clumps() -> Array[Array]:
	var rock := _rock
	var clumps: Array[Array] = []
	var side := rock.size()
	var seen: Dictionary[Vector2i, bool] = {}
	for row in side:
		for column in side:
			var start := Vector2i(column, row)
			if rock[row][column] == 0 or seen.has(start):
				continue
			seen[start] = true
			var clump: Array[Vector2i] = [start]
			var next := 0
			while next < clump.size():
				var cell := clump[next]
				next += 1
				for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var near := cell + step
					if near.x < 0 or near.y < 0 or near.x >= side or near.y >= side or seen.has(near) or rock[near.y][near.x] == 0:
						continue
					seen[near] = true
					clump.append(near)
			clumps.append(clump)
	return clumps


#region Pieces
func _add(parent: Node, node: Node, called: String) -> Node:
	node.name = called
	parent.add_child(node)
	return node


func _own(node: Node) -> void:
	for child in node.get_children():
		child.owner = _level
		if child.scene_file_path.is_empty():
			_own(child)


func _instance(scene: PackedScene) -> Node:
	return scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)


func _mesh(parent: Node, called: String, mesh: PrimitiveMesh, material: Material, place: Vector3, turn := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	mesh.material = material
	node.mesh = mesh
	node.position = place
	node.rotation.y = turn
	_add(parent, node, called)
	return node


func _collision(parent: Node, called: String, shape: Shape3D, place: Vector3) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = place
	_add(parent, node, called)


func _marker(parent: Node, called: String, place: Vector3, group := &"") -> Marker3D:
	var node := Marker3D.new()
	node.position = place
	if group != &"":
		node.add_to_group(group, true)
	_add(parent, node, called)
	return node


func _build_look() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.02, 0.015, 0.04)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.66, 0.66, 0.9)
	environment.ambient_light_energy = 0.55
	# A black sky and a fog nobody sees: without them everything drawn here takes shader versions of its own, and the swords
	# and skills that were got ready in the light of the other maps compiled anew in the fight.
	environment.sky = Sky.new()
	environment.sky.sky_material = PanoramaSkyMaterial.new()
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	# Where nothing stands the fog is all there is to see.
	environment.fog_light_color = environment.background_color
	environment.fog_density = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	_add(_level, world, "Environment")
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 40, 0)
	sun.light_color = Color(0.86, 0.86, 1.0)
	# No shadows on this map. Without them the same sun looks darker in the Compatibility renderer, so it burns brighter.
	sun.light_energy = 1.5
	_add(_level, sun, "DirectionalLight3D")
	var bounds := CameraBounds.new()
	bounds.size = Vector2(98, 98)
	bounds.frontline_depth = 98.0
	bounds.camera_size_frontline = CAMERA_SIZE
	_add(_level, bounds, "CameraBounds")
	var rig := (load("res://systems/camera/camera_rig.gd") as GDScript).new() as Node3D
	rig.set(&"bounds", bounds)
	rig.set(&"corridor_chase", CHASE_CAMERA)
	_add(_level, rig, "CameraRig")
	var camera := Camera3D.new()
	camera.position = bounds.camera_offset
	camera.basis = Basis.looking_at(-bounds.camera_offset)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = bounds.camera_size_frontline
	camera.current = true
	_add(rig, camera, "Camera3D")
	# The scenery the defeat and victory screens may ask for by name.
	_add(_level, Node3D.new(), "Arena")


func _build_ground() -> void:
	var region := NavigationRegion3D.new()
	region.navigation_mesh = _nav_mesh(0.5)
	_add(_level, region, "NavigationRegion3D")
	var large := NavigationRegion3D.new()
	large.navigation_mesh = _nav_mesh(1.75)
	large.navigation_layers = 2
	_add(_level, large, "NavigationRegionLarge")
	var geometry := Node3D.new()
	geometry.add_to_group(&"nav_source", true)
	_add(region, geometry, "Geometry")

	var floor_body := StaticBody3D.new()
	_add(geometry, floor_body, "Floor")
	var slab := BoxShape3D.new()
	slab.size = Vector3(HALF_MAP * 2.0, 1.0, HALF_MAP * 2.0)
	_collision(floor_body, "CollisionShape3D", slab, Vector3(0, -0.5, 0))
	var ground := PlaneMesh.new()
	ground.size = Vector2(HALF_MAP * 2.0, HALF_MAP * 2.0)
	_mesh(floor_body, "Ground", ground, FLOOR_MAT, Vector3.ZERO)

	# The rock round the map and the pillars are one body. Each island is its own, so that the tower on it can
	# look out over it (Tower) and still not through a pillar.
	var rocks := _rock_body(geometry, "Rocks")
	var groups: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLACES_PATH))
	var islands := 0
	for clump in _clumps():
		if _is_edge(clump):
			continue
		islands += 1
		var model := "ENV_07_Stone_Island_%d" % islands
		var shown := _rock_shown({model: groups.Islands[model]})
		# Closes the gaps between the blocks of an island: nobody fits in there.
		shown.grow_mask(2, Rect2i(Vector2i.ZERO, shown.get_size()))
		shown.grow_mask(-2, Rect2i(Vector2i.ZERO, shown.get_size()))
		_fill_rock(_rock_body(geometry, "Island%d" % islands), shown, shown.get_size().x)
		_keep_off(geometry, "Island%dRoom" % islands, shown)
	var edge: Dictionary = {}
	for group: String in ["Walls", "Behind", "Entrances", "Decoration"]:
		edge.merge(groups[group])
	var wall := _rock_shown(edge)
	_fill_depth(wall)
	_fill_rock(rocks, wall, TILE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3

	for i in _pillar_spots.size():
		var shape := CylinderShape3D.new()
		shape.radius = PILLAR_RADIUS
		shape.height = PILLAR_HEIGHT
		var place := _pillar_spots[i] + Vector3.UP * PILLAR_HEIGHT * 0.5
		_collision(rocks, "Pillar%d" % (i + 1), shape, place)
		rocks.get_node("Pillar%d" % (i + 1)).add_to_group(PillarStalker.PILLAR_GROUP, true)

	var pedestals := StaticBody3D.new()
	pedestals.collision_mask = 0
	_add(geometry, pedestals, "Pedestals")
	for i in _pedestal_spots.size():
		var shape := CylinderShape3D.new()
		shape.radius = PEDESTAL_RADIUS
		# Down to the ground, through the rock where it stands on an island.
		shape.height = _pedestal_spots[i].y
		var place := _pedestal_spots[i] + Vector3.DOWN * shape.height * 0.5
		_collision(pedestals, "Pedestal%d" % (i + 1), shape, place)

	var lamps := StaticBody3D.new()
	lamps.collision_mask = 0
	_add(geometry, lamps, "LampPosts")
	for spot in _lamp_spots():
		var shape := CylinderShape3D.new()
		shape.radius = LAMP_RADIUS
		shape.height = LAMP_HEIGHT
		_collision(lamps, "LampPost%d" % (lamps.get_child_count() + 1), shape, _beside_lane(spot, LAMP_OUT) + Vector3.UP * LAMP_HEIGHT * 0.5)

	_add(geometry, _instance(BARRIER_SCENE), "Barrier")


func _rock_body(parent: Node, called: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1 | Tower.SHOT_BLOCKER_LAYER
	body.collision_mask = 0
	body.add_to_group(&"shot_blocker", true)
	_add(parent, body, called)
	return body


## Gives a body the shape of the rock that is seen on it, cut into convex pieces as high as the rock counts for shots.
## The rock round the map goes in tiles, since it has the open ground for a hole; an island goes whole, or a tower could
## stand over the seam of two tiles and find no footing.
func _fill_rock(body: StaticBody3D, shown: BitMap, tile_size: int) -> void:
	var count := 0
	for corner_y in range(0, shown.get_size().y, tile_size):
		for corner_x in range(0, shown.get_size().x, tile_size):
			var tile := Rect2i(corner_x, corner_y, tile_size, tile_size).intersection(Rect2i(Vector2i.ZERO, shown.get_size()))
			for outline in shown.opaque_to_polygons(tile, OUTLINE_SLACK):
				for part in Geometry2D.decompose_polygon_in_convex(outline):
					if _is_splinter(part):
						continue
					var points := PackedVector3Array()
					for point in part:
						var spot := (point + Vector2(tile.position)) * GRAIN - Vector2(HALF_MAP, HALF_MAP)
						points.append(Vector3(spot.x, 0.0, spot.y))
						points.append(Vector3(spot.x, ROCK_HEIGHT, spot.y))
					var shape := ConvexPolygonShape3D.new()
					shape.points = points
					count += 1
					_collision(body, "Rock%d" % count, shape, Vector3.ZERO)
	print("[build] %s: %d parts" % [body.name, count])


## Keeps the walkable ground a little off an island. Nothing bumps into it, only the bake of the ground reads it.
func _keep_off(parent: Node, called: String, shown: BitMap) -> void:
	var all := Rect2i(Vector2i.ZERO, shown.get_size())
	shown.grow_mask(ISLAND_ROOM, all)
	var widest := PackedVector2Array()
	for outline in shown.opaque_to_polygons(all, OUTLINE_SLACK):
		if outline.size() > widest.size():
			widest = outline
	var corners := PackedVector3Array()
	for point in widest:
		corners.append(Vector3(point.x * GRAIN - HALF_MAP, 0.0, point.y * GRAIN - HALF_MAP))
	var room := NavigationObstacle3D.new()
	room.affect_navigation_mesh = true
	room.avoidance_enabled = false
	room.height = ROCK_HEIGHT
	room.vertices = corners
	_add(parent, room, called)


## Too thin to be rock: what the tracing leaves along the edge of a tile.
func _is_splinter(part: PackedVector2Array) -> bool:
	var area := 0.0
	var round_it := 0.0
	for i in part.size():
		var next := part[(i + 1) % part.size()]
		area += part[i].cross(next) * 0.5
		round_it += part[i].distance_to(next)
	return absf(area) * 2.0 / maxf(round_it, 0.001) < SPLINTER


## Where rock of these models stands higher than a step, seen from above, in squares of GRAIN metres.
func _rock_shown(models: Dictionary) -> BitMap:
	var side := roundi(HALF_MAP * 2.0 / GRAIN)
	var shown := BitMap.new()
	shown.create(Vector2i(side, side))
	for piece: String in models:
		var faces := KitPieces.mesh_of(piece).get_faces()
		for spot: Dictionary in models[piece]:
			var n: Array = spot.at
			var place := Transform3D(_basis_of(n), Vector3(n[9], n[10], n[11]))
			for i in range(0, faces.size(), 3):
				_mark_face(shown, place * faces[i], place * faces[i + 1], place * faces[i + 2])
	return shown


func _mark_face(shown: BitMap, a: Vector3, b: Vector3, c: Vector3) -> void:
	if maxf(a.y, maxf(b.y, c.y)) < STEP_HEIGHT:
		return
	var flat: Array[Vector2] = []
	for corner: Vector3 in [a, b, c]:
		flat.append((Vector2(corner.x, corner.z) + Vector2(HALF_MAP, HALF_MAP)) / GRAIN - Vector2(0.5, 0.5))
	var area := (flat[1] - flat[0]).cross(flat[2] - flat[0])
	if absf(area) < 0.0001:
		return
	var low := flat[0].min(flat[1]).min(flat[2]).ceil().max(Vector2.ZERO)
	var high := flat[0].max(flat[1]).max(flat[2]).floor().min(Vector2(shown.get_size()) - Vector2.ONE)
	for y in range(int(low.y), int(high.y) + 1):
		for x in range(int(low.x), int(high.x) + 1):
			var spot := Vector2(x, y)
			var v := (spot - flat[0]).cross(flat[2] - flat[0]) / area
			var w := (flat[1] - flat[0]).cross(spot - flat[0]) / area
			if v >= 0.0 and w >= 0.0 and v + w <= 1.0 and a.y + v * (b.y - a.y) + w * (c.y - a.y) >= STEP_HEIGHT:
				shown.set_bit(x, y, true)


## Behind the first metre of the edge everything is rock, whatever gaps the models leave there.
func _fill_depth(shown: BitMap) -> void:
	var side := shown.get_size().x
	var ways: Array[Vector3] = [Vector3.ZERO]
	for i in 8:
		ways.append(Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0) * EDGE_DEPTH)
	for y in side:
		for x in side:
			var spot := Vector3((x + 0.5) * GRAIN - HALF_MAP, 0.0, (y + 0.5) * GRAIN - HALF_MAP)
			if ways.all(func(way: Vector3) -> bool: return _is_rock(spot + way)):
				shown.set_bit(x, y, true)


func _is_rock(spot: Vector3) -> bool:
	var cell := Vector2i(floori((spot.x + HALF_MAP) / CELL), floori((spot.z + HALF_MAP) / CELL))
	if cell.x < 0 or cell.y < 0 or cell.y >= _rock.size() or cell.x >= _rock[0].size():
		return true
	return _rock[cell.y][cell.x] == 1


## The models of the kit where they stand on the map, as the Blender file laid them out. The bodies under them are the
## ones of _build_ground and _build_home.
func _build_dressing() -> void:
	var dressing := _add(_level, Node3D.new(), "Dressing")
	var groups: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLACES_PATH))
	for group: String in groups:
		var under := _add(dressing, StonePillars.new() if group == "Pillars" else Node3D.new(), group)
		for piece: String in groups[group]:
			var plain: Array = []
			var flipped: Array = []
			for spot: Dictionary in groups[group][piece]:
				(flipped if _basis_of(spot.at).determinant() < 0.0 else plain).append(spot)
			_lay_pieces(under, piece, plain, false)
			_lay_pieces(under, piece, flipped, true)
		if group == "Home":
			_add(under, _instance(CORE_SCENE), "Core")


## Mirrored pieces hang under a mirrored node, which is what tells the engine to turn their faces round.
func _lay_pieces(under: Node, piece: String, spots: Array, mirrored: bool) -> void:
	if spots.is_empty():
		return
	var pieces := KitPieces.new()
	pieces.piece = piece
	var numbers := PackedFloat32Array()
	var tints := PackedColorArray()
	for spot: Dictionary in spots:
		var n: Array = (spot.at as Array).duplicate()
		if mirrored:
			for k: int in [0, 1, 2, 9]:
				n[k] = -float(n[k])
		numbers.append_array(PackedFloat32Array(n))
		tints.append(Color(pow(spot.tint[0], 1.0 / 2.2), pow(spot.tint[1], 1.0 / 2.2), pow(spot.tint[2], 1.0 / 2.2)))
	pieces.places = numbers
	if Array(tints).any(func(tint: Color) -> bool: return not tint.is_equal_approx(Color.WHITE)):
		pieces.tints = tints
	if mirrored:
		pieces.scale.x = -1.0
	if under.name in UNSHADOWED:
		pieces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(under, pieces, piece.trim_prefix("ENV_") + ("_Mirrored" if mirrored else ""))


func _basis_of(n: Array) -> Basis:
	return Basis(Vector3(n[0], n[3], n[6]), Vector3(n[1], n[4], n[7]), Vector3(n[2], n[5], n[8]))


## Sheets just over the floor and under the tracks of the lanes, the later kinds over the earlier ones.
func _build_marks() -> void:
	var marks := _add(_level, Node3D.new(), "Marks")
	_lay_marks(marks, "Paving", PAVING, PAVING_MAT, 0.01)
	_lay_marks(marks, "Claws", CLAWS, CLAWS_MAT, 0.015)
	_lay_marks(marks, "Drag", DRAGS, DRAG_MAT, 0.02)


func _lay_marks(parent: Node, called: String, places: Array[Vector4], material: ShaderMaterial, lift: float) -> void:
	var sheet := PlaneMesh.new()
	sheet.size = material.get_shader_parameter(&"mark_size")
	for i in places.size():
		var spot := places[i]
		var mark := _mesh(parent, "%s%d" % [called, i + 1], sheet, material, at(Vector2(spot.x, spot.y)) + Vector3.UP * lift, deg_to_rad(spot.z))
		mark.scale = Vector3(spot.w, 1.0, spot.w)
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_lanes() -> void:
	for i in _curves.size():
		var lane := Path3D.new()
		lane.curve = _curves[i]
		lane.add_to_group(&"lane_curve", true)
		_add(_level, lane, "LaneCurve%d" % (i + 1))
		var road := LaneRoad.new()
		road.material = ROAD_MAT
		road.half_width = ROAD_HALF_WIDTH
		road.mirrored = i % 2 == 1
		_add(lane, road, "Road")
		var guide := LaneGuide.new()
		guide.lane = StringName("Lane%d" % (i + 1))
		guide.is_main = i == 0
		guide.glow_material = LANE_GLOW_MAT
		guide.rune_material = LANE_RUNE_MAT
		guide.flame_material = LANE_FLAME_MAT
		guide.road_half_width = ROAD_HALF_WIDTH
		guide.mirrored = i % 2 == 1
		_add(lane, guide, "Guide")
		var zone := Area3D.new()
		zone.position = _curves[i].get_point_position(0) + Vector3.UP * 2.0
		zone.collision_layer = 0
		zone.collision_mask = 0
		zone.add_to_group(&"spawn_zone", true)
		if i == 0:
			zone.add_to_group(&"spawn_zone_main", true)
			zone.add_to_group(&"level", true)
		zone.set_meta(&"lane", NodePath("../LaneCurve%d" % (i + 1)))
		_add(_level, zone, "Lane%d" % (i + 1))
		var side := LANE_HALF_WIDTH[i] * 1.5
		var box := BoxShape3D.new()
		box.size = Vector3(side, 4.0, side)
		_collision(zone, "CollisionShape3D", box, Vector3.ZERO)
		var circle := _instance(CIRCLE_SCENE) as Node3D
		circle.position = Vector3(0, -2, 0)
		circle.set(&"radius", LANE_HALF_WIDTH[i] * 0.85)
		_add(zone, circle, "Circle")


func _build_slots() -> void:
	var slots := SlotManager.new()
	var ids: Array[StringName] = []
	for i in _pedestal_spots.size():
		ids.append(StringName("W%d" % (i + 1)))
	slots.required_wall_ids = ids
	_add(_level, slots, "Slots")
	for i in ids.size():
		var slot := _instance(SLOT_SCENE) as Slot
		slot.slot_id = ids[i]
		slot.position = _pedestal_spots[i] + Vector3.UP * 0.02
		_add(slots, slot, String(ids[i]))


func _build_markers() -> void:
	var markers := Node3D.new()
	_add(_level, markers, "Markers")
	var out := _curves[0].sample_baked(_curves[0].get_baked_length() - 3.0).normalized()
	_marker(markers, "CameraStart", Vector3.ZERO)
	var deploy := _marker(markers, "DeployPoint", out * (HOME + 3.0))
	deploy.basis = Basis.looking_at(out)
	_marker(markers, "CommandPost", Vector3.UP * COMMAND_POST_HEIGHT)
	var zone := Area3D.new()
	zone.position = Vector3.UP * 2.0
	zone.collision_layer = 0
	zone.collision_mask = 2
	_add(markers, zone, "ReturnZone")
	var near := CylinderShape3D.new()
	near.radius = HOME + 5.0
	near.height = 4.0
	_collision(zone, "CollisionShape3D", near, Vector3.ZERO)
	var boss := _marker(markers, "BossSpawnPoint", _curves[0].get_point_position(0), &"boss_spawn_point")
	boss.basis = Basis.looking_at(-boss.position.normalized())
	for i in _curves.size():
		var mouth := _curves[i].get_point_position(_curves[i].point_count - 1).normalized()
		_marker(markers, "BossMeleePoint%d" % (i + 1), mouth * (HOME + 2.2), &"boss_melee_point")
	_marker(_level, "FortressSpawn", Vector3.ZERO)


## What stands inside the barrier: the core with the big crystal, the anvil and the merchant.
func _build_home() -> void:
	var town := TownArea.new()
	_add(_level, town, "TownArea")
	var outline := PackedVector2Array()
	for i in 48:
		outline.append(Vector2.RIGHT.rotated(TAU * i / 48.0) * (HOME + 1.0))
	town.boundary = outline
	town.gate = _add(town, RingGate.new(), "Gate") as RingGate
	town.gate.set(&"radius", HOME)
	town.revive_point = _marker(town, "RevivePoint", at(Vector2(3.2, 34)))
	town.entry_point = _marker(town, "EntryPoint", at(Vector2(4.2, -94)))
	# The beacon over the middle only shows from outside; inside, every way leads out.
	town.inside_gate_range = HOME + 2.0
	town.outside_gate_range = HOME + 2.0
	var bounds := CameraBounds.new()
	bounds.size = Vector2(HOME, HOME) * 2.0
	bounds.frontline_depth = HOME * 2.0
	town.camera_bounds = _add(town, bounds, "CameraBounds") as CameraBounds
	town.smithy_point = _marker(town, "SmithyPoint", at(Vector2(3.0, 130)))
	town.shop_point = _marker(town, "ShopPoint", at(Vector2(2.9, -140)))
	# Named, as the tallest mesh by the two spots is the curtain of the barrier.
	var stalls := _level.get_node(^"Dressing/Home")
	town.shop_models = [stalls.get_node(^"15_Merchant_Prop"), stalls.get_node(^"15_Merchant")]
	town.smithy_models = [stalls.get_node(^"14_Anvil")]

	var home := StaticBody3D.new()
	home.collision_mask = 0
	_add(_level, home, "Home")
	var core := CylinderShape3D.new()
	core.radius = 1.35
	core.height = 3.0
	_collision(home, "CoreShape", core, Vector3.UP * 1.5)

	var anvil := at(Vector2(4.8, 130))
	var anvil_shape := CylinderShape3D.new()
	anvil_shape.radius = 0.8
	anvil_shape.height = 2.0
	_collision(home, "AnvilShape", anvil_shape, anvil + Vector3.UP)

	var table := CylinderShape3D.new()
	table.radius = 0.9
	table.height = 2.0
	_collision(home, "MerchantShape", table, at(Vector2(4.6, -140)) + Vector3.UP)


func _build_managers() -> void:
	for called in MANAGERS:
		_add(_level, MANAGERS[called].new() as Node, called)
	_add(_level, _instance(EXPLOSION_FX), "EnemyExplosionFxManager")
	_add(_level, _instance(SLAM_FX), "BossSlamFxManager")
	_add(_level, _instance(POOL_SCENE), "ProjectilePool")
	for called: String in ["LaneWarning", "SummonFxManager"]:
		_level.get_node(called).process_mode = Node.PROCESS_MODE_PAUSABLE
	var layer := CanvasLayer.new()
	layer.layer = 5
	_add(_level, layer, "DamageNumbers")
	var numbers := (load("res://art/vfx/damage_number_layer.gd") as GDScript).new() as Control
	numbers.set_anchors_preset(Control.PRESET_FULL_RECT)
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(layer, numbers, "DamageNumberLayer")


func _build_darkness() -> void:
	var rule := DarknessRule.new()
	rule.data = load("res://data/config/darkness.tres") as DarknessData
	rule.home_light = HOME_LIGHT
	rule.silhouette = load("res://art/materials/dark_silhouette.tres") as Material
	rule.shell_material = load("res://art/materials/dark_point_shell.tres") as ShaderMaterial
	var eyes := QuadMesh.new()
	eyes.size = Vector2(1.6, 0.8)
	eyes.material = load("res://art/materials/dark_eyes.tres") as Material
	rule.eyes_mesh = eyes
	_add(_level, rule, "Darkness")
	var quad := MeshInstance3D.new()
	var screen := QuadMesh.new()
	screen.size = Vector2(2, 2)
	quad.mesh = screen
	quad.material_override = load("res://art/materials/darkness.tres") as Material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 16384.0
	quad.ignore_occlusion_culling = true
	rule.overlay = _add(rule, quad, "Overlay") as MeshInstance3D


## The room of the Hazard Trial; its floor and walls join the navmesh bake by their nav_source group.
func _build_hazard_room() -> void:
	var room := _instance(HAZARD_ROOM) as HazardRoom
	room.position = HAZARD_AT
	room.rotation_degrees.y = HAZARD_TURN_DEG
	room.sun = _level.get_node(^"DirectionalLight3D") as DirectionalLight3D
	_add(_level, room, "HazardRoom")


## The sacrifice rules and the fixed altar.
func _build_sacrifice() -> void:
	var rules := DemonRules.new()
	rules.data = load("res://data/config/demon_rules.tres") as DemonRulesData
	_add(_level, rules, "DemonRules")
	var altar := _instance(ALTAR_SCENE) as DemonAltar
	altar.position = at(ALTAR)
	_add(rules, altar, "Altar")


## Lane, how far along it, side: as _beside_lane takes them.
func _lamp_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for lane in range(1, LANES.size() + 1):
		for side: float in [1.0, -1.0]:
			spots.append(Vector3(lane, LAMPS_ALONG, side))
	return spots


func _build_lamps() -> void:
	var lamps := SoulLamps.new()
	lamps.data = load("res://data/config/darkness.tres") as DarknessData
	_add(_level, lamps, "SoulLamps")
	for spot in _lamp_spots():
		var lamp := _instance(LAMP_SCENE) as SoulLamp
		lamp.position = _beside_lane(spot, LAMP_OUT)
		lamp.lane = StringName("LaneCurve%d" % int(spot.x))
		_add(lamps, lamp, "Lamp%d" % (lamps.get_child_count() + 1))
#endregion


#region Navigation
func _nav_mesh(agent_radius: float) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = &"nav_source"
	mesh.agent_radius = agent_radius
	return mesh


func _bake(region: NavigationRegion3D, path: String) -> void:
	region.bake_navigation_mesh(false)
	var mesh := region.navigation_mesh
	var before := mesh.get_polygon_count()
	_keep_reachable(mesh)
	var saved := _save(mesh, path)
	mesh.take_over_path(path)
	print("[build] %s: %d of %d polygons, %s" % [path, mesh.get_polygon_count(), before, error_string(saved)])


## Drops everything not joined to the first lane's spawn zone or to the Hazard Trial room: the tops of the rocks
## and the hollow insides of the rocks and the barrier, where a unit pushed off the mesh could be put back.
func _keep_reachable(mesh: NavigationMesh) -> void:
	var points := mesh.get_vertices()
	var polygons: Array[PackedInt32Array] = []
	var by_edge: Dictionary[Vector2i, Array] = {}
	# One walkable polygon of each piece of ground that is played on.
	var seeds: Array[Vector3] = [_curves[0].get_point_position(0), HAZARD_AT]
	var starts: Array[int] = [-1, -1]
	var nearest: Array[float] = [INF, INF]
	for i in mesh.get_polygon_count():
		var polygon := mesh.get_polygon(i)
		polygons.append(polygon)
		var middle := Vector3.ZERO
		for k in polygon.size():
			middle += points[polygon[k]] / polygon.size()
			var a := polygon[k]
			var b := polygon[(k + 1) % polygon.size()]
			var edge := Vector2i(mini(a, b), maxi(a, b))
			if not by_edge.has(edge):
				by_edge[edge] = []
			by_edge[edge].append(i)
		for s in seeds.size():
			if middle.y < 1.0 and middle.distance_to(seeds[s]) < nearest[s]:
				nearest[s] = middle.distance_to(seeds[s])
				starts[s] = i
	var kept: Dictionary[int, bool] = {}
	var queue: Array[int] = []
	for start in starts:
		kept[start] = true
		queue.append(start)
	while not queue.is_empty():
		var polygon := polygons[queue.pop_back()]
		for k in polygon.size():
			var a := polygon[k]
			var b := polygon[(k + 1) % polygon.size()]
			for next: int in by_edge[Vector2i(mini(a, b), maxi(a, b))]:
				if not kept.has(next):
					kept[next] = true
					queue.append(next)
	var moved: Dictionary[int, int] = {}
	var used := PackedVector3Array()
	mesh.clear_polygons()
	for i in polygons.size():
		if not kept.has(i):
			continue
		var polygon := polygons[i]
		for k in polygon.size():
			if not moved.has(polygon[k]):
				moved[polygon[k]] = used.size()
				used.append(points[polygon[k]])
			polygon[k] = moved[polygon[k]]
		mesh.add_polygon(polygon)
	mesh.set_vertices(used)
#endregion
