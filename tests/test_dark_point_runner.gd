extends Node
## The dark point map and its darkness rule on the real level:
## - four lanes reach the round barrier on both navigation meshes, none leads into it, and each is joined
##   to the next one halfway out
## - units stand evenly round the barrier, wait outside it and hurt it
## - the crystals of a lane catch fire once a unit has spawned in it, one after another
## - the commander walks in and out on any side by the rules of the town gate
## - in there a click opens a stall only on its own models, not anywhere inside the barrier
## - a wave comes through one lane or two neighbouring ones, the same for five waves, and its boss through one of them
## - an enemy outside every light shows only its eyes, a boss its silhouette and then nothing
## - auto-aim leaves the dark alone, area damage does not
## - an Arrow or a Cannon tower reaches as far as its own light and not through a rock
## - both cameras stand farther out than in the arena
## - in WAVE ??? the whole map is lit and the tower limit stays

const GRUNT := preload("res://entities/enemy/grunt.tscn")
const ARCHER := preload("res://entities/enemy/archer.tscn")
const BOSS := preload("res://entities/enemy/bulwark.tscn")
const CANNON := preload("res://entities/tower/cannon.tscn")
const ARROW := preload("res://entities/tower/arrow.tscn")
const HOME := 6.5
const LANES := 4

var passes := 0
var fails := 0
var _level: Node3D
var _commander: CharacterBody3D
var _barrier: Fortress
var _rule: DarknessRule
var _waves: WaveManager


func _ready() -> void:
	TimeManager.reset()
	test_no_darkness_elsewhere()
	_level = (load("res://levels/dark_point/dark_point_level.tscn") as PackedScene).instantiate()
	add_child(_level)
	_commander = preload("res://entities/commander/commander.tscn").instantiate()
	_commander.position = (_level.get_node(^"Markers/DeployPoint") as Node3D).position
	add_child(_commander)
	_barrier = get_tree().get_first_node_in_group(&"fortress") as Fortress
	_rule = DarknessRule.find(get_tree())
	# The navigation map takes a few frames to pick the level up.
	var map := _level.get_world_3d().navigation_map
	for i in 120:
		await get_tree().physics_frame
		if i >= 5 and _is_map_ready(map):
			break
	test_layout()
	test_tower_card_effects()
	test_ground()
	test_paths()
	test_crossways()
	test_coverage()
	test_camera()
	test_ring_slots()
	test_clusters()
	await test_gate()
	await test_stalls()
	await test_dark_and_light()
	await test_archer_goes_for_tower_ahead()
	await test_boss_in_the_dark()
	await test_aim()
	await test_tower()
	await test_island_towers()
	await test_siege()
	test_lane_guides()
	await test_lit_map()
	test_hidden_lane()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	TimeManager.reset()
	Engine.time_scale = 1.0
	get_tree().quit(0 if fails == 0 else 1)


#region Helpers
func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
		return
	fails += 1
	printerr("[FAIL] %s" % label)


## Both navigation meshes join the map on their own time.
func _is_map_ready(map: RID) -> bool:
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var curve := _lane(1).curve
	for layer: int in [1, 2]:
		if NavigationServer3D.map_get_path(map, curve.get_point_position(0), _at(HOME + 2.2, -55.0), true, layer).is_empty():
			return false
	return true


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _at(metres: float, degrees: float) -> Vector3:
	return Vector3(cos(deg_to_rad(degrees)), 0.0, sin(deg_to_rad(degrees))) * metres


func _flat(point: Vector3) -> float:
	return Vector2(point.x, point.z).length()


func _lane(number: int) -> Path3D:
	return _level.get_node("LaneCurve%d" % number) as Path3D


func _put_commander(at: Vector3) -> void:
	_commander.global_position = at + Vector3.UP * 0.05
	_commander.velocity = Vector3.ZERO
	await _frames(4)


## A unit that stands where it is put: no brain, no spawn grace.
func _stand(scene: PackedScene, at: Vector3) -> Enemy:
	var unit := scene.instantiate() as Enemy
	unit.position = at
	add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.set_physics_process(false)
	return unit


func _build_tower(at: Vector3) -> Tower:
	var tower := ARROW.instantiate() as Tower
	tower.position = at
	add_child(tower)
	tower.add_to_group(&"tower_wall")
	tower.set_physics_process(false)
	return tower


func _shown_meshes(unit: Enemy) -> int:
	var shown := 0
	for node in unit.find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		if mesh.layers != 0 and mesh.is_visible_in_tree():
			shown += 1
	return shown


func _eyes(unit: Enemy) -> MeshInstance3D:
	return unit.get_node(^"DarkVeil/Eyes") as MeshInstance3D


func _veil(unit: Enemy) -> DarkVeil:
	return unit.get_node(^"DarkVeil") as DarkVeil


func _remove(nodes: Array[Node]) -> void:
	for node in nodes:
		node.queue_free()
	await _frames(3)
#endregion


#region Map
func test_no_darkness_elsewhere() -> void:
	var tower := _build_tower(Vector3.ZERO)
	assert_true(is_equal_approx(tower.get_attack_range(), tower.data.levels[0].attack_range),
			"a map without the darkness node keeps the full tower range")
	var unit := _stand(GRUNT, Vector3(4, 0, 0))
	assert_true(not unit.has_node(^"DarkVeil") and Enemy.is_seen(unit), "and gives its enemies no veil")
	tower.free()
	unit.free()


## The floor, the tracks, the light in their cracks and the marks are materials of their own that have to look alike.
func test_ground() -> void:
	const GAME := preload("res://levels/dark_point/dark_point_game.gd")
	var ground := GAME.CRACKED[0]
	for other in GAME.CRACKED:
		var strays: Array[String] = []
		for uniform in ground.shader.get_shader_uniform_list():
			var value: Variant = other.get_shader_parameter(uniform.name)
			var laid: Variant = ground.get_shader_parameter(uniform.name)
			# One without the ground in it may use a name of the ground for something else.
			if typeof(value) == typeof(laid) and value != laid:
				strays.append(uniform.name)
		assert_true(strays.is_empty(), "%s is laid over the same ground as the floor %s" % [other.resource_name, strays])
	var bare: Array[String] = []
	var laid := 0
	for pieces: KitPieces in _level.get_node(^"Dressing").find_children("*", "KitPieces", true, false):
		laid += pieces.multimesh.instance_count
		if pieces.multimesh.mesh == null or pieces.multimesh.instance_count == 0:
			bare.append(pieces.piece)
	assert_true(bare.is_empty() and laid > 400, "every model of the kit stands on the map %s" % [bare])
	var lanes := get_tree().get_nodes_in_group(&"lane_curve")
	var marks := _level.get_node(^"Marks").get_children()
	assert_true(marks.size() == 12, "twelve marks lie on the ground")
	for mark: Node3D in marks:
		if String(mark.name).begins_with("Claws"):
			var near := lanes.map(func(lane: Path3D) -> float: return lane.curve.get_closest_point(mark.global_position).distance_to(mark.global_position))
			assert_true(float(near.min()) > 4.0, "%s keeps off the lanes" % mark.name)
	GAME.look_into_cracks(false)
	assert_true(ground.get_shader_parameter(&"parallax") == 0.0 and ground.get_shader_parameter(&"relief") > 0.0, "a phone keeps the light and drops the look into the cracks")
	GAME.look_into_cracks(true)


## The card effects are drawn by a node of the level; without it the damage lands unseen.
func test_tower_card_effects() -> void:
	var fx := _level.get_node_or_null(^"TowerSkillFxManager")
	assert_true(fx is TowerSkillFxManager, "the level draws the tower card effects")
	var builder := load("res://levels/dark_point/build_dark_point.gd") as GDScript
	var managers: Dictionary = builder.get_script_constant_map()["MANAGERS"]
	var missing := managers.keys().filter(func(called: String) -> bool:
		var node := _level.get_node_or_null(NodePath(called))
		return node == null or node.get_script() != managers[called])
	assert_true(missing.is_empty() and managers.has("TowerSkillFxManager"), "the scene has every manager of its builder (missing: %s)" % [missing])


func test_layout() -> void:
	assert_true(get_tree().get_nodes_in_group(&"spawn_zone").size() == LANES, "four spawn zones")
	assert_true(get_tree().get_nodes_in_group(&"lane_curve").size() == LANES, "four lane curves")
	var slots := _level.get_node(^"Slots") as SlotManager
	assert_true(slots.get_layout_problems().is_empty(), "the slots are laid out right")
	var near := slots.get_all_slots().filter(func(slot: Slot) -> bool: return _flat(slot.global_position) < 16.0)
	assert_true(near.size() == 2, "exactly two pedestals stand by the barrier")
	assert_true(near.all(func(slot: Slot) -> bool: return slot.global_position.y < 0.9), "low enough to see the crystal over them")
	assert_true(slots.get_all_slots().size() == 10, "and eight more farther out")
	var turn := 0.0
	for i in LANES:
		var a := _lane(i + 1).curve.get_point_position(0)
		var b := _lane((i + 1) % LANES + 1).curve.get_point_position(0)
		turn += fposmod(atan2(b.z, b.x) - atan2(a.z, a.x), TAU)
	assert_true(is_equal_approx(turn, TAU), "the lanes are numbered once round, clockwise")
	var roads := 0
	for i in LANES:
		var road := _lane(i + 1).get_node_or_null(^"Road") as LaneRoad
		roads += 1 if road != null and road.mesh != null and road.mesh.get_surface_count() == 1 else 0
	assert_true(roads == LANES, "each lane has its road painted on the ground")
	for file: String in ["floor", "road"]:
		var burnt: PackedVector4Array = (load("res://art/materials/dark_point_%s.tres" % file) as ShaderMaterial).get_shader_parameter(&"spawn_zones")
		var under := burnt.size() == LANES
		for i in mini(LANES, burnt.size()):
			var start := _lane(i + 1).curve.get_point_position(0)
			under = under and Vector2(burnt[i].x, burnt[i].y).distance_to(Vector2(start.x, start.z)) < 0.1
		assert_true(under, "the burnt ground of the %s lies under the spawn zones" % file)


func _guide(number: int) -> LaneGuide:
	return _lane(number).get_node(^"Guide") as LaneGuide


func _awake() -> Array:
	return range(1, LANES + 1).map(func(number: int) -> bool: return _guide(number).is_lit())


## A demon of a wave comes in by a lane.
func _spawn_in(lane: int, wave: int) -> void:
	var unit := (preload("res://entities/enemy/demon/offerling.tscn") as PackedScene).instantiate() as Enemy
	unit.lane_path = _lane(lane)
	unit.spawn_wave = wave
	unit.position = _lane(lane).curve.get_point_position(0)
	add_child(unit)
	EventBus.enemy_spawned.emit(unit)
	unit.free()


## The crystals of a lane catch fire once a unit has spawned in it, one after another, and only there.
func test_lane_guides() -> void:
	var laid := true
	for i in LANES:
		laid = laid and _guide(i + 1).stone_spots.size() >= 10
		for spot in _guide(i + 1).stone_spots:
			var way := _lane(i + 1).curve.get_closest_point(spot)
			laid = laid and absf(Vector2(spot.x - way.x, spot.z - way.z).length() - _guide(i + 1).stone_out) < 0.05
	assert_true(laid, "stones stand along both sides of every road")
	EventBus.wave_lane_chosen.emit(1, &"Lane2")
	EventBus.wave_lane_chosen.emit(1, &"Lane3")
	EventBus.wave_started.emit(1, false)
	assert_true(_awake() == [false, false, false, false], "a wave that is announced or started lights nothing yet")
	_spawn_in(2, 1)
	assert_true(_awake() == [false, true, false, false], "the first unit in a lane lights that lane alone")
	var guide := _guide(2)
	var steps: Array[int] = [guide._next]
	var one_by_one := true
	for i in 300:
		guide._process(1.0 / 60.0)
		one_by_one = one_by_one and guide._next - steps[-1] <= 1
		steps.append(guide._next)
	assert_true(one_by_one and guide._next == guide.stone_spots.size() and steps[20] < guide._next, "its crystals catch fire one after another, all of them in the end")
	var nearer := true
	for k in range(1, guide._order.size()):
		nearer = nearer and guide._order[k].x > guide._order[k - 1].x
	assert_true(nearer, "from the spawn zone toward the barrier")
	_spawn_in(3, 2)
	EventBus.wave_cleared.emit(1)
	assert_true(_awake() == [false, false, true, false], "a cleared wave puts out its lane and leaves that of the next one")
	_spawn_in(3, 3)
	EventBus.wave_cleared.emit(2)
	assert_true(_awake() == [false, false, true, false], "a lane two waves use burns until the later one falls")
	EventBus.wave_cleared.emit(3)
	assert_true(_awake() == [false, false, false, false], "and all sleep again after the last one")


## Comes after the test that starts the hidden wave.
func test_hidden_lane() -> void:
	assert_true(_awake() == [true, false, false, false], "the hidden boss lights the main lane")
	EventBus.hidden_wave_ended.emit()
	assert_true(_awake() == [false, false, false, false], "and all sleep again when it falls")


func test_camera() -> void:
	var camera := _level.get_node(^"CameraRig/Camera3D") as Camera3D
	assert_true(camera.size > 14.0 * 1.3, "the top-down camera shows more than in the arena (%.0f m)" % camera.size)
	var chase := (_level.get_node(^"CameraRig") as CameraRig).corridor_chase
	var arena := load("res://data/config/corridor_chase_camera.tres") as ChaseCameraSettings
	assert_true(chase.distance > arena.distance and chase.distance_near > arena.distance_near, "and so does the third-person one")


func test_paths() -> void:
	var map := _level.get_world_3d().navigation_map
	for layer: int in [1, 2]:
		var reached := 0
		var outside := true
		for i in LANES:
			var curve := _lane(i + 1).curve
			var goal := (_level.get_node("Markers/BossMeleePoint%d" % (i + 1)) as Node3D).global_position
			var path := NavigationServer3D.map_get_path(map, curve.get_point_position(0), goal, true, layer)
			if not path.is_empty() and path[-1].distance_to(goal) < 1.0:
				reached += 1
			for point in path:
				outside = outside and _flat(point) > HOME
		assert_true(reached == LANES, "every lane leads to the barrier on navigation layer %d (%d of 4)" % [layer, reached])
		assert_true(outside, "no way on layer %d runs through the barrier" % layer)
	var pushed := NavigationServer3D.map_get_closest_point(map, Vector3(5, 0, 0))
	assert_true(_flat(pushed) > HOME, "a unit pushed into the barrier is put back outside it")
	assert_true(NavigationServer3D.map_get_closest_point(map, Vector3(60, 4, 60)).y < 1.0, "nothing walks on top of the rock")


## A defender crosses from any lane to the next one halfway out, without running back to the barrier.
func test_crossways() -> void:
	var map := _level.get_world_3d().navigation_map
	var longest := 0.0
	var near_home := false
	for i in LANES:
		var path := NavigationServer3D.map_get_path(map, _on_lane(i + 1, 32.0), _on_lane((i + 1) % LANES + 1, 32.0), true, 1)
		var length := 0.0
		for k in range(1, path.size()):
			length += path[k - 1].distance_to(path[k])
			near_home = near_home or _flat(path[k]) < HOME + 5.0
		longest = maxf(longest, length)
	assert_true(longest > 0.0 and longest < 60.0 and not near_home, "every lane is joined to the next one halfway out (%.0f m at most)" % longest)


func _on_lane(number: int, metres: float) -> Vector3:
	var best := Vector3.ZERO
	for point in _lane(number).curve.get_baked_points():
		if absf(_flat(point) - metres) < absf(_flat(best) - metres):
			best = point
	return best


func test_ring_slots() -> void:
	var walker := Node3D.new()
	add_child(walker)
	walker.global_position = _at(20.0, 200.0)
	var point := _barrier.get_melee_slot_position(walker)
	assert_true(point.distance_to(_at(HOME + 0.8, 200.0)) < 0.05, "a unit makes for its own side of the barrier")
	var held: Array[Node3D] = []
	var places: Array[float] = []
	for i in _barrier.stats.melee_slots:
		var unit := Node3D.new()
		add_child(unit)
		held.append(unit)
		if _barrier.claim_melee_slot(unit):
			var at := _barrier.get_melee_slot_position(unit)
			places.append(fposmod(atan2(at.z, at.x), TAU))
	places.sort()
	var even := places.size() == _barrier.stats.melee_slots
	for i in places.size() - 1:
		even = even and is_equal_approx(places[i + 1] - places[i], TAU / places.size())
	assert_true(even, "the places to hit the barrier from are spread evenly round it")
	assert_true(not _barrier.claim_melee_slot(walker), "a full barrier has no place left")
	for unit in held:
		_barrier.release_melee_slot(unit)
		unit.free()
	walker.free()
	var waiting := _stand(GRUNT, _at(20.0, 100.0))
	var spot := waiting._wait_ring_point(_barrier)
	assert_true(absf(_flat(spot) - HOME - 0.8 - GameConfig.crowd_wait_ring) < 0.05 and spot.normalized().dot(_at(1.0, 100.0)) > 0.99,
			"a unit without a place waits outside the barrier on its own side")
	waiting.free()


func test_clusters() -> void:
	var run := RunState.new()
	run.mode = GameModeData.load_mode(GameModeData.DARK_POINT)
	add_child(run)
	_waves = WaveManager.new()
	add_child(_waves)
	_waves._collect_spawn_zones()
	var neighbours := true
	var alone := true
	var sizes: Dictionary[int, bool] = {}
	var kept := true
	var moved := true
	var straight := true
	var boss_right := true
	var boss_lanes: Dictionary[StringName, bool] = {}
	for run_seed in range(1, 30):
		_waves.run_seed = run_seed
		for wave in range(1, GameConfig.victory_wave + 1):
			var zones := _waves.get_wave_zones(wave)
			sizes[zones.size()] = true
			if wave <= 6:
				alone = alone and zones.size() == 1 and zones == _waves.get_wave_zones((wave - 1) / 3 * 3 + 1)
			var block := _waves._block_lanes(wave)
			for zone in zones:
				straight = straight and block.has(String(zone.name))
			var before := _waves._block_lanes(maxi(1, wave - 1))
			if wave % 3 == 1 and wave > 1:
				moved = moved and before != block
			else:
				kept = kept and before == block
			for i in zones.size() - 1:
				var a := int(String(zones[i].name).trim_prefix("Lane"))
				var b := int(String(zones[i + 1].name).trim_prefix("Lane"))
				neighbours = neighbours and b == a % LANES + 1
			if _waves.is_boss_wave(wave):
				var boss_zone := _waves.get_boss_zone(wave)
				boss_lanes[boss_zone.name] = true
				boss_right = boss_right and zones.has(boss_zone)
	assert_true(neighbours, "a wave only uses lanes next to each other")
	assert_true(sizes.size() == 2 and sizes.has(1) and sizes.has(2), "one or two of them")
	assert_true(alone, "waves 1 to 6 come by one lane, the same for three waves")
	assert_true(kept and straight, "three waves in a row keep to the same two lanes")
	assert_true(moved, "and the next three come from another side")
	assert_true(boss_right, "the boss comes through a lane of its wave")
	var game := preload("res://levels/dark_point/dark_point_game.gd")
	var faceless := (game.DEMONS.keys() + game.BOSSES.keys()).filter(func(id: StringName) -> bool:
		return not ResourceLoader.exists("res://art/cards/portraits/%s.png" % id))
	assert_true(faceless.is_empty(), "every demon and boss has a picture for its wave card %s" % [faceless])
	assert_true(boss_lanes.size() == LANES, "every lane can bring a boss")
	assert_true(_names(9) == _names(9), "the same seed gives the same lanes")
	assert_true(not run.mode.has_hazard_trial, "the mode has no Hazard Trial")
	_waves.run_seed = 4
	for wave: int in [5, 10, 15, 20]:
		_waves.hazard_trial.roll_event(wave)
		assert_true(_waves.hazard_trial.event_wave == 0, "wave %d never pulls the fight into the Hazard room" % wave)
	var marker := get_tree().get_first_node_in_group(&"boss_spawn_point") as Node3D
	var follows := true
	for wave: int in [5, 10, 15, 20, 25]:
		_waves.current_wave = wave
		_waves._place_boss_marker()
		follows = follows and _flat(marker.global_position - _waves.get_boss_zone(wave).global_position) < 0.1
	assert_true(follows, "the boss marker, and so its intro camera, follows the boss to its lane")
	_waves.free()
	run.free()


func _names(wave: int) -> Array:
	return _waves.get_wave_zones(wave).map(func(zone: Area3D) -> StringName: return zone.name)
#endregion


#region Commander
func _walk(degrees: float, outward: bool, frames: int = 100) -> void:
	var input: CommanderInput = _commander.get(&"_cmd_input")
	for i in frames:
		var camera := get_viewport().get_camera_3d()
		var way := _at(1.0, degrees) * (1.0 if outward else -1.0)
		var right := camera.global_basis.x.slide(Vector3.UP).normalized()
		var forward := (-camera.global_basis.z).slide(Vector3.UP).normalized()
		input.guided_move = Vector2(way.dot(right), -way.dot(forward))
		await get_tree().physics_frame
		var out := _flat(_commander.global_position)
		if (outward and out > HOME + 1.6) or (not outward and out < HOME - 1.6):
			break
	input.guided_move = Vector2.ZERO
	await _frames(3)


func test_gate() -> void:
	var run := RunState.new()
	run.mode = GameModeData.load_mode(GameModeData.DARK_POINT)
	add_child(run)
	for degrees: float in [-75.0, 0.0, 78.0, 180.0]:
		EventBus.state_changed.emit(&"COMBAT", &"PREP")
		_commander.town_state.reopen_left = 0.0
		await _put_commander(_at(HOME + 1.5, degrees))
		await _walk(degrees, false)
		assert_true(_commander.is_in_town(), "in a wave the commander walks in at %d degrees" % degrees)
		await _walk(degrees, true)
		assert_true(not _commander.is_in_town() and _flat(_commander.global_position) > HOME, "and out again in a wave at %d" % degrees)
		assert_true(_commander.town_state.reopen_left > 4.0, "the gate stays shut for the 5 s of this mode (%.2f)" % _commander.town_state.reopen_left)
		await _walk(degrees, false, 60)
		assert_true(not _commander.is_in_town() and _flat(_commander.global_position) > HOME - 0.3, "but not back in right after at %d" % degrees)
		await _check_curtain()
	run.free()
	_commander.town_state.reopen_left = 0.0
	EventBus.state_changed.emit(&"PREP", &"COMBAT")


func test_stalls() -> void:
	await _put_commander(_at(HOME + 1.5, 0.0))
	await _walk(0.0, false)
	var prompt := TownStallPrompt.new()
	add_child(prompt)
	await _frames(3)
	var asked: Array[StringName] = []
	var note := func(id: StringName) -> void: asked.append(id)
	EventBus.town_stall_requested.connect(note)
	var home := _level.get_node(^"Dressing/Home")
	var spots: Dictionary[String, Vector3] = {
		"the merchant": _middle_of(home.get_node(^"15_Merchant")), "his table": _middle_of(home.get_node(^"15_Merchant_Prop")),
		"the anvil": _middle_of(home.get_node(^"14_Anvil")), "the crystal": Vector3.UP * 2.0,
		"the floor": _at(4.0, 0.0), "the far side": _at(5.0, 60.0),
	}
	var wanted: Dictionary[String, Array] = {
		"the merchant": [TownArea.STALL_SHOP], "his table": [TownArea.STALL_SHOP], "the anvil": [TownArea.STALL_SMITHY],
		"the crystal": [], "the floor": [], "the far side": [],
	}
	for spot in spots:
		asked.clear()
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = get_viewport().get_camera_3d().unproject_position(spots[spot])
		prompt._unhandled_input(click)
		assert_true(asked == wanted[spot], "a click on %s asks for %s (%s)" % [spot, wanted[spot], asked])
	EventBus.town_stall_requested.disconnect(note)
	prompt.queue_free()
	await _frames(2)


func _middle_of(pieces: KitPieces) -> Vector3:
	return pieces.global_transform * pieces.box().get_center()


## The curtain is red while the barrier keeps the commander out, and both changes take their time.
func _check_curtain() -> void:
	var gate := TownArea.find(get_tree()).gate as RingGate
	var look := RingGate.CURTAIN
	assert_true(gate.shut_spread == 1.0 and gate.open_spread == 0.0 and look.get_shader_parameter(&"shut_spread") == 1.0, "the curtain is red all round while shut")
	_commander.town_state.reopen_left = 0.0
	await _frames(12)
	var from: Vector2 = look.get_shader_parameter(&"change_from")
	var at := Vector2(_commander.global_position.x, _commander.global_position.z).normalized()
	assert_true(gate.open_spread > 0.0 and gate.open_spread < 1.0 and from.dot(at) > 0.99, "the blue comes back from beside the commander (%.2f)" % gate.open_spread)
	await _frames(ceili(gate.open_seconds * 60.0))
	assert_true(gate.shut_spread == 0.0 and look.get_shader_parameter(&"shut_spread") == 0.0, "and takes the whole ring")
	_commander.town_state.reopen_left = GameConfig.town_gate_cooldown
	await _frames(12)
	assert_true(gate.shut_spread > 0.0 and gate.shut_spread < 1.0, "the red spreads too (%.2f)" % gate.shut_spread)
#endregion


#region Dark
func test_dark_and_light() -> void:
	await _put_commander(_at(12.0, -56.0))
	var unit := _stand(GRUNT, _at(35.0, 79.0))
	await _frames(4)
	assert_true(unit.in_dark and _eyes(unit).visible, "an enemy far from every light shows its eyes")
	assert_true(_shown_meshes(unit) == 1, "and nothing else (%d meshes)" % _shown_meshes(unit))
	# A part lost in the dark must not keep the rest hidden: the freed one comes first in the list.
	var lost := _stand(GRUNT, _at(35.0, 76.0))
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	lost.add_child(part)
	lost.move_child(part, 0)
	await _frames(4)
	part.free()
	lost.global_position = _at(HOME + 1.0, 60.0)
	await _frames(4)
	assert_true(not lost.in_dark and _shown_meshes(lost) > 0, "a unit that lost a part in the dark shows again in the light")
	await _remove([lost])
	var other := _stand(ARCHER, _at(35.0, 82.0))
	await _frames(4)
	assert_true(_eyes(other).mesh == _eyes(unit).mesh and _eyes(other).position == _eyes(unit).position, "every kind has the same eyes")
	await _put_commander(_at(26.5, 79.0))
	assert_true(not unit.in_dark and not _eyes(unit).visible and _shown_meshes(unit) > 0, "the commander's light brings the model back")
	await _put_commander(_at(24.0, 79.0))
	assert_true(unit.in_dark, "past ten metres it is gone again")
	unit.global_position = _at(14.5, 90.0)
	await _frames(4)
	assert_true(not unit.in_dark and is_equal_approx(_rule.home_light, 15.0), "the barrier and the ground within fifteen metres are always lit")
	var tower := _build_tower(_at(35.0, 200.0))
	unit.global_position = _at(29.0, 200.0)
	await _frames(4)
	assert_true(not unit.in_dark, "a tower lights the ground round it")
	tower.free()
	await _frames(3)
	assert_true(unit.in_dark, "and takes its light with it")
	await _remove([unit, other])


func test_archer_goes_for_tower_ahead() -> void:
	var ahead := _build_tower(_at(28.0, 79.0))
	var unit := _stand(ARCHER, _at(35.0, 79.0))
	await _frames(3)
	Enemy.invalidate_node_cache()
	assert_true(unit._find_closest_valid_tower_any() == ahead, "a ranged unit of an eastern lane goes for the tower on its way in")
	unit.global_position = _at(20.0, 79.0)
	assert_true(unit._find_closest_valid_tower_any() == null, "and leaves one it has walked past")
	var walker := _stand(GRUNT, _at(35.0, 79.0))
	assert_true(not walker._is_target_valid(ahead), "a melee unit never picks a tower")
	await _remove([ahead, unit, walker])


func test_boss_in_the_dark() -> void:
	await _put_commander(_at(12.0, -56.0))
	var boss := _stand(BOSS, _at(35.0, 79.0)) as BossEnemy
	boss.add_to_group(&"boss")
	await _frames(6)
	var arrow: Control = (load("res://ui/hud/parts/offscreen_indicators.tscn") as PackedScene).instantiate()
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(arrow)
	assert_true(_veil(boss).look == DarkVeil.Look.SILHOUETTE and _shown_meshes(boss) > 1, "a boss in the dark is a silhouette")
	assert_true(arrow.call(&"_boss") == boss, "and still has its arrow")
	Engine.time_scale = 4.0
	await get_tree().create_timer(_rule.data.boss_lost_after + 0.4).timeout
	Engine.time_scale = 1.0
	assert_true(_veil(boss).look == DarkVeil.Look.LOST and _shown_meshes(boss) == 0, "three seconds later nothing of it is left (%d meshes)" % _shown_meshes(boss))
	assert_true(arrow.call(&"_boss") == null, "nor its arrow")
	await _put_commander(_at(28.0, 79.0))
	assert_true(_veil(boss).look == DarkVeil.Look.LIT and _shown_meshes(boss) > 1, "light shows it again")
	await _put_commander(_at(12.0, -56.0))
	assert_true(_veil(boss).look == DarkVeil.Look.SILHOUETTE, "back in the dark the three seconds start over")
	await _remove([boss, layer])


func test_aim() -> void:
	await _put_commander(_at(20.0, 79.0))
	var lit := _stand(GRUNT, _at(28.5, 79.0))
	var dark := _stand(GRUNT, _at(33.0, 79.0))
	await _frames(4)
	var aim := SkillAim.new()
	aim.reach = 30.0
	var reached := aim.in_reach(_commander)
	assert_true(reached.has(lit) and not reached.has(dark), "auto-aim only picks what is seen")
	lit.global_position = _at(50.0, 79.0)
	await _frames(4)
	assert_true(aim.pick_target(_commander, Vector3.RIGHT) == null, "with everything in the dark it picks nothing")
	var echo := SpellEchoPassive.new()
	echo.runner = _commander.get(&"passive_runner")
	echo.data = load("res://data/skills/spell_echo.tres") as SkillData
	add_child(echo)
	var close := _stand(GRUNT, _commander.global_position + Vector3(3.0, 0.0, 0.0))
	await _frames(3)
	close.in_dark = false
	assert_true(echo.nearest_enemy() == close, "the blades of a passive card seek a unit that is seen")
	close.in_dark = true
	assert_true(echo.nearest_enemy() == null, "and never one in the dark")
	await _remove([echo, close])
	var hit := SkillGeometry.enemies_in_circle(_commander, dark.global_position, 2.0)
	assert_true(hit.has(dark), "an area hit still finds a unit in the dark")
	await _remove([lit, dark])


func test_tower() -> void:
	await _put_commander(_at(12.0, -56.0))
	var place := _at(33.0, 122.5)
	var tower := _build_tower(place)
	tower.apply_level(3)
	assert_true(_reaches(tower) == [14.0, 16.0, 20.0], "an Arrow tower shoots 14, 16 and 20 m by its level here %s" % [_reaches(tower)])
	var cannon := CANNON.instantiate() as Tower
	cannon.position = _at(33.0, 200.0)
	add_child(cannon)
	assert_true(_reaches(cannon) == [12.0, 14.0, 16.0] and _rule.data.tower_light == 11.0, "a Cannon tower 12, 14 and 16 m, and both light eleven")
	cannon.queue_free()
	var near := _stand(GRUNT, place + Vector3(9.0, 0, 0))
	await _frames(4)
	assert_true(tower._is_valid_target(near), "it shoots what stands in its light")
	near.global_position = place + Vector3(12.5, 0, 0)
	await _frames(4)
	assert_true(near.in_dark and tower._reach_distance_sq(near) >= 0.0, "and what stands in the dark beyond it")
	var pillar := _level.get_node(^"NavigationRegion3D/Geometry/Rocks/Pillar8") as Node3D
	var way := pillar.global_position - place
	way.y = 0.0
	near.global_position = place + way.normalized() * 7.8
	await _frames(4)
	assert_true(way.length() < 6.0 and not near.in_dark and not tower._is_valid_target(near), "nor what stands behind a pillar")
	await _remove([tower, near])


## What a tower shoots at each level; it is left at the last one.
func _reaches(tower: Tower) -> Array:
	return range(1, 4).map(func(level: int) -> float:
		tower.apply_level(level)
		return tower._range if is_equal_approx(tower._range, tower.get_attack_range()) else -1.0)


## Eight pedestals stand on the islands of rock between the lanes.
func test_island_towers() -> void:
	await _put_commander(_at(12.0, -56.0))
	var slots := (_level.get_node(^"Slots") as SlotManager).get_all_slots().filter(
			func(slot: Slot) -> bool: return slot.global_position.y > 3.0)
	assert_true(slots.size() == 8, "eight pedestals stand on the islands of rock")
	var space := _level.get_world_3d().direct_space_state
	var hollow := 0
	for slot: Slot in slots:
		for i in 24:
			var spot := slot.global_position + Vector3.RIGHT.rotated(Vector3.UP, i) * 0.02 * i
			var down := PhysicsRayQueryParameters3D.create(spot, spot + Vector3.DOWN * Tower.FOOTING_DEPTH, Tower.SHOT_BLOCKER_LAYER)
			hollow += 1 if space.intersect_ray(down).is_empty() else 0
	assert_true(hollow == 0, "with whole rock under each, or a tower could not look out over its own island")
	var least := 1.0
	var map := _level.get_world_3d().navigation_map
	for slot: Slot in slots:
		var tower := _build_tower(slot.global_position)
		var unit := _stand(GRUNT, tower.global_position)
		var open := 0
		var seen := 0
		for step in 24:
			var spot := (tower.global_position + _at(10.0, step * 15.0)) * Vector3(1.0, 0.0, 1.0)
			if _flat(NavigationServer3D.map_get_closest_point(map, spot) - spot) > 0.3:
				continue
			unit.global_position = spot
			await _frames(3)
			open += 1
			seen += 1 if tower._is_valid_target(unit) else 0
		least = minf(least, float(seen) / maxf(open, 1.0))
		await _remove([tower, unit])
	assert_true(least >= 0.7, "a tower there shoots over its own rock (%d%% of the open ground at least)" % roundi(least * 100.0))


## Every pedestal has units walking past in reach, and every lane passes some tower.
func test_coverage() -> void:
	var map := _level.get_world_3d().navigation_map
	var slots := (_level.get_node(^"Slots") as SlotManager).get_all_slots()
	var by_slot := {}
	var by_lane := {}
	# From nine places of each spawn zone, so a wide lane counts with its whole width.
	for i in LANES * 9:
		var lane := i / 9
		var start := _lane(lane + 1).curve.get_point_position(0) + Vector3((i % 3 - 1) * 2.5, 0.0, (i / 3 % 3 - 1) * 2.5)
		var path := NavigationServer3D.map_get_path(map, start, start.normalized() * (HOME + 0.8), true, 1)
		for k in range(1, path.size()):
			var steps := maxi(1, int(path[k - 1].distance_to(path[k]) / 0.25))
			for step in steps:
				var point := path[k - 1].lerp(path[k], float(step) / steps)
				for slot: Slot in slots:
					if _flat(point - slot.global_position) <= _rule.data.tower_light:
						by_slot[slot] = by_slot.get(slot, 0.0) + path[k - 1].distance_to(path[k]) / steps / 9.0
						by_lane[lane] = true
	var least := INF
	for slot: Slot in slots:
		print("  %s: %.1f m" % [slot.slot_id, by_slot.get(slot, 0.0)])
		least = minf(least, by_slot.get(slot, 0.0))
	assert_true(least >= 8.0, "units walk past every pedestal in a tower's reach (%.0f m at least)" % least)
	assert_true(by_lane.size() == LANES, "and every lane passes one")
	var altar := get_tree().get_first_node_in_group(DemonAltar.GROUP) as DemonAltar
	var watching := slots.filter(func(slot: Slot) -> bool:
		return _flat(slot.global_position - altar.global_position) + altar.reach <= _rule.data.tower_light)
	assert_true(watching.size() == 2, "two pedestals cover the altar and all the ground round it an offerling kneels on")


func test_siege() -> void:
	await _put_commander(_at(12.0, -56.0))
	_commander.health.max_hp = 100000
	_commander.health.hp = 100000
	# The barrier only takes damage while a wave is fought.
	EventBus.state_changed.emit(&"COMBAT", &"PREP")
	var before := _barrier.health.hp
	var units: Array[Node] = []
	for degrees: float in [120.0, 191.0]:
		var unit := GRUNT.instantiate() as Enemy
		unit.position = _at(16.0, degrees)
		add_child(unit)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		unit.change_state(Enums.EnemyState.ADVANCE)
		units.append(unit)
	# Degrees from each ring of light on the dome to the nearest unit, seen from the middle.
	var dome := _barrier.find_child("Blockout", true, false) as BarrierDome
	var off: Array[float] = []
	var measure := func(_share: float, _way: Vector3) -> void:
		var ring := dome.to_global(dome._last_place) - _barrier.global_position
		var least := 180.0
		for unit: Enemy in units:
			var stands := unit.global_position - _barrier.global_position
			least = minf(least, rad_to_deg(absf(Vector2(ring.x, ring.z).angle_to(Vector2(stands.x, stands.z)))))
		off.append(least)
	_barrier.jarred.connect(measure)
	Engine.time_scale = 4.0
	for i in 900:
		await get_tree().physics_frame
		if off.size() >= 6:
			break
	Engine.time_scale = 1.0
	var rings := off.size()
	var worst: float = off.max() if rings > 0 else 180.0
	# One pushed aside of its place strikes toward that place, along the dome.
	var pushed := units[0] as Enemy
	off.clear()
	_barrier.claim_melee_slot(pushed)
	var place := _barrier.get_melee_slot_position(pushed)
	var out := ((place - _barrier.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	pushed.global_position = place + out.cross(Vector3.UP) * 0.6
	pushed.current_target = _barrier
	pushed._execute_melee_strike()
	var aside: Array[float] = off.duplicate()
	_barrier.jarred.disconnect(measure)
	assert_true(_barrier.health.hp < before, "units that reach the barrier hurt it")
	assert_true(rings >= 6 and worst < 10.0, "and its dome rings where they stand (%.0f degrees off)" % worst)
	assert_true(aside.size() == 1 and aside[0] < 10.0, "also for one pushed aside of its place %s" % [aside])
	var outside := true
	for unit: Enemy in units:
		outside = outside and _flat(unit.global_position) > HOME
	assert_true(outside, "and stay outside it")
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	await _remove(units)


func test_lit_map() -> void:
	var tower := _build_tower(_at(35.0, 200.0))
	tower.apply_level(3)
	var unit := _stand(GRUNT, _at(35.0, 79.0))
	await _frames(4)
	EventBus.wave_started.emit(GameConfig.victory_wave, true)
	assert_true(unit.in_dark, "wave 30 is still dark")
	EventBus.hidden_wave_started.emit(0.0)
	await _frames(3)
	assert_true(not unit.in_dark and _shown_meshes(unit) > 0 and not unit.has_node(^"DarkVeil"), "WAVE ??? shows everything")
	var late := _stand(GRUNT, tower.global_position + Vector3(4, 0, 0))
	await _frames(4)
	assert_true(not late.in_dark and not late.has_node(^"DarkVeil"), "a unit that comes later has no veil")
	assert_true(get_tree().root.find_children("*", "LightZone", true, false).is_empty(), "and no light is checked any more")
	assert_true(tower._is_valid_target(late), "a tower still shoots")
	await _remove([tower, unit, late])
#endregion
