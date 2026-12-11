extends Node
## F6 acceptance scene for SkillRunner and Whirlwind. Prints PASS/FAIL then quits.
const SkillTestNumbers = preload("res://tests/skill_test_numbers.gd")

var passes: int = 0
var fails: int = 0
var _commander: CharacterBody3D


func _ready() -> void:
	SkillTestNumbers.pin()
	print("\n=======================================================")
	print("          SKILL RUNNER + WHIRLWIND VERIFICATION          ")
	print("=======================================================")

	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 10, 10)
	camera.rotation_degrees = Vector3(-45, 0, 0)
	camera.make_current()

	test_slots_and_levels()
	test_whirlwind_table()
	await test_whirlwind_hits()
	await test_cooldown_clamp_and_damage_mult()
	await test_keys_and_modes()
	await test_cooldown_time_scale()
	test_grant_and_remove()
	await test_effect_cooldown_from_cast()

	print("=======================================================")
	print("SKILL RUNNER TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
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


func _new_commander() -> CharacterBody3D:
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO
	commander.set_physics_process(false)  # tests step by hand where they need to
	return commander


func _new_enemy(scene: String, pos: Vector3) -> Enemy:
	var enemy: Enemy = (load(scene) as PackedScene).instantiate()
	add_child(enemy)
	enemy.global_position = pos
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.set_physics_process(false)
	# Enough HP that no skill hit here kills a regular unit, so every check reads the full damage.
	if not (enemy is BossEnemy):
		enemy.health.max_hp = 1000
		enemy.health.hp = 1000
	return enemy


func _dummy_active(id: StringName) -> SkillData:
	var data := SkillData.new()
	data.id = id
	data.kind = SkillData.Kind.ACTIVE
	data.values = {&"cooldown": PackedFloat32Array([1, 1, 1])}
	return data


func test_slots_and_levels() -> void:
	print("\n[GROUP 1] Slots fill from the smallest empty one, levels follow reward_picked")
	var runner := SkillRunner.new()
	add_child(runner)
	var whirlwind: SkillData = load("res://data/skills/whirlwind.tres")
	runner.catalog = [whirlwind, _dummy_active(&"b"), _dummy_active(&"c"), _dummy_active(&"d")]

	assert_true(runner.get_skill_id(0) == &"", "slots start empty")
	var slots_emitted: Array = []
	var on_slots := func(a: Array, p: Array, _l: Dictionary) -> void: slots_emitted.append([a, p])
	EventBus.skill_slots_changed.connect(on_slots)
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	EventBus.skill_slots_changed.disconnect(on_slots)
	assert_true(slots_emitted.is_empty(), "reward_picked does not emit skill_slots_changed from runner")
	assert_true(runner.get_skill_id(0) == &"whirlwind" and runner.get_level(0) == 1, "first skill takes slot 1 at level 1")
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 2)
	assert_true(runner.get_skill_id(0) == &"whirlwind" and runner.get_level(0) == 2, "same card levels up in place")
	EventBus.reward_picked.emit(&"b", &"active", 1)
	assert_true(runner.get_skill_id(1) == &"b", "second skill takes slot 2 (slot_kind is case-insensitive)")
	EventBus.reward_picked.emit(&"c", &"ACTIVE", 1)
	assert_true(runner.get_skill_id(2) == &"c", "third skill takes slot 3")
	EventBus.reward_picked.emit(&"d", &"ACTIVE", 1)
	assert_true(runner.state.active.find(&"d") == -1, "a fourth skill finds no slot")
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 3)
	assert_true(runner.get_level(0) == 3, "level 3 reached")
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 9)
	assert_true(runner.get_level(0) == 3, "level is capped at skill_max_level")
	EventBus.reward_picked.emit(&"sharpness", &"PASSIVE", 1)
	assert_true(runner.state.active.find(&"sharpness") == -1, "passive cards are ignored")
	EventBus.run_started.emit()
	assert_true(runner.get_skill_id(0) == &"" and runner.get_level(0) == 0, "run_started resets runner")
	runner.free()


func test_whirlwind_table() -> void:
	print("\n[GROUP 2] Whirlwind numbers from SkillData")
	var data: SkillData = load("res://data/skills/whirlwind.tres")
	var damage := [150.0, 190.0, 230.0]
	for i in 3:
		assert_true(is_equal_approx(data.get_value(&"damage", i + 1), damage[i]), "level %d damage %d" % [i + 1, damage[i]])
		assert_true(is_equal_approx(data.get_value(&"radius", i + 1), 3.0), "level %d radius 3 m" % [i + 1])
	assert_true(not data.values.has(&"cooldown"), "no cooldown in the data: the rank sets it")
	assert_true(data.damage_type == Enums.DamageType.PHYSICAL, "damage type is SLASH")


func test_whirlwind_hits() -> void:
	print("\n[GROUP 3] Whirlwind hits every enemy inside 3 m, no target cap")
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	var ring: Array[Enemy] = []
	for i in 12:
		var angle := TAU * float(i) / 12.0
		ring.append(_new_enemy("res://entities/enemy/grunt.tscn", Vector3(cos(angle), 0, sin(angle)) * 2.9))
	var outside := _new_enemy("res://entities/enemy/grunt.tscn", Vector3(3.6, 0, 0))
	var brute := _new_enemy("res://entities/enemy/brute.tscn", Vector3(0, 0, -1.5))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var before: Array[int] = []
	for e in ring:
		before.append(e.health.hp)
	var outside_before := outside.health.hp

	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	var casts: Array = []
	var on_cast := func(skill_id: StringName, slot: int, level: int, _origin: Vector3, radius: float) -> void:
		casts.append([skill_id, slot, level, radius])
	EventBus.skill_cast.connect(on_cast)
	var cooldown_slots: Array[StringName] = []
	var on_cooldown := func(slot_id: StringName, _remaining: float, _total: float) -> void:
		cooldown_slots.append(slot_id)
	EventBus.skill_cooldown_changed.connect(on_cooldown)
	assert_true(runner.activate(0) != null, "level 1 cast accepted")
	EventBus.skill_cast.disconnect(on_cast)
	EventBus.skill_cooldown_changed.disconnect(on_cooldown)
	assert_true(cooldown_slots == [&"skill_1"], "skill_cooldown_changed emits slot id skill_1")

	var all_hit := true
	for i in ring.size():
		if before[i] - ring[i].health.hp != 30:
			all_hit = false
	assert_true(all_hit, "all 12 enemies at 2.9 m take 30 SLASH at level 1")
	assert_true(outside.health.hp == outside_before, "enemy at 3.6 m (beyond the 3 m radius plus the hurt capsule) is untouched")
	assert_true(brute.health.hp < brute.health.max_hp, "a Brute in range is hit too")
	assert_true(casts == [[&"whirlwind", 0, 1, 3.0]], "skill_cast signalled once with slot, level, radius")
	assert_true(is_equal_approx(runner.get_cooldown_left(0), 6.0), "level 1 cooldown 6.0 s")
	assert_true(runner.activate(0) == null, "cannot recast during cooldown")

	for level in [2, 3]:
		runner.tick(10.0)
		EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", level)
		ring[0].health.hp = ring[0].health.max_hp
		var hp_before := ring[0].health.hp
		runner.activate(0)
		var expected: int = [30, 38, 46][level - 1]
		assert_true(hp_before - ring[0].health.hp == expected, "level %d deals %d" % [level, expected])
		assert_true(is_equal_approx(runner.get_cooldown_left(0), 6.0), "level %d cooldown 6 s, Whirlwind's rank C at every level" % level)

	print("[GROUP 3b] Bulwark armored phase takes 60% from SLASH")
	var boss := _new_enemy("res://entities/enemy/bulwark.tscn", Vector3(2.0, 0, 2.0))
	boss.current_phase = Enums.BossPhase.ARMORED
	await get_tree().physics_frame
	await get_tree().physics_frame
	runner.tick(10.0)
	var boss_before := boss.health.hp
	runner.activate(0)
	assert_true(boss_before - boss.health.hp == 46, "level 3 Whirlwind deals its full 46 on the armored Bulwark")

	var detached := Node3D.new()
	var whirlwind: SkillData = load("res://data/skills/whirlwind.tres")
	assert_true(WhirlwindSkill.cast(null, whirlwind, 1) == 0, "cast returns 0 for null caster")
	assert_true(WhirlwindSkill.cast(detached, whirlwind, 1) == 0, "cast returns 0 for detached caster")
	await get_tree().physics_frame
	detached.free()

	for e in ring:
		e.free()
	outside.free()
	brute.free()
	boss.free()
	commander.free()
	await get_tree().process_frame


func test_cooldown_clamp_and_damage_mult() -> void:
	print("\n[GROUP 3c] Cooldown clamp on level-up, StatBlock skill damage multiplier")
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	var grunt := _new_enemy("res://entities/enemy/grunt.tscn", Vector3(2, 0, 0))
	var boss := _new_enemy("res://entities/enemy/bulwark.tscn", Vector3(0, 0, 2))
	await get_tree().physics_frame
	await get_tree().physics_frame
	boss.current_phase = Enums.BossPhase.ARMORED
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	runner.activate(0)
	runner.tick(0.2)
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 2)
	assert_true(is_equal_approx(runner.get_cooldown_left(0), 5.8), "5.8 s left stays at the level-up: the rank's 6 s total does not change")
	runner.tick(1.5)
	runner.high_tier[&"whirlwind"] = true
	assert_true(is_equal_approx(runner.cooldown_of(&"whirlwind"), 7.0), "at its high tier Whirlwind is rank B: 7 s")
	runner.high_tier.erase(&"whirlwind")
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 3)
	assert_true(is_equal_approx(runner.get_cooldown_left(0), 4.3), "4.3 s left is below the total and stays")
	var shown: Array = []
	var on_shown := func(_slot_id: StringName, remaining: float, _total: float) -> void: shown.append(remaining)
	EventBus.skill_cooldown_changed.connect(on_shown)
	assert_true(runner.has_cooldown_left(), "a skill on cooldown counts as waiting")
	runner.reset_cooldowns()
	EventBus.skill_cooldown_changed.disconnect(on_shown)
	assert_true(runner.get_cooldown_left(0) == 0.0 and not runner.has_cooldown_left() and runner.can_use(0),
			"reset_cooldowns makes the skill ready at once")
	assert_true(shown.has(0.0), "the bar is told the skill is ready")

	runner.tick(10.0)
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	EventBus.reward_picked.emit(&"sharpness", &"PASSIVE", 1)
	grunt.health.hp = grunt.health.max_hp
	var before := grunt.health.hp
	runner.activate(0)
	assert_true(before - grunt.health.hp == 32, "Sharpness L1 (+8%%): 30 x 1.08 = 32")
	runner.tick(10.0)
	EventBus.reward_picked.emit(&"sharpness", &"PASSIVE", 3)
	EventBus.reward_picked.emit(&"mastery", &"STAT", 1)
	grunt.health.hp = grunt.health.max_hp
	before = grunt.health.hp
	var boss_before := boss.health.hp
	runner.activate(0)
	assert_true(before - grunt.health.hp == 41, "Sharpness L3 + Mastery (+36%%): 30 x 1.36 = 41")
	assert_true(boss_before - boss.health.hp == 41, "same multiplier on the armored Bulwark: 30 x 1.36 = 41, rounded once")

	await get_tree().physics_frame
	grunt.free()
	boss.free()
	commander.free()
	await get_tree().process_frame


func _press_and_step(commander: CharacterBody3D, action: StringName) -> void:
	commander._cmd_input.register_press(action)
	commander.set_physics_process(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	commander.set_physics_process(false)


func test_keys_and_modes() -> void:
	print("\n[GROUP 4] Keys 1-3 follow the mode, Stun and Recall rules")
	for action in [&"skill_1", &"skill_2", &"skill_3"]:
		assert_true(InputMap.has_action(action), "InputMap has %s" % action)
	var key := (InputMap.action_get_events(&"skill_1")[0] as InputEventKey).physical_keycode
	assert_true(key == KEY_1, "skill_1 is the physical key 1")

	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	var enemy := _new_enemy("res://entities/enemy/grunt.tscn", Vector3(1.5, 0, 0))
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)

	var hp := enemy.health.hp
	commander.is_stunned = true
	commander._stun_timer = 5.0
	await _press_and_step(commander, &"skill_1")
	assert_true(enemy.health.hp == hp, "Stunned: key 1 does nothing")
	commander.is_stunned = false

	await _press_and_step(commander, &"skill_2")
	assert_true(enemy.health.hp == hp and runner.get_cooldown_left(0) == 0.0, "Empty slot 2: key 2 does nothing")

	await _press_and_step(commander, &"skill_1")
	assert_true(enemy.health.hp == hp - 30, "Frontline: key 1 casts Whirlwind")
	assert_true(commander.is_using_skill, "the cast locks the commander for its short cast")
	assert_true(runner.get_cooldown_left(0) > 5.9, "cooldown started")
	assert_true(commander._skill_locks_movement and commander._quick_cast, "Whirlwind roots the commander for its short cast")

	await get_tree().physics_frame
	enemy.free()
	commander.free()
	await get_tree().process_frame


func test_cooldown_time_scale() -> void:
	print("\n[GROUP 5] Cooldown follows game time: x1, x2, x3 and Pause")
	var runner := SkillRunner.new()
	add_child(runner)
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	var commander := _new_commander()
	runner.caster = commander
	commander.get_node("SkillRunner").reset()
	runner.set_skill_level(&"whirlwind", 1)

	await TimeManager.wait_real(0.3)  # let the physics loop settle after the previous groups
	for scale in [1, 2, 3]:
		TimeManager.set_time_scale(scale)
		runner._cooldowns[&"whirlwind"] = 6.0
		var start: float = TimeManager.game_time
		await TimeManager.wait_real(0.8)
		var game_elapsed: float = TimeManager.game_time - start
		var used: float = 6.0 - runner.get_cooldown_left(0)
		assert_true(absf(used - game_elapsed) < 0.2 and used > 0.7 * scale, "x%d: cooldown used %.2f s of game time %.2f s" % [scale, used, game_elapsed])

	TimeManager.set_time_scale(1)
	runner._cooldowns[&"whirlwind"] = 6.0
	TimeManager.request_pause(TimeManager.REASON_USER)
	await TimeManager.wait_real(0.5)
	assert_true(is_equal_approx(runner.get_cooldown_left(0), 6.0), "Pause freezes the cooldown")
	TimeManager.release_pause(TimeManager.REASON_USER)
	TimeManager.reset()

	commander.free()
	runner.free()


func test_effect_cooldown_from_cast() -> void:
	print("\n[GROUP 8] A skill with a lasting effect counts its cooldown from the cast: effect length plus its own")
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	EventBus.skill_granted.emit(&"blade_rain", &"ACTIVE", 1, 0)
	EventBus.skill_granted.emit(&"blade_tempest", &"ACTIVE", 1, 1)
	var shown: Array = []
	var on_shown := func(slot_id: StringName, remaining: float, total: float) -> void:
		shown.append([slot_id, remaining, total])
	EventBus.skill_cooldown_changed.connect(on_shown)
	var cases := [[0, &"blade_rain", BladeRainSkill.held_time(false)], [1, &"blade_tempest", BladeTempestSkill.duration(false)]]
	for c: Array in cases:
		shown.clear()
		var slot: int = c[0]
		var expected: float = runner.cooldown_of(c[1]) + float(c[2])
		assert_true(runner.activate(slot) != null, "%s cast accepted" % c[1])
		assert_true(is_equal_approx(runner.get_cooldown_left(slot), expected),
			"%s cooldown is its effect length plus its own: %.2f s" % [c[1], expected])
		var last: Array = shown.back() if not shown.is_empty() else []
		assert_true(not last.is_empty() and is_equal_approx(last[1], expected) and is_equal_approx(last[2], expected),
			"%s: the bar is told the full time and the same total" % c[1])
		assert_true(runner.is_effect_running(slot), "%s effect is still on the field" % c[1])
		runner.tick(1.0)
		assert_true(is_equal_approx(runner.get_cooldown_left(slot), expected - 1.0),
			"%s cooldown counts down while the effect runs" % c[1])
		runner.tick(expected)
		assert_true(runner.get_cooldown_left(slot) == 0.0 and runner.can_use(slot), "%s is ready once the whole time has passed" % c[1])
	EventBus.skill_cooldown_changed.disconnect(on_shown)
	commander.free()
	await get_tree().process_frame


func test_grant_and_remove() -> void:
	print("
[GROUP 7] Granted and removed skills")
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	EventBus.skill_granted.emit(&"blade_tempest", &"ACTIVE", 1, 2)
	assert_true(runner.get_skill_id(2) == &"blade_tempest" and runner.get_level(2) == 1 and runner.get_skill_id(0) == &"",
		"skill_granted puts the skill in the given slot, not the lowest one")
	EventBus.skill_granted.emit(&"blade_tempest", &"ACTIVE", 2, 0)
	assert_true(runner.get_skill_id(0) == &"blade_tempest" and runner.get_skill_id(2) == &"" and runner.get_level(0) == 2,
		"skill_granted moves a skill that sat in another slot")
	EventBus.skill_granted.emit(&"sharpness", &"PASSIVE", 1, 0)
	assert_true(runner.state.passive.count(&"sharpness") == 0 and runner.state.get_level(&"sharpness") == 0,
		"skill_granted ignores passive cards")

	var started := runner.activate(0)
	assert_true(started != null and runner.get_cooldown_left(0) > 0.0, "blade tempest is cast and on cooldown")
	EventBus.skill_removed.emit(&"blade_tempest", &"ACTIVE")
	assert_true(runner.get_skill_id(0) == &"" and runner.get_level(0) == 0 and runner.get_cooldown_left(0) == 0.0
		and not runner.can_use(0) and runner.state.get_level(&"blade_tempest") == 0,
		"removed skill has no slot, level or cooldown and cannot be used")
	EventBus.skill_granted.emit(&"whirlwind", &"ACTIVE", 1, 0)
	assert_true(runner.get_skill_id(0) == &"whirlwind" and runner.can_use(0), "the new skill sits in the freed slot and is ready")
	EventBus.skill_removed.emit(&"whirlwind", &"PASSIVE")
	assert_true(runner.get_skill_id(0) == &"whirlwind", "skill_removed for another slot kind changes nothing")

	commander.queue_free()
