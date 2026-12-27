extends Node
## Acceptance runner for units that chase the commander only (Enemy.chase_commander_only): their target, no
## lane rush, no limit on how many attack, and the swing at a moving commander. Prints PASS/FAIL then quits.

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("                    CHASE UNIT TEST                    ")
	print("=======================================================")
	await test_chase_only_units()
	await test_swing_commits()
	print("=======================================================")
	print("CHASE UNIT TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _new_commander() -> CharacterBody3D:
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.global_position = Vector3(20, 0, 0)
	commander.set_physics_process(false)
	return commander


func _new_unit(scene_path: String) -> Enemy:
	var enemy: Enemy = (load(scene_path) as PackedScene).instantiate()
	enemy.chase_commander_only = true
	add_child(enemy)
	enemy.global_position = Vector3(30, 0, 0)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.set_physics_process(false)
	return enemy


func test_chase_only_units() -> void:
	print("\n[GROUP 1] A chasing unit goes for the commander and never turns away")
	var commander := _new_commander()
	var brute := _new_unit("res://entities/enemy/brute.tscn")
	assert_true(not brute.rush_active, "a Brute does not rush along the lane to the Fortress")
	# Many units on the commander: none has to wait for a place.
	var crowd: Array[Enemy] = []
	for i in 12:
		crowd.append(_new_unit("res://entities/enemy/grunt.tscn"))
	var all_hold := true
	for unit in crowd:
		if not unit._try_hold_hero_place(commander):
			all_hold = false
	assert_true(all_hold, "twelve melee units may all attack the commander at once")
	brute._check_blocked_path()
	assert_true(not brute.breaking_through, "a blocked way never sends it against a tower")
	brute._find_best_target()
	assert_true(brute.current_target == commander, "its target is the commander")
	for unit in crowd:
		unit.queue_free()
	brute.queue_free()
	commander.queue_free()
	await get_tree().process_frame


func test_swing_commits() -> void:
	print("\n[GROUP 2] A chasing unit swings at a moving commander")
	var commander := _new_commander()
	var grunt := _new_unit("res://entities/enemy/grunt.tscn")
	grunt.current_target = commander
	commander.velocity = Vector3.ZERO
	var still_reach := grunt._melee_reach()
	assert_true(is_equal_approx(grunt._commit_reach(), 0.0), "a commander standing still adds no reach")
	commander.velocity = Vector3(6.0, 0.0, 0.0)
	var moving := grunt._commit_reach()
	assert_true(is_equal_approx(moving, 6.0 * 0.35), "a commander at 6 m/s adds the ground it covers in the wind-up (%.2f m)" % moving)
	assert_true(grunt._melee_reach() > still_reach + 1.0 and is_equal_approx(grunt._attack_lunge(), GameConfig.enemy_attack_lunge), "the swing reaches that far ahead but the step forward stays short")
	commander.velocity = Vector3(40.0, 0.0, 0.0)
	assert_true(is_equal_approx(grunt._commit_reach(), Enemy.COMMIT_REACH_MAX), "the reach is capped")
	var brute := _new_unit("res://entities/enemy/brute.tscn")
	brute.current_target = commander
	var shown: Array = []
	var on_cone := func(_kind: StringName, _from: Vector3, _dir: Vector3, _reach: float, _arc: float, _w: float, windup: float) -> void: shown.append(windup)
	EventBus.melee_telegraph_started.connect(on_cone)
	brute._send_swing_telegraph(brute._get_attack_windup())
	EventBus.melee_telegraph_started.disconnect(on_cone)
	assert_true(shown.size() == 1, "a Brute still shows the cone of its swing")
	brute.free()
	var ordinary: Enemy = (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate()
	add_child(ordinary)
	ordinary.set_physics_process(false)
	ordinary.current_target = commander
	assert_true(is_equal_approx(ordinary._commit_reach(), 0.0) and is_equal_approx(ordinary._get_attack_windup(), 0.35), "an ordinary unit is unchanged")
	ordinary.queue_free()
	grunt.queue_free()
	commander.queue_free()
	await get_tree().process_frame
