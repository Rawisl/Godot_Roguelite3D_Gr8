extends Node
## Headless runner: the commander's death ends every skill it cast. Each active skill is cast through the runner, then
## the commander falls: the skill, its picture and the hits still to come are gone, and no enemy loses health any more.
##
## Run: --headless --path . res://tests/test_death_ends_skills_runner.tscn

const MemorySave := preload("res://tests/memory_save.gd")
const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
## Game seconds from the cast to the death, and how long the field is watched after it.
const CAST_FOR := 0.25
const WATCH_FOR := 1.6

var _passed := 0
var _failed := 0
var _fx: SkillFxManager


func _ready() -> void:
	MemorySave.use()
	print("=== Death ends skills ===")
	_fx = SkillFxManager.new()
	add_child(_fx)
	await test_every_skill()
	await test_late_hits()
	await test_burns()
	await test_passives()
	print("\n[Test] Execution complete.")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func test_every_skill() -> void:
	print("\n[CASE] every active skill")
	var alive := 0
	for data in SkillRunner.SKILLS:
		if data.passive_effect != null:
			continue
		var commander := _commander()
		var foes := _ring()
		await _wait(0.05)
		var runner: SkillRunner = commander.skill_runner
		if runner.set_skill_level(data.id, 1) < 0:
			_clear(commander, foes)
			await _wait(0.03)
			continue
		commander.aim_dir = Vector3.FORWARD
		commander.aim_point = Vector3(0.0, 0.0, -3.0)
		var cast := runner.activate(0)
		assert_true(cast != null, "%s is cast" % data.id)
		await _wait(CAST_FOR)
		if not _live_skills().is_empty():
			alive += 1
		commander.die()
		await _wait(0.03)
		var before := _health(foes)
		assert_true(_live_skills().is_empty(), "%s: the skill is gone %s" % [data.id, _live_skills()])
		assert_true(_fx.get_active_count() == 0 and _fx._cast_nodes.is_empty() and _fx.area_fx()._effects.is_empty(), "%s: so is its picture" % data.id)
		await _wait(WATCH_FOR)
		assert_true(_health(foes) == before, "%s: nobody is hurt after the death (%d of %d)" % [data.id, _health(foes), before])
		_clear(commander, foes)
		await _wait(0.03)
	assert_true(alive >= 20, "%d skills were still at work when the commander fell" % alive)


## The hits that wait on a timer or on a zone of the high tiers.
func test_late_hits() -> void:
	print("\n[CASE] hits that come later")
	for id: StringName in [&"whirlwind", &"sword_wave", &"firebomb"]:
		for dies: bool in [false, true]:
			var commander := _commander()
			var foes := _ring()
			await _wait(0.05)
			var data := load("res://data/skills/%s.tres" % id) as SkillData
			match id:
				&"whirlwind":
					WhirlwindSkill.cast(commander, data, 1, 1.0, true)
				&"sword_wave":
					SwordWaveSkill.cast(commander, data, 1, 1.0, Vector3.FORWARD, true)
				&"firebomb":
					FirebombSkill.cast(commander, data, 1, 1.0, Vector3(0.0, 0.0, -2.0), true)
			if dies:
				commander.die()
			var before := _health(foes)
			await _wait(WATCH_FOR)
			assert_true((_health(foes) == before) == dies, "%s: %s" % [id, "nothing after a death" if dies else "it hits while the commander lives"])
			_clear(commander, foes)
			await _wait(0.03)


func test_burns() -> void:
	print("\n[CASE] fires on enemies")
	var commander := _commander()
	var foes := _ring()
	await _wait(0.05)
	foes[0].apply_burn(300.0, 3.0, Enums.DamageType.MAGIC, commander, 1.0, true, false, &"firebomb")
	foes[1].apply_burn(300.0, 3.0, Enums.DamageType.PHYSICAL, commander)
	commander.die()
	assert_true(foes[0].burn_timer == 0.0, "the fire of a skill goes out")
	assert_true(foes[1].burn_timer > 0.0, "the fire of the sword burns on")
	_clear(commander, foes)
	await _wait(0.03)


func test_passives() -> void:
	print("\n[CASE] passive cards")
	var commander := _commander()
	var foes := _ring()
	await _wait(0.05)
	var info := DamageInfo.skill_hit(100.0, 1.0, Enums.DamageType.MAGIC, commander, Vector3.FORWARD)
	var bolt := PassiveBolt.send(commander, info, Vector3(0.0, 0.0, 30.0), Vector3.FORWARD, null, null)
	var runner := get_tree().get_first_node_in_group(&"passive_runner") as PassiveRunner
	runner.set_card_level(&"corpse_blast", 1)
	runner.set_card_level(&"elemental_resonance", 1)
	var corpse := runner.get_effect(&"corpse_blast") as CorpseBlastPassive
	var resonance := runner.get_effect(&"elemental_resonance") as ElementalResonancePassive
	corpse._gathering.append({"at": foes[0].global_position, "max_hp": 1000.0, "dir": Vector3.FORWARD, "left": 0.2})
	resonance.start()
	assert_true(resonance.is_active(), "the resonance runs")
	var before := _health(foes)
	commander.die()
	await _wait(0.5)
	assert_true(not is_instance_valid(bolt), "a shot in the air is gone")
	assert_true(_health(foes) == before, "a body about to blow does not go off")
	assert_true(not resonance.is_active(), "and the resonance is over")
	_clear(commander, foes)


func _commander() -> CharacterBody3D:
	var commander := COMMANDER.instantiate() as CharacterBody3D
	add_child(commander)
	commander.global_position = Vector3.ZERO
	commander.set_physics_process(false)
	return commander


## Enemies that stand still at 2 m and 4 m round the commander.
func _ring() -> Array[Enemy]:
	var foes: Array[Enemy] = []
	for i in 8:
		var enemy := GRUNT.instantiate() as Enemy
		add_child(enemy)
		enemy.global_position = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 8.0) * (2.0 if i % 2 == 0 else 4.0)
		enemy.spawn_grace = false
		enemy.is_in_spawn_zone = false
		enemy.set_physics_process(false)
		enemy.health.max_hp = 100000
		enemy.health.hp = 100000
		foes.append(enemy)
	return foes


func _health(foes: Array[Enemy]) -> int:
	return foes.reduce(func(sum: int, foe: Enemy) -> int: return sum + foe.health.hp, 0)


func _live_skills() -> Array:
	return get_children().filter(func(node: Node) -> bool:
		return (node is TimedSkill or node is FirebombZone or node is PassiveBolt) and not node.is_queued_for_deletion())


func _clear(commander: Node, foes: Array[Enemy]) -> void:
	commander.queue_free()
	for foe in foes:
		foe.queue_free()


## Waits seconds of game time, counted in physics frames as the skills count it.
func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0001:
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()


func assert_true(condition: bool, test_name: String) -> void:
	if condition:
		_passed += 1
		print("  [PASS] ", test_name)
	else:
		_failed += 1
		print("  [FAIL] ", test_name)
		push_error("FAIL: " + test_name)
