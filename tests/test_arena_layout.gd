extends Node

## Automated test runner for the arena level (levels/arena/arena_level.tscn):
## - the navmesh stays between the river banks, except on the two earth causeways to the side lanes'
##   glades, and stops a little behind the cave mouth
## - both navmeshes reach the gate (normal agents) and boss_melee_point (large agent) from
##   across the spawn zone, and no path leads past the city wall
## - the spawn zone sits in front of the cave, BossSpawnPoint inside it
## - three spawn lanes: the main one before the cave (spawn_zone_main) and one by each river
##   bank, each with its summoning circle and its own lane_curve to the gate, none on a grid cell
## - lane_curve runs from the cave to the gate, the return zone and the command post sit at the gate
## - W1-W4 are the WALL slots, on the square pads of the fortress model, and the command post
##   keeps 3 m from every slot
## - boss_melee_point is 1.6-2.0 m from the Fortress face
## - the camera opens PREP on its CameraStart marker
## - Grunts spawned across every spawn zone all reach the gate
## - the level has its weather, wired to its environment, sun and camera, clear until wave 6
## - wave_lane_chosen lights the circle of that lane only; it stays lit through the pauses between
##   spawn groups and goes out once the last unit of its wave has spawned, even when the next wave
##   was started early on another lane and still fills the shared queue
## Headless it runs the checks and quits.

## The three spawn zones, the main one first, and the lane_curve each one feeds.
const SPAWN_ZONES: Array[String] = ["SpawnMain", "SpawnNorth", "SpawnSouth"]

const LEVEL_SCENE: PackedScene = preload("res://levels/arena/arena_level.tscn")
const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
## x of the Fortress hit box face, where the gate is.
const FORTRESS_FACE_X := -16.9
## The river centre lines wander round z = +-25; the inner banks stay inside that.
const RIVER_HALF_DEPTH := 25.0
## The causeways cross both rivers at this x; past the rivers the navmesh only covers them and
## their glades, which end at GLADE_FAR_Z.
const CROSSING_X := 24.0
const GLADE_HALF_WIDTH := 7.0
const GLADE_FAR_Z := 38.5
## The city wall behind the Fortress; nothing may walk past it.
const CITY_WALL_X := -19.9
## The cave mouth is at x 42.6; the navmesh may reach a few metres into it, no further.
const NAV_END_X := 48.0
## The Hazard Trial room is far away at z 100; navmesh past this belongs to it.
const ARENA_Z_LIMIT := 40.0
const NAV_LAYER_NORMAL := 1
const NAV_LAYER_LARGE := 2

@export var quit_when_done := DisplayServer.get_name() == "headless"

## Stands in for the wave manager: only the spawn queue count per wave label is read.
class FakeWaveManager extends Node:
	var queued: Dictionary = {}
	func has_queued_units(wave_num: int) -> bool:
		return queued.get(wave_num, 0) > 0


## A spawned unit as the lane warning sees it: a position and its wave label.
class LabelledUnit extends Node3D:
	var spawn_wave: int = 1


var passes: int = 0
var fails: int = 0
var _level: Node3D


func _ready() -> void:
	print("\n=======================================================")
	print("       ARENA LAYOUT TEST                               ")
	print("=======================================================")
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	# Wait until the navigation map has synced the level's regions (see test_corridor_layout).
	var map := _level.get_world_3d().navigation_map
	var probe := _spawn_centre()
	var start_iteration := NavigationServer3D.map_get_iteration_id(map)
	for i in 120:
		await get_tree().physics_frame
		if i >= 4 and NavigationServer3D.map_get_iteration_id(map) > start_iteration \
				and NavigationServer3D.map_get_closest_point(map, probe).distance_to(probe) < 1.0:
			break

	test_navmesh_bounds()
	test_nav_paths()
	test_old_walls()
	test_supply_obstacles()
	test_spawn_zone()
	test_spawn_lanes()
	test_markers()
	test_wall_slots()
	test_boss_melee_point()
	test_camera_start()
	test_weather()
	await test_grunts_reach_gate()
	await test_lane_warning()
	test_lane_warning_early_next_wave()
	test_has_queued_units()

	Engine.time_scale = 1.0
	_level.queue_free()
	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Tests
func test_navmesh_bounds() -> void:
	for region_name in ["NavigationRegion3D", "NavigationRegionLarge"]:
		var region: NavigationRegion3D = _level.get_node(region_name)
		# Ground only: the tops of the wall and Fortress boxes are unreachable islands.
		var arena := Array(region.navigation_mesh.get_vertices()).filter(func(v: Vector3) -> bool: return v.z < ARENA_Z_LIMIT and v.y < 1.0)
		var max_x: float = arena.map(func(v: Vector3) -> float: return v.x).max()
		var field := arena.filter(func(v: Vector3) -> bool: return absf(v.x - CROSSING_X) > GLADE_HALF_WIDTH + 0.01)
		var max_z: float = field.map(func(v: Vector3) -> float: return absf(v.z)).max()
		var crossing := arena.filter(func(v: Vector3) -> bool: return absf(v.x - CROSSING_X) <= GLADE_HALF_WIDTH + 0.01)
		var far_z: float = crossing.map(func(v: Vector3) -> float: return absf(v.z)).max()
		assert_true(max_x <= NAV_END_X, "%s stops just behind the cave mouth (x %.1f)" % [region_name, max_x])
		assert_true(max_z <= RIVER_HALF_DEPTH, "%s stays between the river banks away from the causeways (|z| %.1f)" % [region_name, max_z])
		assert_true(far_z <= GLADE_FAR_Z, "%s ends in the glades past the causeways (|z| %.1f)" % [region_name, far_z])


func test_nav_paths() -> void:
	var gate := Vector3(FORTRESS_FACE_X + 0.6, 0, 0)
	var boss_point: Marker3D = _level.get_node("Markers/BossMeleePoint")
	var normal_ok := true
	var large_ok := true
	for from in _all_spawn_samples():
		var to_gate := _path(from, gate, NAV_LAYER_NORMAL)
		normal_ok = normal_ok and not to_gate.is_empty() and _flat(to_gate[-1]).distance_to(_flat(gate)) < 0.6
		var to_point := _path(from, boss_point.global_position, NAV_LAYER_LARGE)
		large_ok = large_ok and not to_point.is_empty() \
			and _flat(to_point[-1]).distance_to(_flat(boss_point.global_position)) < 0.6
	assert_true(normal_ok, "normal navmesh reaches the gate from across every spawn zone")
	assert_true(large_ok, "large-agent navmesh reaches boss_melee_point from across every spawn zone")
	var walled_in := true
	for zone_name in SPAWN_ZONES:
		var behind := _path(_zone_centre(zone_name), Vector3(-30, 0, 0), NAV_LAYER_NORMAL)
		walled_in = walled_in and (behind.is_empty() or behind[-1].x > CITY_WALL_X)
	assert_true(walled_in, "no navmesh path from any spawn zone leads past the city wall")
	# Nothing walks off a causeway into the river: a point in the water beside it is not reachable.
	var dry := true
	for zone_name in ["SpawnNorth", "SpawnSouth"]:
		var c := _zone_centre(zone_name)
		var water := Vector3(CROSSING_X + 8.0, 0, signf(c.z) * 25.5)
		var into := _path(c, water, NAV_LAYER_NORMAL)
		dry = dry and (into.is_empty() or _flat(into[-1]).distance_to(_flat(water)) > 1.5)
	assert_true(dry, "the river beside the causeways cannot be walked")


func test_old_walls() -> void:
	var space := _level.get_world_3d().direct_space_state
	for side in [-1, 1]:
		var gap := 13.0 if side < 0 else 15.3
		for depth in [11.0, 17.5, 19.7, gap]:
			var start := Vector3(23, 0.7, side * depth)
			var end := Vector3(33, 0.7, side * depth)
			var ray := PhysicsRayQueryParameters3D.create(start, end, 1)
			assert_true(space.intersect_ray(ray).is_empty() == (depth == gap),
				"old wall collision matches rubble at z %.1f" % start.z)
			for layer in [NAV_LAYER_NORMAL, NAV_LAYER_LARGE]:
				var path := _path(start, end, layer)
				var clear := true
				var through_gap := false
				for i in range(1, path.size()):
					var a := Vector3(path[i - 1].x, 0.7, path[i - 1].z)
					var b := Vector3(path[i].x, 0.7, path[i].z)
					if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty():
						clear = false
					if a.x < 28.0 and b.x >= 28.0:
						var crossing := lerpf(a.z, b.z, inverse_lerp(a.x, b.x, 28.0))
						through_gap = absf(crossing - side * gap) < 1.0
				assert_true(not path.is_empty() and _flat(path[-1]).distance_to(_flat(end)) < 0.6
					and clear and (depth != gap or through_gap == (layer == NAV_LAYER_NORMAL)),
					"old wall route at z %.1f layer %d" % [start.z, layer])


func test_supply_obstacles() -> void:
	var space := _level.get_world_3d().direct_space_state
	for prop in ["GateRepairs", "GateSupplies", "WreckedCart"]:
		var body: StaticBody3D = _level.get_node("Arena/Dressing/" + prop + "/Body")
		for shape in body.get_children():
			var center: Vector3 = shape.global_position
			var ray := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 3.0, center, 1)
			assert_true(space.intersect_ray(ray).get("collider") == body, "%s blocks movement" % shape.name)
		# Cross the footprint from the river side towards the centre lane.
		var origin := body.global_position
		var offset := Vector3.BACK * signf(origin.z)
		var start := origin + offset * 4.0
		var end := origin - offset * 5.0
		for layer in [NAV_LAYER_NORMAL, NAV_LAYER_LARGE]:
			var path := _path(start, end, layer)
			var clear := not path.is_empty() and _flat(path[-1]).distance_to(_flat(end)) < 0.6
			for i in range(1, path.size()):
				var a := Vector3(path[i - 1].x, 0.4, path[i - 1].z)
				var b := Vector3(path[i].x, 0.4, path[i].z)
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty():
					clear = false
			assert_true(clear, "%s detour on navigation layer %d" % [prop, layer])


func test_spawn_zone() -> void:
	var cave: Node3D = _level.get_node("Arena/EnemyCave/ExitIntoArena")
	var gap := _flat(_spawn_centre()).distance_to(_flat(cave.global_position))
	assert_true(gap < 8.0, "the spawn zone sits in front of the cave (%.1f m from its mouth)" % gap)
	var point: Marker3D = _level.get_node("Markers/BossSpawnPoint")
	var spawn: Area3D = _level.get_node("SpawnMain")
	var box := (spawn.get_child(0) as CollisionShape3D).shape as BoxShape3D
	var local := spawn.global_transform.affine_inverse() * point.global_position
	assert_true(absf(local.x) < box.size.x * 0.5 and absf(local.z) < box.size.z * 0.5, "BossSpawnPoint is inside the spawn zone")
	assert_true(point.is_in_group(&"boss_spawn_point"), "BossSpawnPoint is in its group")


func test_spawn_lanes() -> void:
	var zones := get_tree().get_nodes_in_group(&"spawn_zone")
	assert_true(zones.size() == 3, "the arena has three spawn zones (%d)" % zones.size())
	assert_true(zones[0] == _level.get_node("SpawnMain"), "the main spawn zone is the first of its group")
	var main := get_tree().get_nodes_in_group(&"spawn_zone_main")
	assert_true(main.size() == 1 and main[0] == _level.get_node("SpawnMain"), "only the zone before the cave is spawn_zone_main")
	for zone_name in ["SpawnNorth", "SpawnSouth"]:
		var z := absf(_zone_centre(zone_name).z)
		assert_true(z > RIVER_HALF_DEPTH + 3.0, "%s is in the woods past the river (|z| %.1f)" % [zone_name, z])
	var lanes_ok := true
	var circles_ok := true
	for zone_name in SPAWN_ZONES:
		var zone: Area3D = _level.get_node(zone_name)
		var lane := zone.get_node_or_null(zone.get_meta(&"lane", NodePath())) as Path3D
		if lane == null or not lane.is_in_group(&"lane_curve"):
			lanes_ok = false
			continue
		var start := _flat(lane.to_global(lane.curve.get_point_position(0)))
		var end := lane.to_global(lane.curve.get_point_position(lane.curve.point_count - 1))
		lanes_ok = lanes_ok and start.distance_to(_flat(zone.global_position)) < 5.5 				and absf(end.x - FORTRESS_FACE_X) < 0.5
		var circle := zone.get_node_or_null("Circle") as SpawnCircle
		circles_ok = circles_ok and circle != null and circle.is_in_group(&"spawn_circle") 				and absf(circle.global_position.y) < 0.1 and not circle.awake
	assert_true(lanes_ok, "each spawn zone has its own lane_curve from the zone to the gate")
	var open_ok := SPAWN_ZONES.all(func(zone_name: String) -> bool:
		return _level.get_node(zone_name).get_meta(&"commander_may_enter", false))
	assert_true(open_ok, "every spawn zone is open to the commander")
	assert_true(circles_ok, "each spawn zone has a sleeping summoning circle on the ground")
	var free_of_cells := true
	for node in _level.get_node("Slots").find_children("*", "", true, false):
		if node is Slot and node.zone != Enums.SlotZone.WALL:
			for zone_name in SPAWN_ZONES:
				free_of_cells = free_of_cells and not _inside_zone(zone_name, node.global_position)
	assert_true(free_of_cells, "no grid cell lies in a spawn zone")


func test_markers() -> void:
	var lane: Path3D = _level.get_node("LaneCurve")
	var start := lane.to_global(lane.curve.get_point_position(0))
	var gate_end := lane.to_global(lane.curve.get_point_position(lane.curve.point_count - 1))
	assert_true(start.x > 38.0 and absf(gate_end.x - FORTRESS_FACE_X) < 0.5, "lane_curve runs from the cave to the gate")
	var zone: Area3D = _level.get_node("Markers/ReturnZone")
	var radius := ((zone.get_node("CollisionShape3D") as CollisionShape3D).shape as CylinderShape3D).radius
	assert_true(_flat(zone.global_position).distance_to(Vector2(FORTRESS_FACE_X, 0)) <= radius, "the return zone covers the gate")
	var post: Marker3D = _level.get_node("Markers/CommandPost")
	assert_true(post.global_position.x < FORTRESS_FACE_X and post.global_position.y > 5.0, "the command post stands on top of the gatehouse")


func test_wall_slots() -> void:
	var walls: Array[Slot] = []
	var all: Array[Slot] = []
	for node in _level.get_node("Slots").find_children("*", "", true, false):
		if node is Slot:
			all.append(node)
			if node.zone == Enums.SlotZone.WALL:
				walls.append(node)
	var ids := walls.map(func(w: Slot) -> String: return String(w.slot_id))
	ids.sort()
	assert_true(ids == ["W1", "W2", "W3", "W4"], "W1-W4 are the WALL slots (%s)" % ", ".join(ids))
	var pads := _level.get_node("Arena/Fortress").find_children("TowerPad", "", true, false)
	var on_pads := true
	for w in walls:
		var nearest := INF
		for pad: Node3D in pads:
			nearest = minf(nearest, w.global_position.distance_to(pad.global_position))
		on_pads = on_pads and nearest < 0.2
	assert_true(on_pads, "every WALL slot sits on a square pad of the fortress model")
	var post: Marker3D = _level.get_node("Markers/CommandPost")
	var nearest_slot := INF
	for slot in all:
		nearest_slot = minf(nearest_slot, slot.global_position.distance_to(post.global_position))
	assert_true(nearest_slot >= 3.0 - 0.001, "the command post is at least 3 m from every slot (nearest %.2f m)" % nearest_slot)


func test_boss_melee_point() -> void:
	var point: Marker3D = _level.get_node("Markers/BossMeleePoint")
	var gap := point.global_position.x - FORTRESS_FACE_X
	assert_true(gap >= 1.6 - 0.001 and gap <= 2.0 + 0.001 and absf(point.global_position.z) < 0.01,
		"boss_melee_point is %.2f m from the Fortress face, in the middle of the gate (1.6-2.0 m)" % gap)
	assert_true(point.is_in_group(&"boss_melee_point"), "boss_melee_point is in its group")


func test_camera_start() -> void:
	var bounds: CameraBounds = _level.get_node("CameraBounds")
	var start: Node3D = _level.get_node("Markers/CameraStart")
	assert_true(bounds.prep_focus == start, "the camera opens PREP on the CameraStart marker")
	assert_true(bounds.get_rect().has_point(_flat(start.global_position)), "CameraStart is inside the camera bounds")


func test_weather() -> void:
	var weather := _level.get_node_or_null("Weather") as WeatherController
	assert_true(weather != null, "the arena has a weather controller")
	if weather == null:
		return
	assert_true(weather.world == _level.get_node("Environment") and weather.sun == _level.get_node("DirectionalLight3D")
			and weather.camera_rig == _level.get_node("CameraRig"), "the weather works on the level's environment, sun and camera")
	assert_true(weather.weathers.size() == 4, "the four weathers are listed (%d)" % weather.weathers.size())
	assert_true(weather.current == WeatherController.CLEAR and weather.weather_for_wave(5, 1) == WeatherController.CLEAR
			and weather.weather_for_wave(6, 1) != WeatherController.CLEAR, "the arena is clear until wave 6")


func test_grunts_reach_gate() -> void:
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	var grunts: Array[Enemy] = []
	for from in _all_spawn_samples():
		var g := GRUNT_SCENE.instantiate() as Enemy
		g.data = g.data.duplicate()
		g.data.target_rules = [&"FORTRESS"] as Array[StringName]
		g.position = from + Vector3.UP * 0.1
		_level.add_child(g)
		g.spawn_grace = false
		g.is_in_spawn_zone = false
		g.change_state(Enums.EnemyState.ADVANCE)
		grunts.append(g)
	Engine.time_scale = 3.0
	var elapsed := 0.0
	var near_gate := func(g: Enemy) -> bool: return g.global_position.x < FORTRESS_FACE_X + 5.0
	while elapsed < 45.0:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		if grunts.all(near_gate):
			break
	Engine.time_scale = 1.0
	var at_gate := grunts.filter(near_gate).size()
	assert_true(at_gate == grunts.size(),
		"Grunts spawned across every spawn zone all reach the gate (%d / %d in %.1f s game time)" % [at_gate, grunts.size(), elapsed])
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)


func test_lane_warning() -> void:
	var circle := func(zone_name: String) -> SpawnCircle: return _level.get_node(zone_name + "/Circle")
	# A unit appearing in the north zone, as the wave manager would spawn it.
	var unit := Node3D.new()
	_level.add_child(unit)
	unit.global_position = _zone_centre("SpawnNorth")
	EventBus.wave_lane_chosen.emit(7, &"SpawnNorth")
	assert_true(circle.call("SpawnNorth").awake and not circle.call("SpawnMain").awake
			and not circle.call("SpawnSouth").awake, "wave_lane_chosen lights only that lane's circle")
	EventBus.enemy_count_changed.emit(0, 0, 0)
	assert_true(circle.call("SpawnNorth").awake, "the circle stays lit until its wave starts")
	EventBus.wave_started.emit(7, false)
	EventBus.enemy_count_changed.emit(0, 12, 12)
	EventBus.enemy_spawned.emit(unit)
	EventBus.enemy_count_changed.emit(1, 11, 12)
	# A pause between spawn groups longer than group_pause (3 s) must not put it out.
	await get_tree().create_timer(3.5).timeout
	assert_true(circle.call("SpawnNorth").awake, "it stays lit through the pause between spawn groups")
	EventBus.wave_lane_chosen.emit(8, &"SpawnNorth")
	EventBus.enemy_spawned.emit(unit)
	EventBus.enemy_count_changed.emit(12, 0, 12)
	assert_true(circle.call("SpawnNorth").awake, "the same lane chosen for the next wave stays lit")
	EventBus.wave_started.emit(8, false)
	EventBus.enemy_count_changed.emit(12, 6, 6)
	EventBus.enemy_spawned.emit(unit)
	EventBus.enemy_count_changed.emit(13, 5, 6)
	assert_true(circle.call("SpawnNorth").awake, "it stays lit while units of its wave are still queued")
	EventBus.enemy_count_changed.emit(18, 0, 6)
	await get_tree().create_timer(0.8).timeout
	assert_true(not circle.call("SpawnNorth").awake, "the circle goes out once the last unit of its wave has spawned")
	unit.queue_free()
#endregion


## Wave 4 starts early on another lane while wave 3 still spawns: wave 3's circle goes out with
## its own last unit, although the shared queue still holds wave 4.
func test_lane_warning_early_next_wave() -> void:
	var circle := func(zone_name: String) -> SpawnCircle: return _level.get_node(zone_name + "/Circle")
	var manager := FakeWaveManager.new()
	manager.add_to_group(&"wave_manager")
	add_child(manager)
	var spawn := func(wave: int, zone_name: String) -> void:
		var unit := LabelledUnit.new()
		unit.spawn_wave = wave
		_level.add_child(unit)
		unit.global_position = _zone_centre(zone_name)
		manager.queued[wave] = manager.queued.get(wave, 0) - 1
		EventBus.enemy_spawned.emit(unit)
		var left := 0
		for w: int in manager.queued:
			left += maxi(0, manager.queued[w])
		EventBus.enemy_count_changed.emit(1, left, 10)
		unit.queue_free()

	EventBus.wave_lane_chosen.emit(3, &"SpawnSouth")
	manager.queued[3] = 3
	EventBus.wave_started.emit(3, false)
	EventBus.wave_lane_chosen.emit(4, &"SpawnNorth")
	spawn.call(3, "SpawnSouth")
	assert_true(circle.call("SpawnSouth").awake and circle.call("SpawnNorth").awake, "early start: wave 3 lit while it spawns, wave 4 lit ahead")

	# Wave 4 starts early on the north lane; its units join the same queue.
	manager.queued[4] = 4
	EventBus.wave_started.emit(4, false)
	EventBus.wave_lane_chosen.emit(5, &"SpawnMain")
	spawn.call(3, "SpawnSouth")
	assert_true(circle.call("SpawnSouth").awake, "early start: wave 3 stays lit while one of its units is queued")
	spawn.call(3, "SpawnSouth")
	assert_true(not circle.call("SpawnSouth").awake, "early start: wave 3 goes out with its own last unit, wave 4 still queued")
	assert_true(circle.call("SpawnNorth").awake and circle.call("SpawnMain").awake, "early start: wave 4 and the announced wave 5 stay lit")
	for i in 4:
		spawn.call(4, "SpawnNorth")
	assert_true(not circle.call("SpawnNorth").awake, "early start: wave 4 goes out with its last unit")
	assert_true(circle.call("SpawnMain").awake, "early start: wave 5 stays lit until it spawns")
	circle.call("SpawnMain").warn(false)
	manager.free()


func test_has_queued_units() -> void:
	var wm := WaveManager.new()
	wm._latest_started_wave = 4
	wm.spawn_queue = [GRUNT_SCENE, GRUNT_SCENE, GRUNT_SCENE]
	wm._spawn_waves = [3, 4]
	assert_true(wm.has_queued_units(3) and wm.has_queued_units(4), "has_queued_units sees both labels in the queue")
	wm.spawn_queue.pop_front()
	wm._spawn_waves.pop_front()
	assert_true(not wm.has_queued_units(3) and wm.has_queued_units(4), "has_queued_units drops wave 3 once its last unit left the queue")
	assert_true(wm._spawn_waves.size() == 1, "has_queued_units does not change the labels")
	wm.free()


func _spawn_centre() -> Vector3:
	return _zone_centre("SpawnMain")


func _zone_centre(zone_name: String) -> Vector3:
	var p := (_level.get_node(zone_name) as Node3D).global_position
	return Vector3(p.x, 0, p.z)


func _zone_half(zone_name: String) -> Vector3:
	var shape := _level.get_node(zone_name).get_node("CollisionShape3D") as CollisionShape3D
	return (shape.shape as BoxShape3D).size * 0.5


func _inside_zone(zone_name: String, point: Vector3) -> bool:
	var local := point - _zone_centre(zone_name)
	var half := _zone_half(zone_name)
	return absf(local.x) < half.x and absf(local.z) < half.z


## Centre and four inner corners of a spawn zone, on the ground.
func _spawn_samples(zone_name := "SpawnMain") -> Array[Vector3]:
	var half := _zone_half(zone_name) - Vector3(1, 0, 1)
	var c := _zone_centre(zone_name)
	var out: Array[Vector3] = [c]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(c + Vector3(half.x * sx, 0, half.z * sz))
	return out


func _all_spawn_samples() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for zone_name in SPAWN_ZONES:
		out.append_array(_spawn_samples(zone_name))
	return out


func _path(from: Vector3, to: Vector3, layers: int) -> PackedVector3Array:
	var map := _level.get_world_3d().navigation_map
	return NavigationServer3D.map_get_path(map, from, to, true, layers)


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
