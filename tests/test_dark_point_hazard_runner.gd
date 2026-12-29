extends Node
## The Hazard Trial on the dark point map, in a real run of that map with every boss of its pool. The mode has the
## Trial switched off (no wave rolls it), so the fall is forced here; this keeps the room working for when it is on:
## - the room stands off the map, is on the navmesh and is lit whole while the fight is in it
## - the boss copied into it moves and uses its moves there, and nothing it puts down leaves the room or is out of the
##   commander's reach
## - leaving the room takes everything it left there with it

const MemorySave := preload("res://tests/memory_save.gd")
const GAME := "res://levels/dark_point/dark_point_game.tscn"
const BOSS_WAVE := 5
## Seconds each boss is left to fight in the room.
const FIGHT_SECONDS := 40.0

var passes := 0
var fails := 0


func _ready() -> void:
	MemorySave.use()
	var pool := GameModeData.load_mode(GameModeData.DARK_POINT).boss_pool
	var only := OS.get_cmdline_user_args()
	for id in pool:
		if only.is_empty() or only.has(String(id)):
			await test_boss(id)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	TimeManager.reset()
	Engine.time_scale = 1.0
	get_tree().quit(0 if fails == 0 and passes > 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func test_boss(id: StringName) -> void:
	TimeManager.reset()
	var game := (load(GAME) as PackedScene).instantiate()
	add_child(game)
	var waves := game.get_node(^"Gameplay/WaveManager") as WaveManager
	await _until(func() -> bool: return get_tree().get_first_node_in_group(&"commander") != null and waves.wave_state == Enums.WaveState.PREP, 10.0)
	var hero := get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
	var room := get_tree().get_first_node_in_group(&"hazard_room") as HazardRoom
	assert_true(room != null, "%s: the map has a Hazard room" % id)
	if room == null or hero == null:
		game.queue_free()
		return
	(hero.get(&"health") as HealthComponent).invulnerable = true
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	fortress.health.invulnerable = true

	waves.fixed_bosses = {BOSS_WAVE: id} as Dictionary[int, StringName]
	waves.current_wave = BOSS_WAVE
	(get_tree().get_first_node_in_group(&"run_state") as RunState).waves_cleared = BOSS_WAVE - 1
	waves.start_prep()
	waves.start_guided_wave()
	var trial := waves.hazard_trial
	await _until(func() -> bool: return waves.wave_state == Enums.WaveState.BOSS_COMBAT and trial.forced_entry_refusal() == &"", 30.0)
	assert_true(trial.forced_entry_refusal() == &"", "%s: the fall can happen (%s)" % [id, trial.forced_entry_refusal()])
	trial.force_entry()
	await _until(func() -> bool: return trial.is_active() and not trial.is_in_intro(), 20.0)
	var boss := trial.get_room_boss() as DemonBoss
	assert_true(boss != null and boss.scene_file_path.contains(String(id)), "%s: it is that boss in the room" % id)
	if boss == null:
		game.queue_free()
		await _frames(5)
		return
	var centre := room.get_commander_spawn().global_position
	var map := boss.get_world_3d().navigation_map
	var on_mesh := NavigationServer3D.map_get_closest_point(map, centre)
	assert_true(Vector2(on_mesh.x - centre.x, on_mesh.z - centre.z).length() < 1.0, "%s: the room floor is on the navmesh" % id)
	var rule := DarknessRule.find(get_tree())
	assert_true(rule != null and rule._room_zone != null, "%s: the room is lit" % id)
	# The pillars are tested with the trial itself; here the boss is let go at once.
	trial.get_pillars().queue_free()
	trial._end_intro_hold()

	var moves: Dictionary[StringName, bool] = {}
	var strayed: Dictionary[String, bool] = {}
	var untouchable: Dictionary[String, bool] = {}
	for frames in int(FIGHT_SECONDS * 60.0):
		await get_tree().physics_frame
		if not is_instance_valid(boss) or boss.is_dead:
			break
		# A level up or another dialog would hold the fight still.
		for reason: StringName in TimeManager.REASONS:
			TimeManager.release_pause(reason)
		if boss.move != null:
			moves[boss.move.id] = true
		# The commander keeps close and circles, so the boss has someone to work on.
		if frames % 90 == 0:
			var around := Vector3.RIGHT.rotated(Vector3.UP, frames * 0.011)
			hero.global_position = NavigationServer3D.map_get_closest_point(map, boss.global_position + around * 3.5)
		# Its own stages open up as it is worn down.
		if frames % 240 == 0 and boss.health.hp > boss.health.max_hp / 5:
			boss.health.take_damage(boss.health.max_hp / 8)
		for unit: Node in get_tree().get_nodes_in_group(&"enemy"):
			var enemy := unit as Enemy
			if enemy == null or enemy == boss or enemy.is_dead or enemy.data == null:
				continue
			if enemy.global_position.distance_to(centre) < HazardRoom.CONTAINS_RADIUS:
				if not enemy.in_hazard_room:
					untouchable[String(enemy.name)] = true
			elif enemy.in_hazard_room:
				strayed[String(enemy.name)] = true
	assert_true(not moves.is_empty(), "%s: it uses its moves in the room (%s)" % [id, ", ".join(moves.keys())])
	assert_true(room.contains_point(boss.global_position), "%s: it stays in the room" % id)
	assert_true(untouchable.is_empty(), "%s: everything in the room can be hit (%s)" % [id, ", ".join(untouchable.keys())])
	assert_true(strayed.is_empty(), "%s: nothing of the room is left outside it (%s)" % [id, ", ".join(strayed.keys())])

	trial._move_commander_out()
	trial._clear_room()
	await _frames(3)
	var left := get_tree().get_nodes_in_group(&"enemy").filter(func(unit: Node) -> bool: return unit is Enemy and (unit as Enemy).in_hazard_room)
	assert_true(left.is_empty(), "%s: leaving takes everything of the room with it (%s)" % [id, ", ".join(left.map(func(unit: Node) -> String:
		return "%s %s dead=%s queued=%s" % [unit.name, (unit as Enemy).get_script().resource_path.get_file(), (unit as Enemy).is_dead, unit.is_queued_for_deletion()]))])
	game.queue_free()
	await _frames(10)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _until(done: Callable, seconds: float) -> void:
	for i in int(seconds * 60.0):
		if done.call():
			return
		await get_tree().physics_frame
