extends Node
## Acceptance scene for BladeTempestSkill, the tiered burst: one turn (two on the high tier) of the
## Whirlwind sweep that hits each enemy in the ring as it passes and throws Sword Waves from the ring
## edge at even steps, while the commander spins for the burst's length.
const SkillTestNumbers = preload("res://tests/skill_test_numbers.gd")

const BLADE_TEMPEST: SkillData = preload("res://data/skills/blade_tempest.tres")
const WHIRL_DAMAGE := 25
const WAVE_DAMAGE := 24
const STEP := 1.0 / 60.0

var passes: int = 0
var fails: int = 0


class DummyCaster extends Node3D:
	var aim_dir: Vector3 = Vector3.RIGHT
	var is_dead: bool = false


class DummyEnemy extends Node3D:
	var is_dead: bool = false
	var hits: Array[DamageInfo] = []

	## A hurt box like the real enemies have: the skills hit what their volume touches.
	func _init() -> void:
		var hurt_box := Area3D.new()
		hurt_box.name = &"HurtBox"
		hurt_box.collision_layer = HitboxQuery.ENEMY_HURT_LAYER
		hurt_box.collision_mask = 0
		hurt_box.monitoring = false
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		shape.shape = capsule
		shape.position = Vector3(0, 0.9, 0)
		hurt_box.add_child(shape)
		add_child(hurt_box)

	func take_damage(info: DamageInfo) -> void:
		hits.append(info)

	func count(amount: int) -> int:
		var total := 0
		for info in hits:
			if info.amount == amount:
				total += 1
		return total


func _ready() -> void:
	SkillTestNumbers.pin()
	print("\n=======================================================")
	print("              BLADE TEMPEST VERIFICATION                ")
	print("=======================================================")

	test_tier_numbers()
	test_head_turns_clockwise()
	await test_low_tier_hits()
	await test_high_tier_hits()
	await test_close_enemy_takes_one_wave_a_turn()
	await test_overshoot_hits_no_one_twice()
	await test_commander_spins_for_the_burst()
	await test_dodge_cuts_the_burst()

	print("=======================================================")
	print("BLADE TEMPEST TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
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


func _new_caster() -> DummyCaster:
	var caster := DummyCaster.new()
	add_child(caster)
	caster.global_position = Vector3.ZERO
	return caster


func _new_enemy(pos: Vector3) -> DummyEnemy:
	var enemy := DummyEnemy.new()
	add_child(enemy)
	enemy.global_position = pos
	return enemy


## Runs a burst by hand to its end in STEP ticks.
## Ticks the skill to its end, and the waves it threw (Sword Wave sweeps) along with it until they land.
func _run(skill: BladeTempestSkill) -> void:
	skill.set_physics_process(false)
	var parent := skill.get_parent()
	var guard := 0
	while guard < 600:
		var busy := false
		if is_instance_valid(skill) and not skill.is_queued_for_deletion():
			skill.tick(STEP)
			busy = true
		for node in parent.get_children():
			if node is SwordWaveSkill.Sweep and not node.is_queued_for_deletion():
				node.set_physics_process(false)
				node.tick(STEP)
				busy = true
		if not busy:
			break
		guard += 1


func test_tier_numbers() -> void:
	print("\n[GROUP 1] Turns, waves and length per tier")
	assert_true(BladeTempestSkill.wave_marks(false).size() == 3, "the low tier throws 3 waves")
	assert_true(BladeTempestSkill.wave_marks(true).size() == 10, "the high tier throws 5 waves on each of its 2 turns")
	assert_true(is_equal_approx(BladeTempestSkill.duration(false), (1.0 + 30.0 / 360.0) * 0.45),
			"the low tier turns once and 30 degrees more in 0.45 s a turn")
	assert_true(is_equal_approx(BladeTempestSkill.duration(true), (2.0 + 30.0 / 360.0) * 0.25),
			"the high tier turns twice and 30 degrees more in 0.25 s a turn")
	var high := BladeTempestSkill.wave_marks(true)
	assert_true(is_equal_approx(high[5], TAU * (1.0 + 0.5 / 5.0)),
			"the second turn's first wave sits half a step on from the first turn's")
	# A wave leaves 0.3 m out, 0.2 m wide, and is at full width as its front leaves the ring.
	var sweep := SwordWaveSkill.Sweep.new()
	sweep.width = 4.0
	sweep.start = BladeTempestSkill.WAVE_START
	sweep.start_width = BladeTempestSkill.WAVE_START_WIDTH
	sweep.grow_end = 3.0
	assert_true(is_equal_approx(BladeTempestSkill.WAVE_START, 0.3) and is_equal_approx(sweep.width_at(0.3), 0.2),
			"a wave leaves 0.3 m from the caster, 0.2 m wide")
	assert_true(is_equal_approx(sweep.width_at(1.65), 2.1), "halfway to the ring edge it is halfway to its width")
	assert_true(is_equal_approx(sweep.width_at(3.0), 4.0) and is_equal_approx(sweep.width_at(5.0), 4.0),
			"it is at full width from the ring edge on")
	sweep.start_width = -1.0
	assert_true(is_equal_approx(sweep.width_at(0.5), 4.0), "a plain Sword Wave is full width from the start")
	sweep.free()


func test_head_turns_clockwise() -> void:
	print("\n[GROUP 2] The head turns clockwise seen from above (+X right, +Z down)")
	var caster := _new_caster()
	var skill := TimedSkill.spawn(BladeTempestSkill.new(), caster, BLADE_TEMPEST, 1, 1.0, Vector3.ZERO) as BladeTempestSkill
	skill.set_physics_process(false)
	assert_true(skill.head_dir(0.0).is_equal_approx(Vector3.RIGHT), "the head starts along the aim")
	assert_true(skill.head_dir(PI * 0.5).is_equal_approx(Vector3.BACK), "a quarter turn later it points +Z (down on a top view)")
	skill.free()
	caster.free()


func test_low_tier_hits() -> void:
	print("\n[GROUP 3] Low tier: one pass of the ring, three waves from the caster")
	var caster := _new_caster()
	var in_ring := _new_enemy(Vector3(1.0, 0, -1.0))
	var near_aim := _new_enemy(Vector3(1.0, 0, 0))
	var on_wave := _new_enemy(Vector3(5.0, 0, 0))
	var beside := _new_enemy(Vector3(0, 0, -6.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var skill := TimedSkill.spawn(BladeTempestSkill.new(), caster, BLADE_TEMPEST, 1, 1.0, Vector3.ZERO) as BladeTempestSkill
	_run(skill)
	assert_true(in_ring.count(WHIRL_DAMAGE) == 1, "an enemy in the ring is hit once by the one turn (got %d)" % in_ring.count(WHIRL_DAMAGE))
	assert_true(near_aim.count(WAVE_DAMAGE) == 1, "the wave along the aim leaves from the caster and hits 1 m out")
	assert_true(on_wave.count(WAVE_DAMAGE) == 1, "the first wave flies along the aim and hits 5 m out")
	assert_true(beside.hits.is_empty(), "an enemy 6 m out between two waves is not hit")
	for node in [in_ring, near_aim, on_wave, beside, caster]:
		node.free()
	await get_tree().process_frame


func test_high_tier_hits() -> void:
	print("\n[GROUP 4] High tier: two passes of the ring")
	var caster := _new_caster()
	var behind := _new_enemy(Vector3(-2.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var skill := TimedSkill.spawn(BladeTempestSkill.new(), caster, BLADE_TEMPEST, 1, 1.0, Vector3.ZERO, true) as BladeTempestSkill
	_run(skill)
	assert_true(behind.count(WHIRL_DAMAGE) == 2, "an enemy in the ring is hit by each of the two turns (got %d)" % behind.count(WHIRL_DAMAGE))
	behind.free()
	caster.free()
	await get_tree().process_frame


func test_close_enemy_takes_one_wave_a_turn() -> void:
	print("\n[GROUP 4b] An enemy where the waves overlap takes one wave a turn")
	for high in [false, true]:
		var caster := _new_caster()
		var close := _new_enemy(Vector3(1.0, 0, 0.6))
		var far := _new_enemy(Vector3(5.0, 0, 0))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var skill := TimedSkill.spawn(BladeTempestSkill.new(), caster, BLADE_TEMPEST, 1, 1.0, Vector3.ZERO, high) as BladeTempestSkill
		_run(skill)
		var turns := BladeTempestSkill.turns(high)
		assert_true(close.count(WAVE_DAMAGE) == turns,
				"%s tier: the close enemy takes %d wave hits, one a turn (got %d)" % ["high" if high else "low", turns, close.count(WAVE_DAMAGE)])
		assert_true(far.count(WAVE_DAMAGE) >= 1, "%s tier: a wave still reaches an enemy 5 m out" % ["high" if high else "low"])
		for node in [close, far, caster]:
			node.free()
		await get_tree().process_frame


func test_overshoot_hits_no_one_twice() -> void:
	print("\n[GROUP 4c] The last 30 degrees of the swing pass no enemy a second time")
	for high in [false, true]:
		var caster := _new_caster()
		var on_aim := _new_enemy(Vector3(2.0, 0, 0))
		var past_aim := _new_enemy(Vector3(2.0, 0, 0.5))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var skill := TimedSkill.spawn(BladeTempestSkill.new(), caster, BLADE_TEMPEST, 1, 1.0, Vector3.ZERO, high) as BladeTempestSkill
		_run(skill)
		var turns := BladeTempestSkill.turns(high)
		for enemy: DummyEnemy in [on_aim, past_aim]:
			assert_true(enemy.count(WHIRL_DAMAGE) == turns, "%s tier: an enemy the overshoot passes again is hit %d times, once a turn (got %d)"
					% ["high" if high else "low", turns, enemy.count(WHIRL_DAMAGE)])
		for node in [on_aim, past_aim, caster]:
			node.free()
		await get_tree().process_frame


func _new_commander() -> CharacterBody3D:
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO
	commander.set_physics_process(false)
	EventBus.reward_picked.emit(&"blade_tempest", &"ACTIVE", 1)
	return commander


func test_commander_spins_for_the_burst() -> void:
	print("\n[GROUP 5] The commander spins for the burst's length")
	var commander := _new_commander()
	commander.skill_runner.high_tier[&"blade_tempest"] = true
	commander.call(&"_try_skill", 0)
	var length := BladeTempestSkill.duration(true)
	assert_true(commander.is_using_skill, "the commander is busy with the skill")
	assert_true(is_equal_approx(commander._skill_timer, length) and is_equal_approx(commander._spin_loop_left, length),
			"it spins for the high tier's %.2f s" % length)
	commander.free()
	await get_tree().process_frame


func test_dodge_cuts_the_burst() -> void:
	print("\n[GROUP 6] A dodge cuts the sweep and its waves")
	var commander := _new_commander()
	var cut := [false]
	var on_cut := func(id: StringName) -> void:
		if id == &"blade_tempest":
			cut[0] = true
	EventBus.skill_cast_interrupted.connect(on_cut)
	commander.call(&"_try_skill", 0)
	var skill := commander.get_parent().find_child("BladeTempest", false, false) as BladeTempestSkill
	assert_true(skill != null, "the burst runs beside the commander")
	commander.call(&"_interrupt_skill")
	EventBus.skill_cast_interrupted.disconnect(on_cut)
	assert_true(cut[0], "cutting the spin announces skill_cast_interrupted for Blade Tempest")
	assert_true(skill == null or skill.is_queued_for_deletion(), "the burst stops with the spin")
	assert_true(commander._spin_loop_left == 0.0, "the spin loop stops")
	commander.free()
	await get_tree().process_frame
