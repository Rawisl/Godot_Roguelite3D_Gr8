extends Node
## Runner for the passive cards: their data, PassiveRunner (taking, levelling, removing), the commander's
## hooks they listen to, and what each of the ten cards does. Sharpness, Armored and Lifesteal are stat cards.
## Prints PASS/FAIL then quits.

const GRUNT := "res://entities/enemy/grunt.tscn"
const IDS: Array[StringName] = [&"fourth_edge", &"aftershock", &"perfect_rhythm", &"frost_edge", &"corpse_blast",
		&"kill_streak", &"soul_harvest", &"spell_echo", &"spirit_charge", &"elemental_resonance"]
const TIERS: Dictionary[StringName, int] = {&"aftershock": 0, &"kill_streak": 0, &"fourth_edge": 1, &"frost_edge": 1,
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
	await test_fourth_edge()
	await test_fourth_edge_cut_swing()
	await test_aftershock()
	await test_perfect_rhythm()
	await test_frost_edge()
	await test_corpse_blast()
	await test_kill_streak()
	await test_soul_harvest()
	await test_spell_echo()
	await test_spell_echo_cut_swing()
	await test_spirit_charge()
	await test_elemental_resonance()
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


## The effect of card at level on the commander's passive runner.
func _card(commander: Node, card_id: StringName, level: int) -> PassiveEffect:
	var runner: PassiveRunner = commander.passive_runner
	runner.set_card_level(card_id, level)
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
	for id in [&"sharpness", &"armored", &"lifesteal"]:
		var old: SkillData = load("res://data/skills/%s.tres" % id)
		assert_true(old.kind == SkillData.Kind.STAT and old.passive_effect == null, "%s is a stat card" % id)
		assert_true(not old.is_slotted(), "%s takes no passive slot" % id)


func test_runner_life() -> void:
	print("\n[GROUP 2] Taking, levelling and removing a card")
	var commander := _new_commander()
	var runner: PassiveRunner = commander.passive_runner
	assert_true(runner != null and runner.get_parent() == commander, "the commander has a PassiveRunner")
	EventBus.reward_picked.emit(&"kill_streak", &"PASSIVE", 1)
	var effect := runner.get_effect(&"kill_streak")
	assert_true(effect is KillStreakPassive and effect.level == 1, "a pick makes the card's effect at level 1")
	EventBus.reward_picked.emit(&"kill_streak", &"PASSIVE", 2)
	assert_true(runner.get_effect(&"kill_streak") == effect and effect.level == 2, "the next pick levels the same effect")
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
	var resonance := _card(commander, &"elemental_resonance", 1) as ElementalResonancePassive
	var passive_hit := _skill_info(commander, Enums.DamageType.PHYSICAL)
	passive_hit.is_passive = true
	runner._on_hit_landed(grunt, passive_hit)
	assert_true(resonance._marks.is_empty(), "the runner passes no passive hit on to the cards")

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


func test_fourth_edge() -> void:
	print("\n[GROUP 4] Fourth Edge")
	var commander := _new_commander()
	var near := _new_enemy(Vector3(0, 0, 2))
	var middle := _new_enemy(Vector3(0, 0, 3.5))
	var far := _new_enemy(Vector3(0, 0, 5))
	await _frames(2)
	var edge := _card(commander, &"fourth_edge", 1) as FourthEdgePassive
	for step in [1, 2, 3, 5, 6, 7]:
		edge.on_swing_started({"combo_step": step, "strike_in": 0.0, "direction": Vector3.BACK})
		edge.on_swing_struck(step, Vector3.BACK)
	assert_true(_bolts().is_empty(), "no other swing of the combo sends a wave")
	edge.on_swing_started({"combo_step": 4, "strike_in": 0.1, "direction": Vector3.BACK})
	assert_true(_bolts().is_empty(), "the fourth swing waits for its blade to land")
	edge.on_swing_struck(4, Vector3.BACK)
	assert_true(_bolts().size() == 1, "the fourth swing of the combo sends a wave when the blade lands")
	assert_true(is_equal_approx(_bolts()[0].radius, 1.5), "the wave is 3 m across")
	await _frames(40)
	assert_true(near.health.hp < 1000 and middle.health.hp < 1000, "the level 1 wave hits the first enemy and one more")
	assert_true(far.health.hp == 1000, "it stops after its pierce")
	await _clear([commander, near, middle, far])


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


func test_fourth_edge_cut_swing() -> void:
	print("\n[GROUP 4b] Fourth Edge on a swing cut by a dodge")
	var ground := _new_floor()
	var commander := _new_commander()
	await _frames(2)
	_card(commander, &"fourth_edge", 1)
	assert_true(await _play_swing(commander, 4, true) == 0, "a fourth swing cut in its windup sends no wave")
	assert_true(await _play_swing(commander, 4) == 1, "the next fourth swing that lands sends one wave")
	await _clear([commander, ground])


func _bolts() -> Array[PassiveBolt]:
	var found: Array[PassiveBolt] = []
	for child in get_children():
		if child is PassiveBolt and not child.is_queued_for_deletion():
			found.append(child)
	return found


func test_aftershock() -> void:
	print("\n[GROUP 5] Aftershock")
	var commander := _new_commander()
	var a := _new_enemy(Vector3(-0.8, 0, 2))
	var b := _new_enemy(Vector3(0.8, 0, 2))
	var c := _new_enemy(Vector3(0, 0, 2.8))
	var beyond := _new_enemy(Vector3(0, 0, 4.5))
	var behind := _new_enemy(Vector3(0, 0, -2.5))
	await _frames(2)
	var shock := _card(commander, &"aftershock", 1) as AftershockPassive
	shock.on_sword_hit(1, Vector3.BACK, [a, b])
	assert_true(a.health.hp == 1000, "a swing that hits two enemies does not shake the ground")
	var point := shock.slash_point([a, b, c])
	assert_true(point.distance_to(Vector3(0, 0, 2.2667)) < 0.01, "the blast sits at the middle of the enemies the swing hit")
	shock.on_sword_hit(1, Vector3.BACK, [a, b, c])
	assert_true(a.health.hp < 1000 and b.health.hp < 1000 and c.health.hp < 1000, "three enemies hit: every enemy round the cut takes the blast")
	assert_true(beyond.health.hp < 1000, "an enemy past the cut but within the radius is hit too")
	assert_true(behind.health.hp == 1000, "an enemy next to the commander but far from the cut is untouched")
	var after := a.health.hp
	shock.on_sword_hit(1, Vector3.BACK, [a, b, c])
	assert_true(a.health.hp == after, "it rests before the next blast")
	shock._physics_process(1.0)
	shock.on_sword_hit(1, Vector3.BACK, [a, b, c])
	assert_true(a.health.hp < after, "after the rest it blasts again")
	await _clear([commander, a, b, c, beyond, behind])


func test_perfect_rhythm() -> void:
	print("\n[GROUP 6] Perfect Rhythm")
	var commander := _new_commander()
	var rhythm := _card(commander, &"perfect_rhythm", 1) as PerfectRhythmPassive
	var block: StatBlock = commander.stat_block
	var base := block.get_mul_total(&"sword_damage")
	assert_true(rhythm.is_perfect(_swing(0.0)), "a buffered press (gap 0) is on time")
	assert_true(rhythm.is_perfect(_swing(0.15)), "a press inside the window is on time")
	assert_true(not rhythm.is_perfect(_swing(0.3)), "a press after the window is late")
	assert_true(not rhythm.is_perfect(_swing(-1.0)), "the first swing of a combo is never perfect")
	assert_true(not rhythm.is_perfect(_swing(0.05, true)), "an early press breaks the rhythm")
	rhythm.on_swing_started(_swing(0.1, false, 0.2))
	assert_true(is_equal_approx(block.get_mul_total(&"sword_damage"), base + 0.6), "a perfect swing deals 60% more at level 1")
	rhythm._physics_process(0.3)
	assert_true(is_equal_approx(block.get_mul_total(&"sword_damage"), base), "the bonus goes once the blade has landed")
	rhythm.on_swing_started(_swing(0.1, false, 0.2))
	rhythm.on_swing_started(_swing(0.5, false, 0.2))
	assert_true(is_equal_approx(block.get_mul_total(&"sword_damage"), base), "a late swing right after drops the bonus")
	_card(commander, &"perfect_rhythm", 3)
	assert_true(rhythm.is_perfect(_swing(0.25)), "level 3 has a wider window")
	await _clear([commander])


func test_frost_edge() -> void:
	print("\n[GROUP 7] Frost Edge")
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(0, 0, 2))
	await _frames(2)
	var frost := _card(commander, &"frost_edge", 2) as FrostEdgePassive
	frost.on_sword_hit(1, Vector3.FORWARD, [grunt])
	frost.on_sword_hit(2, Vector3.FORWARD, [grunt])
	assert_true(frost.layers_of(grunt) == 2, "each hit adds a layer of cold")
	assert_true(is_equal_approx(grunt.get_slow_factor(), 1.0), "the layers do not slow the enemy")
	frost.on_sword_hit(3, Vector3.FORWARD, [grunt])
	assert_true(grunt.frozen_timer > 0.0 and frost.layers_of(grunt) == 0, "the third layer at level 2 freezes the enemy")
	frost.on_sword_hit(4, Vector3.FORWARD, [grunt])
	assert_true(frost.layers_of(grunt) == 0, "a frozen enemy takes no layer while the card rests on it")
	frost._physics_process(5.0)
	frost.on_sword_hit(5, Vector3.FORWARD, [grunt])
	assert_true(frost.layers_of(grunt) == 1, "after the rest the layers build again")
	await _clear([commander, grunt])


func test_corpse_blast() -> void:
	print("\n[GROUP 8] Corpse Blast")
	var commander := _new_commander()
	var victim := _new_enemy(Vector3(0, 0, 3))
	var close := _new_enemy(Vector3(1, 0, 3))
	var far := _new_enemy(Vector3(0, 0, 9))
	await _frames(2)
	var blast := _card(commander, &"corpse_blast", 3) as CorpseBlastPassive
	blast.rng.seed = 1
	blast.on_hit_landed(victim, _skill_info(commander, Enums.DamageType.PHYSICAL))
	assert_true(close.health.hp == 1000, "a living enemy does not blow up")
	var hit := blast.explode(victim, Vector3.FORWARD)
	assert_true(hit.has(close) and close.health.hp < 1000, "the blast hits an enemy next to the dead one")
	assert_true(far.health.hp == 1000, "an enemy far away is untouched")
	var cap := blast.sword_hit_info(blast.value(&"cap_damage"), Vector3.FORWARD)
	assert_true(1000 - close.health.hp <= ceili(cap.raw * cap.dealt_mult) + 1, "the blast never goes above its cap")
	await _clear([commander, victim, close, far])


func test_kill_streak() -> void:
	print("\n[GROUP 9] Kill Streak")
	var commander := _new_commander()
	var block: StatBlock = commander.stat_block
	var base_interval := block.get_value(&"attack_interval")
	var streak := _card(commander, &"kill_streak", 1) as KillStreakPassive
	for i in 3:
		streak.on_enemy_killed(Vector3.ZERO)
	assert_true(streak.stacks == 3, "three quick kills make three steps")
	assert_true(is_equal_approx(block.get_value(&"attack_interval"), base_interval / 1.15), "three steps swing 15% faster")
	for i in 5:
		streak.on_enemy_killed(Vector3.ZERO)
	assert_true(streak.stacks == 5, "the streak stops at 5 steps")
	streak._physics_process(2.1)
	assert_true(streak.stacks == 0 and is_equal_approx(block.get_value(&"attack_interval"), base_interval), "a long gap drops every step")
	streak.on_enemy_killed(Vector3.ZERO)
	EventBus.enemy_died.emit(&"grunt", 1, 0, 0.0, 0, Vector3.ZERO, &"TOWER", false, false)
	assert_true(streak.stacks == 1, "a tower kill does not count")
	await _clear([commander])


func test_soul_harvest() -> void:
	print("\n[GROUP 10] Soul Harvest")
	var commander := _new_commander()
	var harvest := _card(commander, &"soul_harvest", 3) as SoulHarvestPassive
	commander.skill_runner.set_skill_slot(&"whirlwind", 0, 1)
	commander.skill_runner._cooldowns[&"whirlwind"] = 5.0
	var orb := harvest.drop(Vector3(5, 0, 0))
	assert_true(orb != null and harvest.orb_count() == 1, "a soul ball drops where the enemy fell")
	orb.tick(0.1)
	assert_true(is_instance_valid(orb) and not orb.is_queued_for_deletion(), "it waits while the commander is far")
	commander.global_position = Vector3(4.5, 0, 0)
	orb.tick(0.1)
	assert_true(is_equal_approx(commander.skill_runner.get_cooldown_left(0), 4.0), "taking it cuts 1 s off the cooldown at level 3")
	commander.skill_runner._cooldowns[&"whirlwind"] = 4.5
	harvest._on_collected()
	assert_true(is_equal_approx(commander.skill_runner.get_cooldown_left(0), 4.0), "a cooldown just over 4 s only comes down to 4 s")
	commander.skill_runner._cooldowns[&"whirlwind"] = 3.0
	harvest._on_collected()
	assert_true(is_equal_approx(commander.skill_runner.get_cooldown_left(0), 3.0), "a cooldown of 4 s or less is not cut")
	commander.global_position = Vector3.ZERO
	var lost := harvest.drop(Vector3(20, 0, 0))
	lost.tick(7.0)
	assert_true(lost.is_queued_for_deletion(), "a ball left lying fades away")
	var gone := harvest.drop(Vector3(25, 0, 0))
	gone.free()
	harvest.rng.seed = 1
	harvest.on_enemy_killed(Vector3(30, 0, 0))
	assert_true(harvest.orb_count() >= 0, "a freed ball still in the list does not break the next kill")
	harvest.rng.seed = 3
	var dropped := 0
	for i in 40:
		var before := harvest.orb_count()
		harvest.on_enemy_killed(Vector3(30, 0, 0))
		dropped += harvest.orb_count() - before
	assert_true(dropped > 0 and harvest.orb_count() <= 8, "kills drop some balls, never more than 8 at once")
	await _clear([commander])


func test_spell_echo() -> void:
	print("\n[GROUP 11] Spell Echo")
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(3, 0, 3))
	await _frames(2)
	var echo := _card(commander, &"spell_echo", 1) as SpellEchoPassive
	echo.on_swing_started(_swing(-1.0))
	echo.on_swing_struck(2, Vector3.FORWARD)
	assert_true(_bolts().is_empty(), "no bolt before a skill is cast")
	echo.on_skill_cast(&"whirlwind", Vector3.ZERO)
	assert_true(echo.charges == 3, "a cast fills three bolts")
	echo.on_swing_started(_swing(-1.0))
	assert_true(echo.charges == 3 and _bolts().is_empty(), "the swing waits for its blade to land")
	echo.on_swing_struck(2, Vector3.FORWARD)
	assert_true(echo.charges == 2 and _bolts().size() == 1, "the next swing fires one")
	assert_true(_bolts()[0].target == grunt, "the bolt goes after the nearest enemy")
	assert_true(is_equal_approx(_bolts()[0].radius, 0.7), "the magic blade is 1.4 m across")
	await _frames(30)
	assert_true(grunt.health.hp < 1000, "the bolt hits it")
	await _clear([commander, grunt])


func test_spell_echo_cut_swing() -> void:
	print("\n[GROUP 11b] Spell Echo on a swing cut by a dodge")
	var ground := _new_floor()
	var commander := _new_commander()
	var grunt := _new_enemy(Vector3(3, 0, 3))
	await _frames(2)
	var echo := _card(commander, &"spell_echo", 1) as SpellEchoPassive
	echo.on_skill_cast(&"whirlwind", Vector3.ZERO)
	assert_true(await _play_swing(commander, 1, true) == 0, "a swing cut in its windup fires no bolt")
	assert_true(echo.charges == 3, "the cut swing keeps its charge")
	assert_true(await _play_swing(commander, 1) == 1, "the next swing that lands fires one bolt")
	assert_true(echo.charges == 2, "it uses one charge")
	await _clear([commander, grunt, ground])


func test_spirit_charge() -> void:
	print("\n[GROUP 12] Spirit Charge")
	var commander := _new_commander()
	var block: StatBlock = commander.stat_block
	var base := block.get_mul_total(&"skill_damage")
	var charge := _card(commander, &"spirit_charge", 3) as SpiritChargePassive
	for i in 5:
		charge.on_sword_hit(1, Vector3.FORWARD, [])
	assert_true(not charge.full and is_equal_approx(block.get_mul_total(&"skill_damage"), base), "five hits do not fill it at level 3")
	charge.on_sword_hit(1, Vector3.FORWARD, [])
	assert_true(charge.full and is_equal_approx(block.get_mul_total(&"skill_damage"), base + 0.6), "the sixth hit fills it: the next skill deals 60% more")
	charge.on_skill_cast(&"whirlwind", Vector3.ZERO)
	assert_true(not charge.full and charge.charge == 0 and is_equal_approx(block.get_mul_total(&"skill_damage"), base), "the cast spends the charge")
	await _clear([commander])


func test_elemental_resonance() -> void:
	print("\n[GROUP 13] Elemental Resonance")
	var commander := _new_commander()
	var target := _new_enemy(Vector3(0, 0, 3))
	var close := _new_enemy(Vector3(1, 0, 3))
	await _frames(2)
	var resonance := _card(commander, &"elemental_resonance", 1) as ElementalResonancePassive
	resonance.on_hit_landed(target, _skill_info(commander, Enums.DamageType.PHYSICAL))
	resonance.on_hit_landed(target, _skill_info(commander, Enums.DamageType.PHYSICAL))
	assert_true(close.health.hp == 1000, "two physical hits do not resonate")
	resonance.on_hit_landed(target, _skill_info(commander, Enums.DamageType.MAGIC))
	assert_true(close.health.hp == 1000, "the resonance first compresses")
	resonance._physics_process(0.2)
	assert_true(close.health.hp < 1000, "then it bursts and hits the enemies round it")
	var after := close.health.hp
	resonance.on_hit_landed(target, _skill_info(commander, Enums.DamageType.PHYSICAL))
	resonance.on_hit_landed(target, _skill_info(commander, Enums.DamageType.MAGIC))
	assert_true(close.health.hp == after, "the same enemy rests before it resonates again")
	var sword := DamageInfo.outgoing(10.0, 1.0, Enums.DamageType.PHYSICAL, commander)
	resonance._physics_process(5.0)
	resonance.on_hit_landed(close, _skill_info(commander, Enums.DamageType.MAGIC))
	resonance.on_hit_landed(close, sword)
	assert_true(close.health.hp == after, "a sword hit is not a skill hit")
	resonance._physics_process(4.0)
	resonance.on_hit_landed(close, _skill_info(commander, Enums.DamageType.PHYSICAL))
	assert_true(close.health.hp == after, "hits further apart than the window do not resonate")
	await _clear([commander, target, close])
