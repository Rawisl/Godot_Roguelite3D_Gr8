extends Node

## Automated test runner for the wave route on the ground (ui/world/enemy_route.gd) and the spawn
## triangles at the screen edge (ui/hud/parts/offscreen_indicators.gd), on the arena level:
## - nothing shows before a wave starts
## - when a wave starts, one route is drawn from each spawn zone the wave uses to the gate: one for a
##   scripted wave, every zone of an endless wave
## - one red triangle points at each of those zones while it is outside the camera frame
## - routes and triangles go once their show time has passed
## Headless it runs the checks and quits.

const LEVEL_SCENE: PackedScene = preload("res://levels/arena/arena_level.tscn")
const INDICATORS_SCENE: PackedScene = preload("res://ui/hud/parts/offscreen_indicators.tscn")
const SCRIPTED_WAVE := 3
const ENDLESS_WAVE := 31

var passes: int = 0
var fails: int = 0
var _level: Node3D
var _waves: WaveManager
var _route: EnemyRoute
var _indicators: Control


func _ready() -> void:
	print("\n=======================================================")
	print("       WAVE ROUTE AND SPAWN TRIANGLES TEST              ")
	print("=======================================================")
	TimeManager.reset()
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	var map := _level.get_world_3d().navigation_map
	for i in 120:
		await get_tree().physics_frame
		if i >= 4 and NavigationServer3D.map_get_iteration_id(map) > 0:
			break
	_waves = WaveManager.new()
	add_child(_waves)
	_waves._collect_spawn_zones()
	_waves.run_seed = 3
	_route = EnemyRoute.new()
	add_child(_route)
	var layer := CanvasLayer.new()
	add_child(layer)
	_indicators = INDICATORS_SCENE.instantiate()
	layer.add_child(_indicators)
	_indicators.size = Vector2(1280, 720)
	# Looks straight down at the Fortress from close by: every spawn zone is off screen.
	var cam := Camera3D.new()
	add_child(cam)
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	cam.global_position = fortress.global_position + Vector3(0, 12, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.make_current()
	await _frames(3)

	await test_nothing_before_wave()
	await test_scripted_wave()
	await test_endless_wave()
	await test_hides_after_show_time()

	print("=======================================================")
	print("WAVE ROUTE TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	TimeManager.reset()
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
	await get_tree().process_frame


func _start_wave(wave: int) -> void:
	EventBus.wave_started.emit(wave, _waves.is_boss_wave(wave))
	await _frames(4)


## True when every route ends at the gate and each starts near a different zone of the wave.
func _routes_match(wave: int) -> bool:
	var zones := _waves.get_wave_zones(wave)
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	var gate := fortress.get_melee_slot_position(fortress)
	var unmatched: Array[Area3D] = zones.duplicate()
	for points: PackedVector3Array in _route._routes:
		if points[points.size() - 1].distance_to(gate) > 3.0:
			return false
		var nearest: Area3D = null
		for zone in unmatched:
			if nearest == null or zone.global_position.distance_to(points[0]) < nearest.global_position.distance_to(points[0]):
				nearest = zone
		if nearest == null or nearest.global_position.distance_to(points[0]) > 6.0:
			return false
		unmatched.erase(nearest)
	return unmatched.is_empty()


func test_nothing_before_wave() -> void:
	print("\n[GROUP 1] Nothing shows before a wave starts")
	EventBus.run_started.emit()
	_route.refresh()
	await _frames(2)
	assert_true(_route.route_count() == 0 and not _route.visible, "no route before the first wave starts")
	assert_true(_indicators.spawn_arrow_count() == 0, "no spawn triangle before the first wave starts")


func test_scripted_wave() -> void:
	print("\n[GROUP 2] A scripted wave: one route, one triangle")
	await _start_wave(SCRIPTED_WAVE)
	assert_true(_waves.get_wave_zones(SCRIPTED_WAVE).size() == 1, "wave %d uses one spawn zone" % SCRIPTED_WAVE)
	var multi_ok := true
	for w in range(_waves.scale_config.multi_lane_from_wave, GameConfig.victory_wave + 1):
		var n := _waves.get_wave_zones(w).size()
		if (_waves.is_boss_wave(w) and n != 1) or (not _waves.is_boss_wave(w) and n < 2):
			multi_ok = false
			printerr("Wave %d uses %d zones" % [w, n])
	assert_true(multi_ok, "from multi_lane_from_wave every normal wave uses at least 2 zones, boss waves one")
	assert_true(_route.visible and _route.route_count() == 1, "one route shows when the wave starts")
	assert_true(_routes_match(SCRIPTED_WAVE), "the route runs from the wave's zone to the gate")
	assert_true(_indicators.spawn_arrow_count() == 1, "one red triangle points at the zone off screen")


func test_endless_wave() -> void:
	print("\n[GROUP 3] An endless wave: one route and one triangle per spawn zone")
	var zones := _waves.get_wave_zones(ENDLESS_WAVE)
	assert_true(zones.size() >= 2, "wave %d uses %d spawn zones" % [ENDLESS_WAVE, zones.size()])
	await _start_wave(ENDLESS_WAVE)
	assert_true(_route.route_count() == zones.size(), "%d routes for %d zones" % [_route.route_count(), zones.size()])
	assert_true(_routes_match(ENDLESS_WAVE), "each route runs from a different zone of the wave to the gate")
	assert_true(_indicators.spawn_arrow_count() == zones.size(),
		"%d triangles for %d zones off screen" % [_indicators.spawn_arrow_count(), zones.size()])
	var arrow: Control = _indicators._spawn_arrows[0]
	assert_true((arrow.get_child(0) as Polygon2D).color == _indicators.spawn_color and arrow.get_child_count() == 1,
		"a spawn triangle is the red pointer alone, with no label")
	assert_true(arrow.size.x < (_indicators.get_node("%FortressArrow") as Control).size.x,
		"a spawn triangle is smaller than the Fortress arrow")


func test_hides_after_show_time() -> void:
	print("\n[GROUP 4] Routes and triangles go after the show time")
	TimeManager.pausable_real_time += _route.show_time - 1.0
	await _frames(2)
	assert_true(_route.visible and _indicators.spawn_arrow_count() > 0, "still showing a second before the end")
	TimeManager.pausable_real_time += 1.5
	await _frames(2)
	assert_true(not _route.visible and _route.route_count() == 0, "the routes go after %.0f s" % _route.show_time)
	assert_true(_indicators.spawn_arrow_count() == 0, "the triangles go after %.0f s" % _indicators.spawn_show_time)
	_route._refresh_later()
	await _frames(4)
	assert_true(not _route.visible, "a tower built later does not bring the routes back")
