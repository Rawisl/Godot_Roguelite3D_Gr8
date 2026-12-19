extends Node
## Acceptance runner for the skill card meta levels in a run: the runner reads the level of the card
## a skill is held at, grows its areas and durations, adds the damage of the tier and leaves the
## cooldown alone; the run config takes the levels once. Prints PASS/FAIL then quits.
const SkillTestNumbers = preload("res://tests/skill_test_numbers.gd")

var passes: int = 0
var fails: int = 0


class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		last_error = OK
		return OK


func _ready() -> void:
	SkillTestNumbers.pin()
	print("\n=======================================================")
	print("            SKILL META LEVELS IN A RUN                  ")
	print("=======================================================")
	test_runner_boost()
	await test_cast_area_damage_and_cooldown()
	test_config_snapshot()
	test_fx_follows_meta()
	print("=======================================================")
	print("SKILL META TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	SkillTestNumbers.unpin()
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func test_runner_boost() -> void:
	print("\n[GROUP 1] The runner reads the card the skill is held at")
	var runner := SkillRunner.new()
	add_child(runner)
	runner.set_skill_level(&"whirlwind", 1)
	var data := runner.get_data(0)
	var base_radius := runner.tier_value(data, &"radius", 1)
	assert_true(runner.held_card(&"whirlwind") == &"whirlwind:C", "a skill at the low tier is held as its C card")
	assert_true(runner.boosted(data) == data, "no meta level, the skill itself")
	runner.meta_levels = {&"whirlwind:C": 5}
	runner.reset_meta_cache()
	assert_true(is_equal_approx(runner.tier_value(data, &"radius", 1), base_radius * 1.4), "radius x1.4 from whirlwind:C at 5")
	assert_true(is_equal_approx(runner.tier_value(runner.boosted(data), &"radius", 1), base_radius * 1.4), "boosting twice does not grow it twice")
	assert_true(is_equal_approx(runner.meta_scale(&"whirlwind", &"radius"), 1.4) and is_equal_approx(runner.meta_scale(&"whirlwind", &"damage"), 1.0), "meta_scale for visuals")
	runner.high_tier[&"whirlwind"] = true
	runner.reset_meta_cache()
	assert_true(runner.held_card(&"whirlwind") == &"whirlwind:B" and runner.meta_level(&"whirlwind") == 0, "the high tier reads whirlwind:B, still level 0")
	runner.meta_levels = {&"whirlwind:C": 5, &"whirlwind:B": 3}
	runner.reset_meta_cache()
	assert_true(runner.meta_level(&"whirlwind") == 3, "the high tier card has its own level")
	assert_true(is_equal_approx(runner.tier_value(data, &"radius", 1), data.get_tier_value(&"radius", 1, true) * 1.24), "radius x1.24 from whirlwind:B at 3")
	runner.free()


func _new_commander() -> CharacterBody3D:
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO
	commander.set_physics_process(false)
	return commander


func _new_enemy(pos: Vector3) -> Enemy:
	var enemy: Enemy = (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate()
	add_child(enemy)
	enemy.global_position = pos
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.set_physics_process(false)
	enemy.health.max_hp = 1000
	enemy.health.hp = 1000
	return enemy


## One Whirlwind cast with the given card levels: the damage taken by an enemy at 1 m and by one at 3.6 m,
## the radius that skill_cast carried and the cooldown that started.
func _cast_whirlwind(levels: Dictionary) -> Dictionary:
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	runner.meta_levels.assign(levels)
	runner.reset_meta_cache()
	var near := _new_enemy(Vector3(1.0, 0, 0))
	var far := _new_enemy(Vector3(3.6, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	var radii: Array[float] = []
	var on_cast := func(_id: StringName, _slot: int, _level: int, _origin: Vector3, radius: float) -> void:
		radii.append(radius)
	EventBus.skill_cast.connect(on_cast)
	runner.activate(0)
	EventBus.skill_cast.disconnect(on_cast)
	var result := {
		"near": near.health.max_hp - near.health.hp,
		"far": far.health.max_hp - far.health.hp,
		"radius": radii[0] if not radii.is_empty() else -1.0,
		"cooldown": runner.get_cooldown_left(0),
	}
	commander.queue_free()
	near.queue_free()
	far.queue_free()
	await get_tree().process_frame
	return result


func test_cast_area_damage_and_cooldown() -> void:
	print("\n[GROUP 2] A cast with a meta level: bigger area, a little more damage, same cooldown")
	var plain := await _cast_whirlwind({})
	var boosted := await _cast_whirlwind({&"whirlwind:C": 5})
	assert_true(plain["near"] == 30 and plain["far"] == 0, "level 0: 30 damage at 1 m, nothing at 3.6 m")
	assert_true(absf(boosted["near"] - 30 * 1.15) <= 1.0, "a C card at 5 deals 15%% more (%d)" % boosted["near"])
	assert_true(boosted["far"] > 0, "the circle reaches 3.6 m at 4.2 m of radius")
	assert_true(is_equal_approx(boosted["radius"], 4.2) and is_equal_approx(plain["radius"], 3.0), "skill_cast carries the grown radius")
	assert_true(is_equal_approx(boosted["cooldown"], plain["cooldown"]) and plain["cooldown"] > 0.0, "the cooldown does not change")


func test_config_snapshot() -> void:
	print("\n[GROUP 3] The run config takes the levels once")
	var real_repo := SaveManager.repository
	var real_data := SaveManager.data.duplicate(true)
	var real_can_write := SaveManager.can_write
	var real_loaded_from := SaveManager.loaded_from
	var real_load_failure := SaveManager.load_failure
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	SaveManager.can_write = true
	var meta := SaveManager.get_section(SaveManager.META)
	meta["cards"] = {"firebomb:B": {"level": 2, "shards": 0}}
	var config := RunLoader.build_player_config()
	meta["cards"]["firebomb:B"]["level"] = 4
	assert_true(config.skill_meta_levels == {&"firebomb:B": 2}, "levels taken once at run start")
	assert_true(RunLoader.build_config({}).skill_meta_levels.is_empty(), "tools and tests keep the plain numbers")
	var run_state := RunState.new()
	run_state.init_from_config(config)
	assert_true(run_state.get_skill_meta_levels() == {&"firebomb:B": 2}, "RunState hands them on")
	run_state.free()
	SaveManager.can_write = true
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	SaveManager.data = real_data
	SaveManager.can_write = real_can_write
	SaveManager.loaded_from = real_loaded_from
	SaveManager.load_failure = real_load_failure


func test_fx_follows_meta() -> void:
	print("\n[GROUP 4] The effects are drawn as big as the skill hits")
	var runner := SkillRunner.new()
	add_child(runner)
	runner.set_skill_level(&"firebomb", 1)
	var fx := SkillFxManager.new()
	add_child(fx)
	var plain: float = fx._value(&"firebomb", &"duration", 1, 0.0)
	var radius_plain: float = fx._value(&"firebomb", &"radius", 1, 0.0)
	runner.meta_levels = {&"firebomb:C": 5}
	runner.reset_meta_cache()
	assert_true(plain > 0.0 and is_equal_approx(fx._value(&"firebomb", &"duration", 1, 0.0), plain * 1.4), "the burn time of the effect x1.4")
	assert_true(is_equal_approx(fx._value(&"firebomb", &"radius", 1, 0.0), radius_plain * 1.4), "the radius of the effect x1.4")
	assert_true(is_equal_approx(runner.meta_scale(&"firebomb", &"dps"), 1.0), "a damage key is not grown")
	fx.queue_free()
	runner.free()
