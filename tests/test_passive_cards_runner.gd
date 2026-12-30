extends Node
## Runner for the passive cards: their data, PassiveRunner (taking, levelling, removing), the commander's
## hooks they listen to, what each of the ten cards does and which behaviour of the enemies it answers. Sharpness, Armored and Lifesteal are stat cards.
## Prints PASS/FAIL then quits.

const LAB := "res://tests/passive_lab.tscn"
const GRUNT := "res://entities/enemy/grunt.tscn"
const IDS: Array[StringName] = [&"fourth_edge", &"aftershock", &"perfect_rhythm", &"frost_edge", &"corpse_blast",
		&"kill_streak", &"soul_harvest", &"spell_echo", &"spirit_charge", &"elemental_resonance"]
const TIERS: Dictionary[StringName, int] = {&"aftershock": 0, &"kill_streak": 2, &"fourth_edge": 1, &"frost_edge": 1,
		&"corpse_blast": 1, &"spell_echo": 1, &"perfect_rhythm": 2, &"soul_harvest": 2, &"spirit_charge": 2,
		&"elemental_resonance": 3}

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("          PASSIVE CARDS VERIFICATION                    ")
	print("=======================================================")
	# The commander's tick needs a camera.
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 10, 10)
	camera.rotation_degrees = Vector3(-45, 0, 0)
	camera.make_current()
	test_data()
	await test_runner_life()
	await test_commander_hooks()
	await test_aftershock()
	await test_spirit_fox()
	test_fox_rounds()
	test_fox_tail()
	await test_guard_breaker()
	await test_guard_breaker_cut_swing()
	await test_frost_circle()
	await test_cleansing_fire()
	await test_spell_snatcher()
	await test_riposte()
	await test_riposte_on_commander()
	await test_riposte_against_shots()
	await test_parried_blow_brings_nothing()
	await test_soul_snatcher()
	await test_spirit_swords()
	await test_resonance()
	await test_resonance_debuffs()
	await test_resonance_echo()
	await test_no_healing()
	await test_things_move_along()
	await test_looks()
	await test_swapped_steps()
	await test_commander_out_of_the_fight()
	await test_guard_breaker_on_a_covered_whelp()
	await test_passive_lab()
	# Let the blast looks fade and free themselves before quitting.
	await _frames(40)
	print("=======================================================")
	print("PASSIVE CARDS TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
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
	commander.global_position = Vector3.ZERO
	commander.set_physics_process(false)
	return commander


func _new_enemy(pos: Vector3) -> Enemy:
	var enemy: Enemy = (load(GRUNT) as PackedScene).instantiate()
	add_child(enemy)
	enemy.global_position = pos
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.set_physics_process(false)
	enemy.health.max_hp = 1000
	enemy.health.hp = 1000
	return enemy


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _clear(nodes: Array) -> void:
	for node in nodes:
		if is_instance_valid(node):
			node.queue_free()
	await _frames(2)


## The effect of card on the commander's passive runner.
func _card(commander: Node, card_id: StringName) -> PassiveEffect:
	var runner: PassiveRunner = commander.passive_runner
	runner.set_card_level(card_id, 1)
	return runner.get_effect(card_id)


func _skill_info(commander: Node, type: Enums.DamageType) -> DamageInfo:
	return DamageInfo.skill_hit(100.0, 1.0, type, commander, Vector3.FORWARD)


func _swing(gap: float, rushed := false, strike_in := 0.1) -> Dictionary:
	return {"combo_step": 2, "origin": Vector3.ZERO, "direction": Vector3.FORWARD, "reach": 2.0, "arc_deg": 120.0,
			"speed": 1.0, "strike_in": strike_in, "length": 0.4, "rhythm_gap": gap, "rushed": rushed}


func test_data() -> void:
	print("\n[GROUP 1] Card data")
	var config: RewardConfig = load("res://data/config/reward_config.tres")
	var pool: RewardPool = load("res://data/config/reward_pool.tres")
	var pooled: Array[StringName] = []
	for skill in pool.skills:
		pooled.append(skill.id)
	for id in IDS:
		var data: SkillData = load("res://data/skills/%s.tres" % id)
		assert_true(data != null and data.kind == SkillData.Kind.PASSIVE, "%s is a passive card" % id)
		var made: Object = data.passive_effect.new() if data.passive_effect != null else null
		assert_true(made is PassiveEffect, "%s has a passive effect" % id)
		if made != null:
			made.free()
		assert_true(data.validate().is_empty(), "%s passes validate()" % id)
		assert_true(data.icon != null and data.icon_plain != null, "%s has its icons" % id)
		assert_true(tr(data.name_key) != String(data.name_key) and tr(data.description_key) != String(data.description_key),
				"%s has its name and description" % id)
		assert_true(config.tier_of(id) == TIERS[id], "%s is tier %d" % [id, TIERS[id]])
		assert_true(pooled.has(id), "%s is in the reward pool" % id)
		assert_true(PassiveRunner.PASSIVES.has(data), "%s is known to PassiveRunner" % id)
	for id in IDS:
		var countered: Array[StringName] = (load("res://data/skills/%s.tres" % id) as SkillData).counters
		var unknown := countered.filter(func(enemy: StringName) -> bool: return tr("enemy.%s" % enemy) == "enemy.%s" % enemy)
		assert_true(countered.size() >= 3 and unknown.is_empty(), "%s names the enemies it answers" % id)
	for id in [&"sharpness", &"armored", &"lifesteal"]:
		var old: SkillData = load("res://data/skills/%s.tres" % id)
		assert_true(old.kind == SkillData.Kind.STAT and old.passive_effect == null, "%s is a stat card" % id)
		assert_true(not old.is_slotted(), "%s takes no passive slot" % id)


func test_runner_life() -> void:
	print("\n[GROUP 2] Taking and removing a card")
	var commander := _new_commander()
	var runner: PassiveRunner = commander.passive_runner
	assert_true(runner != null and runner.get_parent() == commander, "the commander has a PassiveRunner")
	EventBus.reward_picked.emit(&"kill_streak", &"PASSIVE", 1)
	var effect := runner.get_effect(&"kill_streak")
	assert_true(effect is KillStreakPassive and effect.level == 1, "a pick makes the card's effect at level 1")
	EventBus.reward_picked.emit(&"kill_streak", &"PASSIVE", 2)
	assert_true(runner.get_effect(&"kill_streak") == effect and effect.level == 2, "another pick keeps the same effect")
	EventBus.reward_picked.emit(&"armored", &"STAT", 1)
	assert_true(not runner.has_card(&"armored"), "a card without a passive effect is left to the stat cards")
	EventBus.skill_removed.emit(&"kill_streak", &"PASSIVE")
	assert_true(not runner.has_card(&"kill_streak"), "a card pushed out of its slot is gone")
	runner.set_card_level(&"spirit_charge", 1)
	EventBus.run_started.emit()
	assert_true(not runner.has_card(&"spirit_charge"), "a new run starts with no passive card")
	await _clear([commander])


func test_commander_hooks() -> void:
	print("\n[GROUP 3] Commander hooks")
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(0, 0, 3))
	await _frames(2)
	var landed: Array = []
	var on_landed := func(target: Node3D, info: DamageInfo) -> void: landed.append([target, info])
	EventBus.commander_hit_landed.connect(on_landed)
	grunt.take_damage(_skill_info(commander, Enums.DamageType.PHYSICAL))
	assert_true(landed.size() == 1 and landed[0][0] == grunt, "a commander skill hit sends commander_hit_landed")
	EventBus.commander_hit_landed.disconnect(on_landed)

	var runner: PassiveRunner = commander.passive_runner
	var resonance := _card(commander, &"elemental_resonance") as ElementalResonancePassive
	var passive_hit := _skill_info(commander, Enums.DamageType.PHYSICAL)
	passive_hit.is_passive = true
	runner._on_hit_landed(grunt, passive_hit)
	assert_true(resonance.hits == 0 and not resonance.is_active(), "the runner passes no passive hit on to the cards")

	# Rhythm gap and early presses ride on the swing.
	var swings: Array[Dictionary] = []
	var on_swing := func(swing: Dictionary) -> void: swings.append(swing)
	EventBus.commander_swing_started.connect(on_swing)
	commander._start_attack(1)
	assert_true(swings.size() == 1 and float(swings[0].rhythm_gap) < 0.0 and not bool(swings[0].rushed),
			"the first swing has no rhythm gap")
	# An attack press long before the commander is free is dropped, not buffered.
	var input: CommanderInput = commander._cmd_input
	input.register_press(&"attack")
	input.next_command(func(_command: StringName) -> float: return 1.0)
	commander._end_attack()
	commander.set_physics_process(true)
	await _frames(3)
	commander.set_physics_process(false)
	commander._start_attack(2)
	assert_true(swings.size() == 2 and bool(swings[1].rushed), "a press dropped during the last swing marks the next one rushed")
	assert_true(swings.size() == 2 and float(swings[1].rhythm_gap) > 0.0 and float(swings[1].rhythm_gap) < 0.2,
			"the swing after a finished one carries the time since it ended")
	commander._interrupt_attack(true)
	commander._start_attack(1)
	assert_true(swings.size() == 3 and float(swings[2].rhythm_gap) < 0.0 and not bool(swings[2].rushed),
			"a cut swing leaves no gap and the early press was read once")
	commander._end_attack()
	EventBus.commander_swing_started.disconnect(on_swing)

	commander.skill_runner.set_skill_slot(&"whirlwind", 0, 1)
	commander.skill_runner._cooldowns[&"whirlwind"] = 5.0
	commander.skill_runner.cut_cooldowns(1.5)
	assert_true(is_equal_approx(commander.skill_runner.get_cooldown_left(0), 3.5), "cut_cooldowns takes seconds off a counting cooldown")
	commander.skill_runner.cut_cooldowns(10.0)
	assert_true(commander.skill_runner.get_cooldown_left(0) == 0.0, "a cooldown never goes below 0")
	commander.skill_runner._cooldowns[&"whirlwind"] = 5.0
	commander.skill_runner.cut_cooldowns(1.5, 4.0)
	assert_true(is_equal_approx(commander.skill_runner.get_cooldown_left(0), 4.0), "a cut with a floor stops at the floor")
	commander.skill_runner._cooldowns[&"whirlwind"] = 3.0
	commander.skill_runner.cut_cooldowns(1.5, 4.0)
	assert_true(is_equal_approx(commander.skill_runner.get_cooldown_left(0), 3.0), "a cooldown at or under the floor is not cut")
	await _clear([commander, grunt])


## Ground for a commander that runs its own physics; free it with the commander.
func _new_floor() -> StaticBody3D:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)
	return ground


## Plays swing hit_index of the commander for real; dodge cuts it in its windup. Runs until the commander is
## free again and returns how many bolts were sent meanwhile.
func _play_swing(commander: CharacterBody3D, hit_index: int, dodge := false) -> int:
	var sent: Array[Node] = []
	var on_child := func(node: Node) -> void:
		if node is PassiveBolt:
			sent.append(node)
	child_entered_tree.connect(on_child)
	commander._start_attack(hit_index)
	commander.set_physics_process(true)
	await _frames(1)
	if dodge:
		assert_true(commander.is_attacking and not commander._has_struck, "the dodge comes before the blade lands")
		commander._try_dodge(get_viewport().get_camera_3d())
		assert_true(commander.is_dodging and not commander.is_attacking, "the dodge cuts the swing")
	# Long enough for the cut swing's blade to have landed.
	await _frames(40)
	for i in 120:
		if not commander.is_attacking and not commander.is_dodging:
			break
		await _frames(1)
	commander.set_physics_process(false)
	child_entered_tree.disconnect(on_child)
	return sent.size()


func _bolts() -> Array[PassiveBolt]:
	var found: Array[PassiveBolt] = []
	for child in get_children():
		if child is PassiveBolt and not child.is_queued_for_deletion():
			found.append(child)
	return found


func _unit(path: String, pos: Vector3) -> Enemy:
	var enemy: Enemy = (load(path) as PackedScene).instantiate()
	add_child(enemy)
	enemy.global_position = pos
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.set_physics_process(false)
	enemy.health.max_hp = 1000
	enemy.health.hp = 1000
	return enemy


func _blow(from: Node, area := false) -> DamageInfo:
	var info := DamageInfo.new(10, Enums.DamageType.PHYSICAL, from, 0.0, Vector3.FORWARD)
	info.is_area = area
	return info


func test_aftershock() -> void:
	print("\n[GROUP 4] Aftershock")
	var commander := _new_commander()
	var a := _new_enemy(Vector3(0, 0, 2))
	var beside := _new_enemy(Vector3(0, 0, 5))
	var far := _new_enemy(Vector3(0, 0, 9))
	await _frames(2)
	var shock := _card(commander, &"aftershock") as AftershockPassive
	shock.on_sword_hit(1, Vector3.BACK, [a])
	shock.on_sword_hit(2, Vector3.BACK, [a])
	assert_true(a.health.hp == 1000, "two hits only gather")
	shock.on_sword_hit(3, Vector3.BACK, [a])
	assert_true(a.health.hp < 1000 and beside.health.hp < 1000, "the third hit blasts, one enemy hit is enough")
	assert_true(far.health.hp == 1000, "an enemy out of the radius is untouched")
	assert_true(a.is_thrown_up(), "small enemies are thrown up")
	assert_true(shock.charge == 0, "it gathers from nothing again")
	await _clear([commander, a, beside, far])


func test_spirit_fox() -> void:
	print("\n[GROUP 5] Spirit Fox")
	var commander := _new_commander()
	var near := _new_enemy(Vector3(0, 0, 2))
	var archer := _unit("res://entities/enemy/archer.tscn", Vector3(0, 0, 9))
	var beyond := _unit("res://entities/enemy/archer.tscn", Vector3(0, 0, 16))
	await _frames(2)
	var fox := _card(commander, &"kill_streak") as KillStreakPassive
	fox.set_physics_process(false)
	assert_true(fox.pick_prey() == archer, "a shooter goes before a nearer melee unit")
	assert_true(fox.fox_count() == 2, "two foxes run along")
	fox._physics_process(3.0)
	assert_true(fox._hunts.is_empty() and fox._foxes.all(func(one: SpiritFox) -> bool: return one.charge == 0.0), "rested, they still only run their rounds")
	var struck := func(kind: StringName) -> void:
		var info := DamageInfo.outgoing(10.0, 1.0, Enums.DamageType.PHYSICAL, commander, 0.0, Vector3.FORWARD, kind == &"burn")
		info.is_passive = kind == &"card"
		info.is_skill = kind == &"skill"
		EventBus.commander_hit_landed.emit(near, info)
	struck.call(&"burn")
	struck.call(&"card")
	assert_true(fox.roused == 0.0, "neither a burn nor the hit of a card rouses them")
	for kind: StringName in [&"sword", &"skill"]:
		fox.roused = 0.0
		struck.call(kind)
		assert_true(fox.roused == 3.0, "a hit of the commander does: %s" % kind)
	fox.roused = 0.0
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [near])
	assert_true(fox.roused == 3.0, "and so does a swing a shield took")
	fox._physics_process(0.01)
	assert_true(fox._hunts.size() == 1 and fox._hunts[0].prey == archer and is_equal_approx(fox.wait, 0.35), "one of them goes at once, the others stay")
	assert_true(fox.pick_prey() == near, "the next one looks for somebody else")
	fox._tick_hunts(1.0)
	assert_true(archer.health.hp < 1000 and archer.stagger_timer <= 0.0 and archer.stun_immunity_timer <= 0.0, "the bite hurts and does not stun")
	assert_true(near.health.hp == 1000 and beyond.health.hp == 1000, "nobody else is bitten")
	assert_true(fox._rests[0] == 1.0 and fox._rests[1] == 0.0, "the one that went rests 1 s, the next is ready")
	fox._physics_process(0.3)
	assert_true(fox._hunts.is_empty(), "with 0.35 s between two of them")
	fox._physics_process(0.06)
	assert_true(fox._hunts.size() == 1 and fox._hunts[0].fox == fox._foxes[1], "then the second goes")
	fox._hunts.clear()
	fox._physics_process(0.5)
	assert_true(fox._hunts.is_empty(), "and the first waits until it is rested")
	fox._physics_process(0.15)
	assert_true(fox._hunts.size() == 1 and fox._hunts[0].fox == fox._foxes[0], "then goes again")
	fox._hunts.clear()
	fox._physics_process(1.9)
	assert_true(fox.roused > 0.0 and fox._hunts.size() == 1, "nearly three seconds after the hit they still hunt")
	fox._hunts.clear()
	fox._physics_process(0.2)
	fox._physics_process(3.0)
	assert_true(fox.roused == 0.0 and fox._hunts.is_empty(), "three seconds without a hit and they stop")
	struck.call(&"sword")
	fox.on_commander_died()
	assert_true(fox.roused == 0.0, "a fall calms them too")
	fox._rests.fill(1.5)
	var rest := fox._rests[0]
	fox.on_enemy_killed(Vector3.ZERO)
	assert_true(is_equal_approx(fox._rests[0], maxf(0.0, rest - 1.0)), "a kill takes a second off their rest")
	# Their legs are part of the body, and bend so that the sole is where the stride puts it.
	var off := 0.0
	for hind: bool in [true, false]:
		for to: Vector3 in [Vector3(0.0, -0.5, 0.0), Vector3(0.0, -0.46, 0.22), Vector3(0.0, -0.44, -0.22), Vector3(0.0, -0.36, 0.05)]:
			var bend := SpiritFox.leg_bend(to, hind, 0.0)
			var knee := Vector3.DOWN.rotated(Vector3.RIGHT, bend.x) * PassiveShapes.FOX_THIGH
			var ankle := knee + Vector3.DOWN.rotated(Vector3.RIGHT, bend.x + bend.y) * PassiveShapes.FOX_SHIN
			off = maxf(off, ankle.distance_to(to + Vector3.UP * PassiveShapes.FOX_PAW))
	assert_true(off < 0.01, "a fox's paws reach where its stride puts them (%.3f m off)" % off)
	var runs: Array[SpiritFox] = []
	for i in 4:
		fox.hunt(near)
		runs.append(fox._hunts[-1].fox)
	assert_true(runs[0] != runs[1] and runs[2] == runs[0] and runs[3] == runs[1], "they take turns")
	fox._hunts.clear()
	archer.queue_free()
	beyond.queue_free()
	await _frames(2)
	assert_true(fox.pick_prey() == near, "with no shooter left it takes the nearest")
	var assassin := _unit("res://entities/enemy/assassin.tscn", Vector3(0, 0, 10))
	await _frames(2)
	assert_true(assassin.is_in_stealth() and fox.pick_prey() == assassin, "a hidden assassin is prey")
	fox.bite(assassin)
	assert_true(not assassin.is_in_stealth(), "the bite shows it for good")
	var bat := _unit("res://levels/cave/enemies/units/bat.tscn", Vector3(4, 3, 4))
	await _frames(2)
	bat.set(&"flight", 2)
	assert_true(bool(bat.call(&"is_perched")), "a bat hangs on a tower")
	fox.bite(bat)
	assert_true(not bool(bat.call(&"is_perched")) and bat.stagger_timer <= 0.0, "the bite takes it off, unstunned")
	await _clear([commander, near, assassin, bat])


## The foxes run round their master, evenly spaced, and keep off it whatever they or it do.
func test_fox_rounds() -> void:
	var master := Node3D.new()
	add_child(master)
	var foxes: Array[SpiritFox] = []
	for i in 3:
		var made := SpiritFox.new()
		made.master = master
		made.mates = foxes
		made.step_ahead(i, 3)
		foxes.append(made)
		add_child(made)
		made.set_process(false)
	var seen := {"near": INF, "turn": 0.0, "round": 0.0}
	var step := func(count: int, way: Vector3) -> void:
		for i in count:
			master.global_position += way / 60.0
			for fox in foxes:
				var was := fox.global_position - master.global_position
				var looked := fox.rotation.y
				fox._process(1.0 / 60.0)
				var out := fox.global_position - master.global_position
				seen.near = minf(seen.near, Vector2(out.x, out.z).length())
				seen.turn = maxf(seen.turn, absf(rad_to_deg(angle_difference(looked, fox.rotation.y))))
				if fox == foxes[0]:
					seen.round += Vector2(was.x, -was.z).angle_to(Vector2(out.x, -out.z))
	step.call(360, Vector3.ZERO)
	assert_true(seen.round > TAU, "a fox runs round its master (%.1f times in 6 s)" % (seen.round / TAU))
	var middle := (foxes[0].global_position + foxes[1].global_position + foxes[2].global_position) / 3.0
	assert_true((middle - master.global_position).length() < 0.4, "the other two are a third of the way round before and behind it (%.2f)" % (middle - master.global_position).length())
	assert_true(seen.turn < 3.0, "with no jerk (%.1f degrees a frame at most)" % seen.turn)
	for way: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]:
		step.call(40, way * 6.0)
	assert_true(seen.turn < 10.0, "nor as its master runs to and fro (%.1f)" % seen.turn)
	step.call(120, Vector3.ZERO)
	var prey := Node3D.new()
	add_child(prey)
	for far: float in [1.2, 4.0, 9.0]:
		var fox := foxes[0]
		# Right behind its master.
		var out := fox.global_position - master.global_position
		prey.global_position = master.global_position - out.normalized() * far
		var flight := ceili(fox.pounce(prey) * 60.0)
		step.call(flight, Vector3.ZERO)
		assert_true(not fox.is_pouncing() and fox.global_position.distance_to(prey.global_position) < 1.1,
				"it leaps round its master at prey %.1f m behind it" % far)
		assert_true(fox.is_vanishing(), "burns away with the bite")
		fox.rested = false
		step.call(60, Vector3.ZERO)
		assert_true(fox.is_away() and not fox._body.visible, "and is gone while it rests")
		fox.rested = true
		step.call(30, Vector3.ZERO)
		assert_true(not fox.is_away() and fox._body.visible and fox._eaten == 0.0 and fox.global_position.distance_to(master.global_position) < 3.0,
				"rested, it takes shape on its rounds again")
		step.call(100, Vector3.ZERO)
	# Called while it is gone, it takes shape on the side of its prey and leaps from there.
	var first := foxes[0]
	first.rested = false
	first.pounce(prey)
	step.call(60, Vector3.ZERO)
	assert_true(first.is_away() and not first.is_pouncing(), "gone once more")
	var left := ceili(first.pounce(prey) * 60.0)
	assert_true(first.is_pouncing() and first._body.visible and first.global_position.distance_to(prey.global_position) < 9.0, "it leaps out of the fire")
	step.call(left, Vector3.ZERO)
	assert_true(first.global_position.distance_to(prey.global_position) < 1.1, "at its prey")
	assert_true(seen.near > 1.0, "no fox ever runs through its master (%.2f m at the nearest)" % seen.near)
	for node: Node in foxes + [prey, master]:
		node.free()


## The tail of a fox has a weight: it trails behind a turn and comes round softly, does not flap with the steps, and goes
## through neither ground nor commander.
func test_fox_tail() -> void:
	var tail := FoxTail.new()
	var root := Transform3D(Basis.IDENTITY, PassiveShapes.FOX_RUMP)
	var far := Vector3(50.0, 0.0, 0.0)
	var run := func(count: int, body: Transform3D, master := far, delta := 1.0 / 60.0) -> void:
		for i in count:
			tail.follow(body, root, 0.0, master, delta)
	var still := Transform3D.IDENTITY
	run.call(180, still)
	assert_true(tail.tip().z > 1.0 and tail.tip().y > 0.4 and absf(tail.tip().x) < 0.35, "the tail hangs out behind the fox (%s)" % tail.tip())
	# A quarter turn as sharp as a fox makes it.
	var fastest := 0.0
	var side := func() -> float: return rad_to_deg(atan2(tail.tip().x, tail.tip().z))
	for i in 11:
		run.call(1, Transform3D(Basis(Vector3.UP, PI * 0.5 * (i + 1) / 11.0), Vector3.ZERO))
	var behind := 90.0 - float(side.call())
	assert_true(behind > 35.0, "as the fox turns the tip is left behind (%.0f degrees)" % behind)
	var turned := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	var past := 0.0
	var took := 0
	for i in 120:
		var was: float = side.call()
		run.call(1, turned)
		fastest = maxf(fastest, absf(float(side.call()) - was) * 60.0)
		past = maxf(past, float(side.call()) - 90.0)
		if took == 0 and float(side.call()) > 80.0:
			took = i
	assert_true(took > 8 and fastest < 420.0, "and comes round softly (%.2f s, %.0f degrees a second)" % [took / 60.0, fastest])
	assert_true(past < 25.0, "with little swing left over (%.0f degrees)" % past)
	assert_true(tail.tip().x > 1.0 and absf(tail.tip().z) < 0.4, "to settle behind the fox again (%s)" % tail.tip())
	var length := 0.0
	for link in FoxTail.LINKS:
		length += tail.bones[link].distance_to(tail.bones[link + 1])
	assert_true(absf(length - PassiveShapes.FOX_TAIL) < 0.02, "it is as long as ever (%.2f)" % length)
	# The body bobs and rocks five times a second at a trot.
	tail.heave = 0.0
	tail.hang_anew()
	var high := Vector2(INF, -INF)
	for i in 210:
		var beat := sin(TAU * 4.8 * i / 60.0)
		run.call(1, Transform3D(Basis(Vector3.RIGHT, 0.08 * beat), Vector3(0.0, 0.034 * beat, 0.0)))
		if i > 120:
			high = Vector2(minf(high.x, tail.tip().y), maxf(high.y, tail.tip().y))
	assert_true(high.y - high.x < 0.14, "the steps do not make it flap (%.2f m up and down)" % (high.y - high.x))
	var tipped := Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0.0, 0.1, 0.0))
	run.call(40, tipped)
	var low := INF
	var near := INF
	for i in range(1, tail.bones.size()):
		low = minf(low, (tipped * tail.bones[i]).y)
	assert_true(low >= FoxTail.THICK - 0.001, "it lies on the ground, not under it (%.2f)" % low)
	run.call(60, still, Vector3(0.0, 0.0, 1.2))
	for i in tail.bones.size():
		near = minf(near, Vector2(tail.bones[i].x, tail.bones[i].z - 1.2).length())
	assert_true(near > FoxTail.KEEP_OFF - 0.02, "and against the commander, not through it (%.2f)" % near)
	run.call(90, still, far, 0.2)
	assert_true(tail.tip().is_finite() and tail.tip().z > 0.8, "a slow machine does not throw it about")


func test_guard_breaker() -> void:
	print("\n[GROUP 6] Guard Breaker")
	var commander := _new_commander()
	var knight := _unit("res://entities/enemy/knight.tscn", Vector3(0, 0, 4))
	var behind := _new_enemy(Vector3(0, 0, 8))
	await _frames(2)
	var edge := _card(commander, &"fourth_edge") as FourthEdgePassive
	for step in [1, 2]:
		edge.on_swing_started(_swing(-1.0))
		edge.on_swing_struck(step, Vector3.BACK)
	assert_true(_bolts().is_empty(), "two swings send nothing")
	edge.on_swing_started(_swing(-1.0))
	edge.on_swing_struck(3, Vector3.BACK)
	assert_true(_bolts().size() == 1 and is_equal_approx(_bolts()[0].radius, 3.0), "the third, hit or miss, sends one crescent 6 m across")
	knight._invuln_timer = 5.0
	knight.grant_ward()
	await _frames(40)
	assert_true(not knight.is_invulnerable() and not knight.has_ward and knight.health.hp < 1000, "it ends the invulnerable spell and the ward, and hurts")
	assert_true(behind.health.hp < 1000, "it goes on through")
	assert_true(behind._nudge_offset.is_equal_approx(Vector3.BACK * 0.5), "and pushes 0.5 m on along its way")
	knight.hold_effect_ward(1.0)
	knight.grant_ward()
	assert_true(not knight.is_effect_warded() and not knight.has_ward, "nothing wards it again for a while")

	knight._invuln_timer = 5.0
	edge.on_swing_started(_swing(-1.0))
	knight.take_damage(DamageInfo.outgoing(10.0, 1.0, Enums.DamageType.PHYSICAL, commander))
	edge.on_swing_struck(1, Vector3.BACK)
	assert_true(edge.primed and _bolts().is_empty(), "a swing that meets an invulnerable unit primes the next one")
	edge.on_swing_started(_swing(-1.0))
	edge.on_swing_struck(2, Vector3.BACK)
	assert_true(_bolts().size() == 1 and not edge.primed, "which sends the crescent at once")
	await _clear(_bolts())

	var armour := _unit("res://levels/cave/enemies/units/haunted_armour.tscn", Vector3(5, 0, 0))
	await _frames(2)
	armour.look_at(commander.global_position, Vector3.UP, true)
	var plain := edge.sword_hit_info(100.0, Vector3.RIGHT)
	var cutting := edge.sword_hit_info(100.0, Vector3.RIGHT)
	cutting.guard_break = 4.0
	var held := armour.take_damage(plain)
	assert_true(armour.take_damage(cutting) > held * 3, "a raised shield does not soften it")
	await _clear([commander, knight, behind, armour])


func test_guard_breaker_cut_swing() -> void:
	print("\n[GROUP 6b] Guard Breaker on a swing cut by a dodge")
	var ground := _new_floor()
	var commander := _new_commander()
	await _frames(2)
	var edge := _card(commander, &"fourth_edge") as FourthEdgePassive
	edge.count = 2
	assert_true(await _play_swing(commander, 1, true) == 0, "a swing cut in its windup sends no crescent")
	assert_true(await _play_swing(commander, 1) == 1, "the next one that lands sends it")
	await _clear([commander, ground])


func test_frost_circle() -> void:
	print("\n[GROUP 7] Frost Circle")
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(0, 0, 2))
	await _frames(2)
	var frost := _card(commander, &"frost_edge") as FrostEdgePassive
	frost.set_physics_process(false)
	frost.on_sword_hit(1, Vector3.FORWARD, [grunt])
	assert_true(frost.layers_of(grunt) == 1 and grunt.frozen_timer <= 0.0, "one hit chills")
	frost.on_sword_hit(2, Vector3.FORWARD, [grunt])
	assert_true(grunt.frozen_timer > 0.0 and is_equal_approx(grunt.wound_pct, 0.3), "the second freezes, and the frozen take 30% more")
	frost.on_sword_hit(3, Vector3.FORWARD, [grunt])
	assert_true(frost.layers_of(grunt) == 0, "no layer while the card rests on it")

	assert_true(frost.shards == 3, "three shards turn round the commander")
	frost.guard()
	assert_true(frost.shards == 3, "a unit that only stands near costs none")
	var rider := _unit("res://entities/enemy/rider.tscn", Vector3(0, 0, 6))
	await _frames(2)
	rider.start_skill(&"charge")
	rider.set(&"_phase", 1)
	assert_true(rider.is_lunging(), "a rider in its charge lunges")
	frost.guard()
	assert_true(frost.shards == 3 and rider.is_lunging(), "out of reach it is left alone")
	rider.global_position = Vector3(0, 0, 3)
	frost.guard()
	assert_true(frost.shards == 2 and not rider.is_lunging() and rider.frozen_timer > 0.0, "within reach a shard freezes it and the charge is lost")
	var bomber := _unit("res://entities/enemy/suicide_squad.tscn", Vector3(2, 0, 0))
	await _frames(2)
	bomber._light_fuse()
	frost.guard()
	assert_true(not bomber.is_fuse_lit() and frost.shards == 1, "a lit fuse goes out")
	frost._physics_process(4.1)
	assert_true(frost.shards == 2, "a shard grows back after its time")
	await _clear([commander, grunt, rider, bomber])


## The young slimes on the field.
func _born() -> Array:
	return get_children().filter(func(node: Node) -> bool: return node is SkillEnemy and (node as SkillEnemy).skill == &"born")


func test_cleansing_fire() -> void:
	print("\n[GROUP 8] Cleansing Fire")
	var commander := _new_commander()
	var close := _new_enemy(Vector3(1, 0, 3))
	var far := _new_enemy(Vector3(0, 0, 9))
	var undead := _unit("res://entities/enemy/undead.tscn", Vector3(0, 0, 3))
	await _frames(2)
	var fire := _card(commander, &"corpse_blast") as CorpseBlastPassive
	fire.set_physics_process(false)
	undead.take_damage(DamageInfo.outgoing(5000.0, 1.0, Enums.DamageType.PHYSICAL, commander))
	assert_true(undead.is_dead and not undead.is_reviving, "an undead killed by the commander does not rise again")
	assert_true(close.health.hp == 1000, "the body draws in first")
	fire._physics_process(0.4)
	assert_true(close.health.hp < 1000 and far.health.hp == 1000, "then it blasts who stands near")
	var cap := fire.sword_hit_info(fire.value(&"cap_damage"), Vector3.FORWARD)
	assert_true(1000 - close.health.hp <= ceili(cap.raw * cap.dealt_mult * 2.0) + 1, "twice the cap at most for a unit with a trick in death")
	var second := _unit("res://entities/enemy/undead.tscn", Vector3(0, 0, 12))
	await _frames(2)
	second.take_damage(DamageInfo.new(5000, Enums.DamageType.PHYSICAL))
	assert_true(second.is_reviving, "one a tower kills still rises")
	var captain := _unit("res://entities/enemy/captain.tscn", Vector3(-8, 0, 3))
	await _frames(2)
	captain.take_damage(DamageInfo.outgoing(5000.0, 1.0, Enums.DamageType.PHYSICAL, commander))
	assert_true(captain.is_dead and not captain.blast_pending, "a captain's bomb does not go off")
	var slime := _unit("res://levels/cave/enemies/units/slime.tscn", Vector3(8, 0, 3))
	await _frames(2)
	slime.take_damage(DamageInfo.outgoing(5000.0, 1.0, Enums.DamageType.PHYSICAL, commander))
	await _frames(3)
	assert_true(_born().is_empty(), "a slime does not split")
	var wild := _unit("res://levels/cave/enemies/units/slime.tscn", Vector3(-8, 0, -6))
	await _frames(2)
	wild.take_damage(DamageInfo.new(5000, Enums.DamageType.PHYSICAL))
	await _frames(3)
	assert_true(_born().size() == 2, "one a tower kills does")
	await _clear(_born())
	await _clear([wild])
	await _clear([commander, close, far, undead, second, captain, slime])


func test_spell_snatcher() -> void:
	print("\n[GROUP 9] Spell Snatcher")
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(3, 0, 3))
	await _frames(2)
	var spell := _card(commander, &"spell_echo") as SpellEchoPassive
	spell.set_physics_process(false)
	assert_true(spell.blade_count() == 3, "three blades hang behind the commander")
	spell.on_sword_hit(1, Vector3.FORWARD, [grunt])
	assert_true(spell.blades == [false, true, true] and _bolts().size() == 1, "a swing that hits sends the small one")
	var small := _bolts()[0].info.raw
	spell.on_sword_hit(2, Vector3.FORWARD, [grunt])
	spell.on_sword_hit(3, Vector3.FORWARD, [grunt])
	assert_true(spell.blade_count() == 0 and _bolts().size() == 3, "then the middle one and the big one, none kept back")
	assert_true(_bolts()[2].info.raw > small * 2.0, "the big one hits hardest")
	spell.on_sword_hit(4, Vector3.FORWARD, [grunt])
	assert_true(_bolts().size() == 3, "with none left a swing sends nothing")
	spell._physics_process(4.1)
	assert_true(spell.blade_count() == 1, "one grows back after its time")
	spell.on_skill_cast(&"whirlwind", Vector3.ZERO)
	assert_true(spell.blade_count() == 3, "a skill cast brings all back")
	await _frames(40)
	assert_true(grunt.health.hp < 1000, "the blades hit")

	spell.snatch()
	assert_true(spell.blade_count() == 3, "nobody casts: the blades stay")
	var mage := _unit("res://levels/cave/enemies/units/frost_mage.tscn", Vector3(0, 0, 8))
	await _frames(2)
	mage.start_skill(&"spell")
	assert_true(mage.is_channeling(), "a frost mage calls its ice")
	spell.snatch()
	var sent := _bolts()
	assert_true(spell.blade_count() == 0 and sent.size() == 3 and sent.all(func(bolt: PassiveBolt) -> bool: return bolt.target == mage),
			"every blade there is flies at it by itself")
	await _frames(45)
	assert_true(not mage.is_channeling() and mage.skill == &"" and mage.skill_cooldown > 0.0, "its spell is cut and has to wait again")
	var stands := _unit("res://entities/enemy/demon/portal_warden.tscn", Vector3(0, 0, -8))
	await _frames(2)
	stands.call(&"start_cast")
	assert_true(stands.is_channeling(), "a warden channels")
	stands.interrupt_channel()
	assert_true(not stands.is_channeling(), "its channel can be cut")
	await _clear([commander, grunt, mage, stands])


func test_riposte() -> void:
	print("\n[GROUP 10] Riposte")
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(0, 0, 2))
	await _frames(2)
	var parry := _card(commander, &"perfect_rhythm") as PerfectRhythmPassive
	parry.set_physics_process(false)
	var block: StatBlock = commander.stat_block
	var base := block.get_mul_total(&"basic_attack_damage")
	assert_true(parry.is_perfect(_swing(0.34)) and not parry.is_perfect(_swing(0.36)), "the rhythm window is 0.35 s")
	assert_true(not parry.is_perfect(_swing(-1.0)) and not parry.is_perfect(_swing(0.05, true)), "no first or rushed swing is on time")
	parry.on_swing_started(_swing(0.1, false, 0.2))
	assert_true(is_equal_approx(block.get_mul_total(&"basic_attack_damage"), base + 0.8), "a swing on time deals 80% more")
	parry._physics_process(0.3)
	assert_true(is_equal_approx(block.get_mul_total(&"basic_attack_damage"), base), "for that swing only")
	parry._physics_process(0.2)
	assert_true(not parry.on_blow(_blow(grunt)), "a blow long after the swing began lands")
	var heard: Array[StringName] = []
	var on_sound := func(id: StringName, _at: Vector3, _priority: int) -> void: heard.append(id)
	EventBus.sfx_requested.connect(on_sound)
	parry.on_swing_started(_swing(-1.0))
	assert_true(parry.on_blow(_blow(grunt)), "one right after it began is parried")
	EventBus.sfx_requested.disconnect(on_sound)
	assert_true(grunt.health.hp < 1000 and grunt.is_poise_broken(), "its dealer is hurt and broken")
	assert_true(heard.has(&"parry_clash") and AudioManager.library.entries.any(func(entry: SfxEntry) -> bool: return entry.id == &"parry_clash" and entry.stream != null), "steel rings on steel")
	var feel: BossFeelPlayer = commander.passive_runner.fx._parry_feel
	assert_true(feel._stop_in >= 0.0 and is_equal_approx(feel._stop_for, 0.1), "and the game holds still 0.1 s")
	var after := grunt.health.hp
	parry.on_swing_started(_swing(-1.0))
	assert_true(not parry.on_blow(_blow(grunt)) and grunt.health.hp == after, "then it rests")
	assert_true(commander.has_iframe() and is_equal_approx(commander._iframe_left, 0.2), "and nothing hurts the commander for 0.2 s")
	commander._iframe_left = 0.0
	parry._physics_process(2.1)
	parry.on_dodged(_blow(grunt))
	assert_true(grunt.health.hp < after, "a dodge through a blow answers too")
	parry._physics_process(2.1)
	parry.on_swing_started(_swing(-1.0))
	grunt.global_position = Vector3(0, 0, 10)
	assert_true(not parry.on_blow(_blow(grunt, true)) and not parry.on_blow(_blow(grunt)), "a blow from afar cannot be parried")
	grunt.global_position = Vector3(0, 0, 2)
	var thrown := _blow(grunt)
	thrown.is_ranged = true
	assert_true(not parry.on_blow(thrown), "nor anything shot or thrown, however near who sent it stands")
	after = grunt.health.hp
	parry.on_dodged(thrown)
	assert_true(grunt.health.hp == after, "and dodging it answers nothing")
	assert_true(parry.on_blow(_blow(grunt, true)), "a swing from close by can")
	await _clear([commander, grunt])


## What units really send at the commander, through their own code.
func test_riposte_against_shots() -> void:
	print("\n[GROUP 10c] Riposte against shots")
	var commander := _new_commander()
	var archer := _unit("res://entities/enemy/archer.tscn", Vector3(0, 0, 2))
	var caller := _unit("res://entities/enemy/demon/meteor_caller.tscn", Vector3(2, 0, 0))
	await _frames(2)
	var parry := _card(commander, &"perfect_rhythm") as PerfectRhythmPassive
	parry.set_physics_process(false)
	var full: int = commander.health.hp
	parry.on_swing_started(_swing(-1.0))
	var arrow: Projectile = (load("res://entities/projectile/enemy_projectile.tscn") as PackedScene).instantiate()
	add_child(arrow)
	arrow.source = archer
	arrow.damage = 5
	arrow._apply_hit(commander)
	assert_true(parry.parry_count == 0 and commander.health.hp < full, "an arrow lands")
	full = commander.health.hp
	SkillEnemy.hurt_commander(commander, 5, Enums.DamageType.PHYSICAL, archer, 0.0, Vector3.FORWARD)
	assert_true(parry.parry_count == 0 and commander.health.hp < full, "so does the skill of a unit that shoots")
	full = commander.health.hp
	var strike := DemonStrike.new(caller, 5)
	strike.is_ranged = true
	strike.land(get_tree(), commander.global_position, 1.0)
	assert_true(parry.parry_count == 0 and commander.health.hp < full, "and a meteor")
	await _clear([commander, archer, caller, arrow])


## What a blow brings besides its damage stays away with it, through the units' own code.
func test_parried_blow_brings_nothing() -> void:
	print("\n[GROUP 10d] What a parried blow brings")
	var commander := _new_commander()
	var spider := _unit("res://levels/cave/enemies/units/spider.tscn", Vector3(0, 0, 1)) as SkillEnemy
	var bulwark := _unit("res://entities/enemy/bulwark.tscn", Vector3(0, 0, 3)) as Bulwark
	await _frames(2)
	var parry := _card(commander, &"perfect_rhythm") as PerfectRhythmPassive
	parry.set_physics_process(false)
	assert_true(spider.strike_hero(spider.global_position, 3.0, 1.0, 0.0), "with no swing a bite lands")
	parry.on_swing_started(_swing(-1.0))
	assert_true(not spider.strike_hero(spider.global_position, 3.0, 1.0, 0.0) and parry.parry_count == 1, "a parried one is a miss, so it slows nobody")
	parry._physics_process(2.1)
	commander._iframe_left = 0.0
	parry.on_swing_started(_swing(-1.0))
	assert_true(not SkillEnemy.hurt_commander(commander, 5, Enums.DamageType.PHYSICAL, spider, 0.0, Vector3.FORWARD) and parry.parry_count == 2,
			"the same for a cone or a strip")
	parry._physics_process(2.1)
	commander._iframe_left = 0.0
	parry.on_swing_started(_swing(-1.0))
	assert_true(not bulwark._apply_combo_hit(commander, 5, 0.0) and parry.parry_count == 3, "and for the Bulwark's swings")

	parry._physics_process(2.1)
	commander._iframe_left = 0.0
	parry.on_swing_started(_swing(-1.0))
	bulwark.data = bulwark.data.duplicate()
	(bulwark.data as BossData).stomp_stun_duration = 1.5
	bulwark.execute_stomp(4.0, 0.1, 1.0, Vector3.ZERO)
	assert_true(parry.parry_count == 4 and commander.status.strength(StatusComponent.STUN) <= 0.0, "a parried stomp stuns nobody")
	commander._iframe_left = 0.0
	bulwark.execute_stomp(4.0, 0.1, 1.0, Vector3.ZERO)
	assert_true(commander.status.strength(StatusComponent.STUN) > 0.0, "one that lands does")
	commander.status.remove(StatusComponent.STUN)
	var priest := _unit("res://levels/cave/enemies/units/cave_priest.tscn", Vector3(0, 0, 3))
	var centipede := _unit("res://entities/enemy/skeletal_centipede.tscn", Vector3(0, 0, -4)) as SkeletalCentipede
	await _frames(2)
	for slows: Callable in [_tide_of.bind(priest), _tail_of.bind(centipede)]:
		parry._physics_process(2.1)
		commander._iframe_left = 0.0
		parry.on_swing_started(_swing(-1.0))
		var parried := parry.parry_count
		slows.call()
		assert_true(parry.parry_count == parried + 1 and commander.status.strength(StatusComponent.SLOW) <= 0.0, "a parried tide or tail slows nobody")
		commander._iframe_left = 0.0
		slows.call()
		assert_true(commander.status.strength(StatusComponent.SLOW) > 0.0, "one that lands does")
		commander.status.remove(StatusComponent.SLOW)
	await _clear([bulwark, priest, centipede])

	var parried_before := parry.parry_count
	var jailer := _unit("res://levels/cave/enemies/units/cave_jailer.tscn", Vector3(0, 0, 4))
	await _frames(2)
	parry._physics_process(2.1)
	commander._iframe_left = 0.0
	parry.on_swing_started(_swing(-1.0))
	jailer.set(&"_aim", Vector3.FORWARD)
	jailer.call(&"_hook")
	assert_true(parry.parry_count == parried_before and bool(jailer.get(&"_caught")), "the Jailer's chain is thrown: it cannot be parried and drags")
	assert_true(jailer.get(&"_thrown") == false, "its other blows are struck by hand")
	parry._physics_process(2.1)
	commander._iframe_left = 0.0
	parry.on_swing_started(_swing(-1.0))
	jailer.call(&"_strike_hero", jailer.global_position, 6.0, 1.0, 0.0)
	assert_true(parry.parry_count == parried_before + 1 and bool(jailer.get(&"was_parried")), "those are parried, and it knows")
	await _clear([commander, spider, jailer])


## The priest's half of ice, turned on the commander.
func _tide_of(priest: Node3D) -> void:
	priest.set(&"_aim", (-priest.global_position).normalized().rotated(Vector3.UP, PI * 0.5))
	priest.call(&"_land_half", 0)


func _tail_of(centipede: SkeletalCentipede) -> void:
	var tip := SphereShape3D.new()
	tip.radius = 1.5
	var hit: Array[Node3D] = []
	centipede._hit_with_tail(tip, Transform3D(Basis.IDENTITY, Vector3.UP), 5, 0.0, hit)


## Down or in the fortress quarter the commander fights nobody, so no card does it for him.
func test_commander_out_of_the_fight() -> void:
	print("\n[GROUP 17] The commander is down or in the quarter")
	var commander := _new_commander()
	var mage := _unit("res://levels/cave/enemies/units/frost_mage.tscn", Vector3(0, 0, 4))
	var bomber := _unit("res://entities/enemy/suicide_squad.tscn", Vector3(2, 0, 0))
	await _frames(2)
	var fox := _card(commander, &"kill_streak") as KillStreakPassive
	var spell := _card(commander, &"spell_echo") as SpellEchoPassive
	var frost := _card(commander, &"frost_edge") as FrostEdgePassive
	var harvest := _card(commander, &"soul_harvest") as SoulHarvestPassive
	for effect: PassiveEffect in [fox, spell, frost, harvest]:
		effect.set_physics_process(false)
	mage.start_skill(&"spell")
	bomber._light_fuse()
	for out: String in ["down", "in the quarter"]:
		commander.is_dead = out == "down"
		commander.town_state.in_town = out != "down"
		harvest.souls = int(harvest.value(&"souls"))
		assert_true(fox.pick_prey() == null, "%s: the fox hunts nobody" % out)
		spell.snatch()
		assert_true(spell.blade_count() == 3 and spell.nearest_enemy() == null, "%s: the blades stay" % out)
		frost.guard()
		assert_true(frost.shards == 3 and bomber.is_fuse_lit(), "%s: no shard flies" % out)
		harvest.seal()
		assert_true(not harvest.release() and harvest.souls > 0 and not mage.is_heal_sealed(), "%s: the souls wait and seal nobody" % out)
		fox._hunts.assign([{"fox": fox._foxes[0], "prey": mage, "left": 0.01}])
		fox._physics_process(0.02)
		assert_true(mage.health.hp == 1000, "%s: a bite under way does not land" % out)
	commander.is_dead = false
	commander.town_state.in_town = false
	assert_true(fox.pick_prey() != null, "back in the fight the fox hunts again")
	frost._physics_process(0.01)
	assert_true(frost.shards == 2, "and a shard puts the fuse out")
	spell.snatch()
	assert_true(spell.blade_count() == 0, "and the blades fly")
	await _clear(_bolts())
	await _clear([commander, mage, bomber])


func test_guard_breaker_on_a_covered_whelp() -> void:
	print("\n[GROUP 18] Guard Breaker on a covered Dragon Whelp")
	var commander := _new_commander()
	var whelp := _unit("res://entities/enemy/demon/boss/brood_queen/dragon_whelp.tscn", Vector3(0, 0, 4)) as DragonWhelp
	await _frames(2)
	var edge := _card(commander, &"fourth_edge") as FourthEdgePassive
	var told := [0]
	whelp.cover_over.connect(func() -> void: told[0] += 1)
	whelp.guard(5.0)
	whelp.take_damage(edge.sword_hit_info(100.0, Vector3.BACK))
	assert_true(whelp.health.hp == 1000, "covered, a plain hit does nothing")
	var cutting := edge.sword_hit_info(100.0, Vector3.BACK)
	cutting.guard_break = 4.0
	whelp.take_damage(cutting)
	assert_true(whelp.guard_left <= 0.0 and not whelp.is_invulnerable() and told[0] == 1, "the wave ends its mother's cover")
	assert_true(whelp.health.hp < 1000, "and hurts it")
	await _clear([commander, whelp])


func test_riposte_on_commander() -> void:
	print("\n[GROUP 10b] Riposte through the commander's own damage")
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(0, 0, 2))
	await _frames(2)
	var parry := _card(commander, &"perfect_rhythm") as PerfectRhythmPassive
	parry.set_physics_process(false)
	var full: int = commander.health.hp
	commander.take_damage(_blow(grunt))
	assert_true(commander.health.hp < full, "with no swing the blow hurts")
	full = commander.health.hp
	parry.on_swing_started(_swing(-1.0))
	commander.take_damage(_blow(grunt))
	assert_true(commander.health.hp == full and parry.parry_count == 1, "a parried blow takes no HP")
	commander.take_damage(_blow(grunt))
	assert_true(commander.health.hp == full, "nor does the next one within 0.2 s")
	commander._iframe_left = 0.0
	commander.take_damage(_blow(grunt))
	assert_true(commander.health.hp < full, "after that they hurt again")
	await _clear([commander, grunt])


func test_soul_snatcher() -> void:
	print("\n[GROUP 11] Soul Snatcher")
	var commander := _new_commander()
	var harvest := _card(commander, &"soul_harvest") as SoulHarvestPassive
	harvest.set_physics_process(false)
	commander.skill_runner.set_skill_slot(&"whirlwind", 0, 1)
	commander.skill_runner._cooldowns[&"whirlwind"] = 5.0
	harvest.on_enemy_killed(Vector3(3, 0, 0))
	assert_true(harvest.souls == 1 and is_equal_approx(commander.skill_runner.get_cooldown_left(0), 4.25), "a kill gives a soul and cuts 0.75 s")
	harvest.on_enemy_killed(Vector3(3, 0, 0))
	assert_true(is_equal_approx(commander.skill_runner.get_cooldown_left(0), 4.0), "never below 4 s")
	harvest.on_enemy_killed(Vector3(3, 0, 0))
	harvest._physics_process(0.3)
	assert_true(harvest.souls == 3 and _bolts().is_empty(), "with nobody near the souls wait")
	var hurt := _new_enemy(Vector3(0, 0, 5))
	await _frames(2)
	hurt.health.hp = 500
	harvest._physics_process(0.3)
	assert_true(harvest.souls == 0 and _bolts().size() == 3, "three souls fly at an enemy that comes near")
	await _frames(40)
	assert_true(hurt.health.hp < 500, "they hurt it")

	var before := hurt.health.hp
	harvest._physics_process(0.3)
	assert_true(hurt.is_heal_sealed(), "an enemy within reach is sealed")
	hurt.health.heal(100)
	assert_true(hurt.health.hp == before and harvest.souls == 1, "a heal does nothing and gives a soul")
	hurt.health.heal(100)
	assert_true(harvest.souls == 1, "only one in a while")
	var trader := _unit("res://entities/enemy/demon/life_trader.tscn", Vector3(2, 0, 5))
	await _frames(2)
	harvest._physics_process(0.3)
	var most := hurt.health.max_hp
	trader.take_damage(DamageInfo.outgoing(5000.0, 1.0, Enums.DamageType.PHYSICAL, commander))
	assert_true(trader.is_dead and hurt.health.max_hp == most, "a life trader dying in there hands nothing on")

	harvest.souls = 0
	hurt.is_elite = true
	for i in 4:
		harvest.on_sword_hit(1, Vector3.FORWARD, [hurt])
	assert_true(harvest.souls == 1, "four hits on an elite give one")
	await _clear([commander, hurt, trader])


func test_spirit_swords() -> void:
	print("\n[GROUP 12] Spirit Swords")
	var commander := _new_commander()
	var brute := _unit("res://entities/enemy/brute.tscn", Vector3(0, 0, 2))
	var other := _new_enemy(Vector3(2, 0, 2))
	await _frames(2)
	var spirit := _card(commander, &"spirit_charge") as SpiritChargePassive
	spirit.set_physics_process(false)
	spirit.on_sword_hit(1, Vector3.FORWARD, [brute])
	spirit.on_sword_hit(2, Vector3.FORWARD, [brute])
	assert_true(spirit.swords_in(brute) == 2 and brute.health.hp == 1000, "two swords stick and wait")
	spirit.on_sword_hit(3, Vector3.FORWARD, [brute])
	var lost := 1000 - brute.health.hp
	var plain := spirit.sword_hit_info(160.0, Vector3.FORWARD)
	assert_true(absi(lost - roundi(plain.raw * plain.dealt_mult + 60.0)) <= 1, "the third bursts them: 160% and 6% of its max HP")
	assert_true(brute.is_poise_broken() and spirit.swords_in(brute) == 0, "and breaks its poise")
	assert_true(other.health.hp == 1000, "nobody else is hurt")
	spirit.on_sword_hit(1, Vector3.FORWARD, [other])
	spirit.on_hit_landed(other, _skill_info(commander, Enums.DamageType.MAGIC))
	assert_true(spirit.swords_in(other) == 0 and other.health.hp < 1000 and 1000 - other.health.hp < lost, "a skill hit bursts what is there, for its part")
	spirit.on_sword_hit(1, Vector3.FORWARD, [other])
	spirit._physics_process(8.1)
	assert_true(spirit.swords_in(other) == 0, "left alone they fall away")
	await _clear([commander, brute, other])


func test_resonance() -> void:
	print("\n[GROUP 13] Elemental Resonance")
	var commander := _new_commander()
	var target := _new_enemy(Vector3(0, 0, 3))
	var close := _new_enemy(Vector3(2, 0, 3))
	await _frames(2)
	var resonance := _card(commander, &"elemental_resonance") as ElementalResonancePassive
	resonance.set_physics_process(false)
	for i in 3:
		resonance.on_sword_hit(1, Vector3.FORWARD, [target])
	assert_true(not resonance.is_active() and close.health.hp == 1000, "three hits alone fill only one orb")
	resonance.on_skill_cast(&"whirlwind", Vector3.ZERO)
	assert_true(resonance.is_active(), "with a skill cast it resonates")
	resonance.on_sword_hit(1, Vector3.FORWARD, [target])
	assert_true(target.health.hp < 1000 and close.health.hp < 1000, "each swing bursts round what it hits")
	var once := target.health.hp
	resonance.on_swing_struck(1, Vector3.BACK)
	assert_true(target.health.hp == once, "a swing that hit bursts once")
	resonance.on_swing_started(_swing(-1.0))
	resonance.on_swing_struck(1, Vector3.BACK)
	assert_true(target.health.hp < once, "one that hits nobody bursts at the end of its reach")
	var edge := _new_enemy(Vector3(0, 0, 6.2))
	await _frames(2)
	resonance.burst_at(Vector3(0, 0, 2), Vector3.BACK)
	assert_true(edge.health.hp < 1000, "the burst reaches 4.55 m")
	edge.queue_free()
	resonance._physics_process(6.1)
	assert_true(not resonance.is_active(), "it ends after 6 s")
	once = target.health.hp
	resonance.on_swing_started(_swing(-1.0))
	resonance.on_swing_struck(1, Vector3.BACK)
	assert_true(target.health.hp == once, "without the resonance a miss does nothing")
	for i in 3:
		resonance.on_sword_hit(1, Vector3.FORWARD, [target])
	resonance.on_skill_cast(&"whirlwind", Vector3.ZERO)
	assert_true(not resonance.is_active(), "nothing fills while it rests")
	await _clear([commander, target, close])


func test_resonance_echo() -> void:
	print("\n[GROUP 13c] Elemental Resonance: the enemies it catches burst too")
	var commander := _new_commander()
	var first := _new_enemy(Vector3(0, 0, 3))
	var second := _new_enemy(Vector3(3.5, 0, 3))
	var third := _new_enemy(Vector3(7.0, 0, 3))
	await _frames(2)
	var resonance := _card(commander, &"elemental_resonance") as ElementalResonancePassive
	resonance.set_physics_process(false)
	resonance.burst_at(first.global_position, Vector3.BACK)
	var once := 1000 - first.health.hp
	assert_true(once > 0 and second.health.hp == 1000 - once and third.health.hp == 1000, "the burst itself reaches two of the three")
	resonance._physics_process(0.2)
	assert_true(third.health.hp == 1000 - once, "each of them bursts once more where it stands, which reaches the third")
	assert_true(first.health.hp == 1000 - once and second.health.hp == 1000 - once, "and hurts nobody the swing has already hurt")
	resonance._physics_process(0.2)
	resonance._physics_process(0.2)
	assert_true(resonance._echoes.is_empty() and [first, second, third].all(func(foe: Enemy) -> bool: return foe.health.hp == 1000 - once),
			"one swing hurts each of them once, however far it spreads")
	resonance.burst_at(first.global_position, Vector3.BACK)
	assert_true(resonance._echoes.is_empty() and first.health.hp == 1000 - once * 2, "the next swing hurts again; within 3 s nobody bursts again")
	resonance._physics_process(3.1)
	resonance.burst_at(first.global_position, Vector3.BACK)
	assert_true(resonance._echoes.size() == 2, "after that they do")
	await _clear([commander, first, second, third])


func test_resonance_debuffs() -> void:
	print("\n[GROUP 13b] Elemental Resonance against ill effects")
	var commander := _new_commander()
	var leech := _unit("res://entities/enemy/demon/mana_leech.tscn", Vector3(0, 0, 3))
	await _frames(2)
	SkillEnemy.slow_commander(commander, 0.3, 1.0)
	assert_true(commander.status.has(StatusComponent.SLOW), "without the card a slow takes hold")
	var resonance := _card(commander, &"elemental_resonance") as ElementalResonancePassive
	resonance.set_physics_process(false)
	assert_true(commander.resists_debuff(leech) and resonance.is_active(), "an ill effect is kept off and starts the resonance")
	assert_true(not commander.status.has(StatusComponent.SLOW), "a slow already there goes")
	assert_true(leech.health.hp < 1000, "it bursts back at who did it")
	assert_true(not commander.apply_stun(1.0) and not commander.is_stunned, "no stun takes hold")
	SkillEnemy.slow_commander(commander, 0.3, 1.0)
	assert_true(not commander.status.has(StatusComponent.SLOW) and not commander.apply_slow_status(), "nor a slow")
	for i in 30:
		resonance._physics_process(0.6)
		commander.resists_debuff(leech)
		if not resonance.is_active():
			break
	assert_true(not resonance.is_active(), "blocked effects cannot keep it up for ever")
	assert_true(not commander.resists_debuff(leech), "while it rests they take hold")
	await _clear([commander, leech])


func test_no_healing() -> void:
	print("\n[GROUP 14] One slot, and no passive skill heals")
	assert_true(GameConfig.skill_slots_passive == 1, "there is one passive slot")
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(0, 0, 2))
	await _frames(2)
	commander.health.hp = 40
	for id in IDS:
		var effect := _card(commander, id)
		for i in 4:
			effect.on_swing_started(_swing(0.1))
			effect.on_sword_hit(1, Vector3.FORWARD, [grunt])
			effect.on_swing_struck(1, Vector3.BACK)
		effect.on_skill_cast(&"whirlwind", Vector3.ZERO)
		effect.on_enemy_killed(Vector3(0, 0, 2))
	await _frames(30)
	assert_true(commander.health.hp <= 40, "the commander gains no HP from any of them")
	await _clear([commander, grunt])


## How many things below node are drawn.
func _drawn(node: Node) -> int:
	return node.find_children("*", "MeshInstance3D", true, false).size() + node.find_children("*", "MultiMeshInstance3D", true, false).size()


## The things round the commander trail it as it runs and turns on its heel: never through its body, never left behind, never in jumps.
func test_things_move_along() -> void:
	print("\n[GROUP 15b] The things round the commander move along with it")
	var commander := _new_commander()
	await _frames(2)
	var props: PassiveProps = (commander.passive_runner as PassiveRunner).fx.props
	_card(commander, &"frost_edge")
	_card(commander, &"spell_echo")
	var souls := _card(commander, &"soul_harvest") as SoulHarvestPassive
	souls.gain(commander.global_position + Vector3(3.0, 0.0, 1.0))
	souls.gain(commander.global_position + Vector3(-3.0, 0.0, 1.0))
	await _frames(70)
	assert_true(props.souls._pieces.size() == 2 and props.souls._pieces.all(func(soul: Dictionary) -> bool: return soul.home),
			"both souls have joined the commander")
	var nearest := INF
	var farthest := 0.0
	var quickest := 0.0
	var before: Array[Vector3] = []
	# By hand, a sixtieth of a second a step, so the machine's own speed plays no part.
	commander.set_physics_process(false)
	props.set_process(false)
	for i in 90:
		var way := Vector3.RIGHT if (i / 30) % 2 == 0 else Vector3.LEFT
		commander.global_position += way * 6.0 / 60.0
		commander.global_basis = Basis.looking_at(way)
		props._process(1.0 / 60.0)
		var now: Array[Vector3] = []
		now.assign(props.shards._pieces.map(func(piece: Dictionary) -> Vector3: return piece.place.at))
		now.append_array(props.blades._pieces.map(func(piece: Dictionary) -> Vector3: return piece.hilt.at))
		now.append_array(props.souls._pieces.map(func(piece: Dictionary) -> Vector3: return piece.at))
		for k in now.size():
			var off := Vector2(now[k].x - props.at.x, now[k].z - props.at.z).length()
			nearest = minf(nearest, off)
			farthest = maxf(farthest, off)
			if k < before.size():
				quickest = maxf(quickest, now[k].distance_to(before[k]))
		before = now
	assert_true(nearest > 0.35, "nothing goes through its body (nearest %.2f m)" % nearest)
	assert_true(farthest < 2.6, "nothing is left behind (farthest %.2f m)" % farthest)
	assert_true(quickest < 0.6, "nothing jumps (most %.2f m in a frame)" % quickest)
	await _clear([commander])


func test_looks() -> void:
	print("\n[GROUP 15] What each card keeps in the world goes with it")
	var commander := _new_commander()
	await _frames(2)
	var runner: PassiveRunner = commander.passive_runner
	var props: PassiveProps = runner.fx.props
	for id: StringName in [&"frost_edge", &"soul_harvest", &"spell_echo", &"elemental_resonance"]:
		_card(commander, id)
		await _frames(3)
		assert_true(_drawn(props) > 0, "%s shows its things" % id)
		runner.remove_card(id)
		await _frames(3)
		assert_true(_drawn(props) == 0, "%s takes them away" % id)
	var fox := _card(commander, &"kill_streak") as KillStreakPassive
	assert_true(fox._foxes.all(func(one: SpiritFox) -> bool: return is_instance_valid(one)), "the ghost foxes run along")
	runner.remove_card(&"kill_streak")
	await _clear([commander])


## A card swapped for another halfway takes its steps off the HUD for good, whatever it was doing.
func test_swapped_steps() -> void:
	print("\n[GROUP 16] The steps of a card that was swapped out")
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(0, 0, 2))
	await _frames(2)
	var runner: PassiveRunner = commander.passive_runner
	var shown: Dictionary[StringName, int] = {}
	var on_steps := func(card: StringName, _steps: int, most: int, _share: float, _color: Color) -> void: shown[card] = most
	EventBus.card_steps_changed.connect(on_steps)
	for i in IDS.size():
		var id := IDS[i]
		var effect := _card(commander, id)
		await _frames(3)
		effect.on_swing_started(_swing(-1.0))
		effect.on_sword_hit(1, Vector3.BACK, [grunt])
		effect.on_skill_cast(&"whirlwind", Vector3.ZERO)
		await _frames(3)
		var other := IDS[(i + 1) % IDS.size()]
		EventBus.skill_removed.emit(id, &"PASSIVE")
		EventBus.skill_granted.emit(other, &"PASSIVE", 1, 0)
		await _frames(4)
		assert_true(int(shown.get(id, 0)) == 0, "%s leaves no steps on the HUD" % id)
		runner.remove_card(other)
		await _frames(2)
	EventBus.card_steps_changed.disconnect(on_steps)
	await _clear([commander, grunt])


func test_passive_lab() -> void:
	var lab: Node3D = (load(LAB) as PackedScene).instantiate()
	add_child(lab)
	await get_tree().process_frame
	var runner := lab._commander.passive_runner as PassiveRunner
	for i in IDS.size():
		var data := PassiveRunner.PASSIVES[i]
		if lab._held != [data.id]:
			(lab._cards.get_child(i) as Button).pressed.emit()
		assert_true(lab._held == [data.id] and runner.has_card(data.id) and runner._effects.size() == 1,
				"The passive lab's button takes %s alone" % data.id)
		assert_true(lab._kinds == data.counters and not lab._crowd.is_empty(), "and all it answers can be dropped")
		var shown := lab.find_children("*", "SkillCell", true, false).filter(func(cell: SkillCell) -> bool: return cell.skill == data)
		assert_true(shown.size() == 1 and shown[0].tier == SkillRunner.REWARD_CONFIG.tier_of(data.id), "with the ring of its tier")
	(lab.get_node(^"%Together") as CheckButton).button_pressed = true
	for i in IDS.size() - 1:
		(lab._cards.get_child(i) as Button).pressed.emit()
	assert_true(runner._effects.size() == IDS.size(), "Together all of them can be held")
	(lab._cards.get_child(IDS.size() - 1) as Button).pressed.emit()
	assert_true(not runner.has_card(IDS.back()) and runner._effects.size() == IDS.size() - 1, "and one of them put down")
	var standing: int = lab._crowd.filter(lab._is_standing).size()
	lab._fell_nearest()
	assert_true(lab._crowd.filter(lab._is_standing).size() == standing - 1, "K fells one enemy")
	lab._commander._try_skill(0)
	assert_true(lab._commander.is_using_skill, "The skill in the slot can be cast")
	lab._harm_commander()
	assert_true(lab._commander.status.has(StatusComponent.SLOW), "L slows the commander")
	lab.free()
