extends Node3D
## Run headless: godot --headless res://tests/test_ally_skills_runner.tscn
## The skills of the Healer (the healing circle, the pushing wave and the circle of revival), of the Tanker (the taunt, the
## leap and the rage), of the Mage
## (the blizzard, the ball and the meteor of fire or ice) and of the Archer (the arrow rain, the grenade and the vortex grenade),
## and when a hero casts them by itself. Nothing is written to disk.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const HEALER := &"ally_healer"
const TANKER := &"ally_tanker"
const MAGE := &"ally_mage"
const ARCHER := &"ally_archer"
const KNIGHT := &"ally_swordmaster"
const FAR := Vector3(-100, 0, 0)

var _passed := 0
var _failed := 0
var _commander: CharacterBody3D
var _squad: AllySquad
var _cast: Array[StringName] = []


class NoSave extends SaveRepository:
	func has_data() -> bool:
		return false

	func load_data() -> Dictionary:
		last_error = ERR_FILE_NOT_FOUND
		return {}

	func save_data(_envelope: Dictionary) -> Error:
		return OK


func _ready() -> void:
	SaveManager.set_repository(NoSave.new())
	SaveManager.load_save()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(300, 1, 300)
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	_commander = COMMANDER.instantiate()
	add_child(_commander)
	_squad = AllySquad.new()
	add_child(_squad)
	EventBus.ally_skill_cast.connect(func(_who: Node3D, id: StringName, _level: int, _dir: Vector3) -> void: _cast.append(id))
	await _wait(0.2)
	test_data()
	await test_heal_field()
	await test_heal_by_itself()
	await test_life_wave()
	await test_taunt()
	await test_leap()
	await test_leap_by_itself()
	await test_zones()
	await test_balls()
	await test_vortex()
	await test_aim()
	await test_throwers_by_themselves()
	await test_revival()
	await test_rage()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## These heroes at 0, 0, 0, the first at the highest level, and the commander at hero_at.
func _fresh(ids: Array[StringName], hero_at := FAR) -> AllyHero:
	for node in get_tree().get_nodes_in_group(&"enemy") + get_tree().get_nodes_in_group(TimedSkill.GROUP):
		node.free()
	_squad.bring([])
	await _wait(0.05)
	_commander.global_position = hero_at
	_commander.health.restore_state(_commander.health.max_hp, _commander.health.max_hp, 0.0)
	for id in ids:
		SaveManager.get_section(SaveManager.META)["heroes"][String(id)] = 9
	_squad.bring(ids)
	for ally in _squad.allies:
		ally.global_position = Vector3.ZERO
		ally.fighter.set_home(Vector3.ZERO)
	_squad.allies[0].set_level(10)
	_cast.clear()
	await _wait(0.1)
	return _squad.allies[0]


func _grunt(at: Vector3, stands := true, hp := 100000) -> Enemy:
	var unit := GRUNT.instantiate() as Enemy
	unit.position = at
	add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.health.max_hp = hp
	unit.health.hp = hp
	unit.set_physics_process(not stands)
	return unit


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_data() -> void:
	print("\n--- What the cards say ---")
	for id: StringName in [HEALER, TANKER, MAGE, ARCHER]:
		var hero := AllyRoster.find(id)
		for index in 3:
			var skill := hero.skill_at(index)
			var about := SkillText.description(skill)
			assert_true(skill.icon != null and tr(skill.name_key) != String(skill.name_key) and not about.contains("{") and about != "",
					"%s: %s" % [tr(skill.name_key), about])
			assert_true(skill.damage_type in Enums.DamageType.values(), "its damage is physical or magic")


func test_heal_field() -> void:
	print("\n--- The healing circle ---")
	var healer := await _fresh([HEALER, KNIGHT], Vector3(3, 0, 0))
	var knight := _squad.allies[1]
	healer.set_physics_process(false)
	knight.set_physics_process(false)
	knight.global_position = Vector3(0, 0, 3)
	var skill := healer.data.skill_at(0)
	var hero := _commander.health as HealthComponent
	hero.restore_state(hero.max_hp * 0.5, hero.max_hp, 0.0)
	knight.health.restore_state(20, knight.health.max_hp, 0.0)
	healer.health.restore_state(20, healer.health.max_hp, 0.0)
	var share := skill.get_value(&"heal_share", 1)
	var first := hero.get_precise_hp() * share
	var before := hero.get_precise_hp()
	healer.cast(0)
	await _wait(0.1)
	assert_true(absf(knight.health.get_precise_hp() - 20.0 - first) < 0.05 and absf(healer.health.get_precise_hp() - 20.0 - first) < 0.05
			and absf(hero.get_precise_hp() - before - first) < 0.05,
			"one pulse gives the commander, the caster and an ally %.1f each, %d%% of what the commander has left" % [first, roundi(share * 100)])
	healer.global_position = Vector3(0, 0, 20)
	await _wait(1.0)
	assert_true(absf(knight.health.get_precise_hp() - 20.0 - first) < 0.05 and healer.health.get_precise_hp() > 20.0 + first * 1.5,
			"it goes with the caster and leaves out who is outside")
	await _wait(skill.get_value(&"duration", 1) + 0.6)
	var given := healer.health.get_precise_hp() - 20.0
	assert_true(get_tree().get_nodes_in_group(TimedSkill.GROUP).is_empty() and given > first * 4.9 and given < first * 6.0,
			"it ends after its five pulses (%.1f in all)" % given)
	hero.restore_state(hero.max_hp * 0.1, hero.max_hp, 0.0)
	assert_true(HealFieldSkill.pulse_amount(get_tree(), share) < first * 0.3, "a commander low on HP makes it weak")


func test_heal_by_itself() -> void:
	print("\n--- When the Healer casts ---")
	var healer := await _fresh([HEALER], Vector3(2, 0, 0))
	await _wait(0.5)
	assert_true(_cast.is_empty(), "with everyone well it saves the circle")
	_commander.health.restore_state(_commander.health.max_hp * 0.6, _commander.health.max_hp, 0.0)
	await _wait(0.3)
	assert_true(_cast == [&"ally_heal_field"], "with the commander hurt close by it casts, no enemy needed (%s)" % [_cast])
	await _fresh([HEALER], Vector3(30, 0, 0))
	_commander.health.restore_state(_commander.health.max_hp * 0.6, _commander.health.max_hp, 0.0)
	await _wait(0.3)
	assert_true(_cast.is_empty(), "but not for one out of its reach")
	healer = await _fresh([HEALER])
	healer.set_level(1)
	assert_true(healer._busy_left(&"skill_2") == INF and healer.can_cast(0), "the wave opens later than the circle")


func test_life_wave() -> void:
	print("\n--- The pushing wave ---")
	var healer := await _fresh([HEALER])
	healer.set_physics_process(false)
	var near := _grunt(Vector3(2, 0, 0), false)
	var far := _grunt(Vector3(0, 0, 9), false)
	var tough := _grunt(Vector3(-2, 0, 0), false)
	tough.data = tough.data.duplicate()
	tough.data.knockback_immune = true
	tough.data.move_speed = 0.01
	await _wait(0.05)
	var far_hp := far.health.hp
	healer.cast(1)
	var push := healer.data.skill_at(1).get_value(&"push", 1)
	var driven := 0.0
	for i in 9:
		await _wait(0.05)
		driven = maxf(driven, near.global_position.x)
	assert_true(near.health.hp < near.health.max_hp and driven > 2.0 + push * 0.6, "it hurts an enemy and drives it off (to %.1f m)" % driven)
	assert_true(far.health.hp == far_hp, "one outside is left alone")
	assert_true(tough.health.hp < tough.health.max_hp and absf(tough.global_position.x + 2.0) < 1.5, "one that cannot be pushed is only hurt (at %.1f m, %d HP lost)" % [tough.global_position.x, tough.health.max_hp - tough.health.hp])
	await _wait(0.4)
	assert_true(get_tree().get_nodes_in_group(TimedSkill.GROUP).is_empty(), "then it is gone")
	await _fresh([HEALER])
	_grunt(Vector3(3, 0, 0))
	await _wait(1.0)
	assert_true(_cast == [&"ally_life_wave"], "by itself it sends the wave at an enemy close by (%s)" % [_cast])


func test_taunt() -> void:
	print("\n--- The taunt ---")
	var tanker := await _fresh([TANKER], Vector3(8, 0, 0))
	tanker.set_physics_process(false)
	var near := _grunt(Vector3(5, 0, 0), false)
	var far := _grunt(Vector3(0, 0, 14))
	near._start_hero_chase()
	await _wait(0.1)
	assert_true(near.current_target == _commander, "an enemy by the commander goes for the commander")
	tanker.cast(0)
	await _wait(0.6)
	assert_true(near.current_target == tanker and near.taunted_by_player, "taunted it turns on the Tanker")
	assert_true(not far.taunted_by_player, "one outside does not")
	var hp := tanker.health.hp
	await _wait(2.0)
	assert_true(tanker.health.hp < hp, "and its blows land on the Tanker")
	await _wait(3.0)
	assert_true(not near.taunted_by_player, "after its time the taunt is over")
	tanker.cast(0)
	await _wait(0.6)
	assert_true(near.taunted_by_player, "(taunted again)")
	tanker.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL))
	await _wait(0.2)
	assert_true(tanker.is_dead and not near.taunted_by_player and near.current_target != tanker, "a Tanker that falls lets go of them")
	await _fresh([TANKER])
	_squad.allies[0].set_level(1)
	_grunt(Vector3(4, 0, 0))
	await _wait(0.5)
	assert_true(_cast == [&"ally_war_taunt"], "by itself it taunts with an enemy near (%s)" % [_cast])


func test_leap() -> void:
	print("\n--- The leap ---")
	var tanker := await _fresh([TANKER])
	tanker.set_physics_process(true)
	tanker.fighter.shelter = Vector3(-60, 0, 0)
	var near := _grunt(Vector3(6, 0, 0))
	var side := _grunt(Vector3(6, 0, 2.5))
	var far := _grunt(Vector3(6, 0, 9))
	tanker.aim_point = near.global_position
	tanker.cast(1)
	await _wait(0.25)
	assert_true(tanker.is_leaping() and tanker._pivot.position.y > 1.5 and near.health.hp == near.health.max_hp, "it is in the air and has hit nobody yet")
	assert_true(not tanker.apply_stun(1.0), "there it cannot be stunned")
	await _wait(0.4)
	assert_true(_flat(tanker.global_position, near.global_position) < 1.6 and tanker._pivot.position.y == 0.0, "it comes down by its target (%.1f m off)" % _flat(tanker.global_position, near.global_position))
	assert_true(near.health.hp < near.health.max_hp and side.health.hp < side.health.max_hp and far.health.hp == far.health.max_hp, "the slam hurts those round it")
	assert_true(near.is_thrown_up() and side.is_thrown_up() and not far.is_thrown_up(), "and throws them up")
	var hp := near.health.hp
	await _wait(0.5)
	assert_true(near.health.hp == hp, "once")
	tanker = await _fresh([TANKER])
	near = _grunt(Vector3(6, 0, 0))
	tanker.aim_point = near.global_position
	tanker.cast(1)
	await _wait(0.2)
	tanker.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL))
	await _wait(0.6)
	assert_true(tanker.is_dead and near.health.hp == near.health.max_hp and tanker._pivot.position.y == 0.0, "struck down in the air it slams nothing")


func test_leap_by_itself() -> void:
	print("\n--- When the Tanker leaps ---")
	await _fresh([TANKER])
	var near := _grunt(Vector3(6, 0, 0), false)
	await _wait(3.0)
	assert_true(_cast.has(&"ally_war_taunt") and _cast.has(&"ally_leap_slam") and near.health.hp < near.health.max_hp, "at a high level it does both (%s)" % [_cast])


## Casts a skill of a hero that stands still at units that hardly walk.
func _throw(id: StringName, index: int, enemies: Array[Vector3]) -> Array[Enemy]:
	var hero := await _fresh([id])
	hero.set_physics_process(false)
	var units: Array[Enemy] = []
	for at in enemies:
		var unit := _grunt(at, false)
		# Before its first step: the throw leads a unit that walks.
		unit.data = unit.data.duplicate()
		unit.data.move_speed = 0.01
		units.append(unit)
	await _wait(0.05)
	hero.cast(index)
	return units


func _lost(unit: Enemy) -> int:
	return unit.health.max_hp - unit.health.hp


func test_zones() -> void:
	print("\n--- The blizzard and the arrow rain ---")
	for id: StringName in [MAGE, ARCHER]:
		var units := await _throw(id, 0, [Vector3(6, 0, 0), Vector3(-9, 0, 0)])
		var skill := _squad.allies[0].data.skill_at(0)
		await _wait(0.2)
		assert_true(_lost(units[0]) == 0, "%s: nobody is hit before it comes down" % tr(skill.name_key))
		await _wait(0.4)
		var one := _lost(units[0])
		assert_true(one > 0 and units[0].has_slow(&"ally_blizzard") if id == MAGE else one > 0, "then the first hit lands (%d)" % one)
		await _wait(skill.get_value(&"duration", 1) + 0.6)
		var hits := roundi(skill.get_value(&"duration", 1) / skill.get_value(&"interval", 1))
		assert_true(absi(_lost(units[0]) - one * hits) <= hits, "and %d in all (%d)" % [hits, _lost(units[0])])
		assert_true(_lost(units[1]) == 0 and get_tree().get_nodes_in_group(TimedSkill.GROUP).is_empty(), "one outside is left alone, and it is gone after")


func test_balls() -> void:
	print("\n--- The balls that go off ---")
	var spots: Array[Vector3] = [Vector3(6, 0, 0), Vector3(6, 0, 1.5), Vector3(-9, 0, 0)]
	for entry: Array in [[MAGE, 1, false], [MAGE, 1, true], [MAGE, 2, false], [MAGE, 2, true], [ARCHER, 1, false]]:
		var units := await _throw(entry[0], entry[1], spots)
		var skill := _squad.allies[0].data.skill_at(entry[1])
		var icy: bool = entry[2]
		if entry[0] == MAGE:
			# The element is drawn at the cast; here it is the one to look at.
			var drawn := get_tree().get_first_node_in_group(TimedSkill.GROUP) as ThrownBombSkill
			var at := drawn.global_position
			drawn.free()
			TimedSkill.spawn(ThrownBombSkill.new(icy), _squad.allies[0], skill, 1, 1.0, at)
		var falls := ThrownBombSkill.time_to(skill.id, 6.0)
		await _wait(falls - 0.25)
		assert_true(_lost(units[0]) == 0, "%s%s: in the air it hits nobody" % [tr(skill.name_key), " of ice" if icy else ""])
		await _wait(0.45)
		assert_true(_lost(units[0]) > 0 and _lost(units[1]) > 0 and _lost(units[2]) == 0, "it goes off on those round the spot")
		match skill.id:
			&"ally_element_ball", &"ally_element_meteor":
				var hp := units[0].health.hp
				assert_true((units[0].frozen_timer > 0.0) == icy and units[2].frozen_timer <= 0.0, "ice freezes them, fire does not")
				await _wait(1.5)
				assert_true((units[0].health.hp < hp) != icy, "fire burns on, ice does not")
			&"ally_grenade":
				await _wait(0.1)
				assert_true(_flat(units[0].global_position, units[1].global_position) > 2.5, "and drives them apart")
		await _wait(1.5)
		assert_true(get_tree().get_nodes_in_group(TimedSkill.GROUP).is_empty(), "then it is gone")
	var drawn: Dictionary[bool, int] = {false: 0, true: 0}
	var mage := await _fresh([MAGE])
	for i in 40:
		mage.cast(1 + i % 2)
		var ball := get_tree().get_first_node_in_group(TimedSkill.GROUP) as ThrownBombSkill
		drawn[ball.icy] += 1
		ball.free()
	assert_true(drawn[false] > 5 and drawn[true] > 5, "fire and ice come as they like (%d and %d of 40)" % [drawn[false], drawn[true]])
	var units := await _throw(MAGE, 1, spots)
	await _wait(0.05)
	_squad.allies[0].take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL))
	await _wait(1.0)
	assert_true(_squad.allies[0].is_dead and _lost(units[0]) == 0, "a Mage struck down before it leaves the hand throws nothing")


func test_vortex() -> void:
	print("\n--- The vortex grenade ---")
	var units := await _throw(ARCHER, 2, [Vector3(4, 0, 0), Vector3(8, 0, 0), Vector3(-9, 0, 0)])
	var skill := _squad.allies[0].data.skill_at(2)
	var apart := _flat(units[0].global_position, units[1].global_position)
	await _wait(0.9)
	assert_true(_squad.allies[0].get_parent().get_children().any(func(node: Node) -> bool: return node is VortexGrenadeSkill and node.landed), "it lands and stays")
	await _wait(1.2)
	var near := _flat(units[0].global_position, units[1].global_position)
	assert_true(near < apart * 0.6, "it drags the enemies together (%.1f m apart, then %.1f m)" % [apart, near])
	await _wait(1.0)
	var want := _squad.allies[0].get_attack() * skill.get_value(&"damage", 1) / 100.0
	assert_true(absf(_lost(units[0]) - want) < want * 0.25 and _lost(units[2]) == 0, "its parts add up to its damage (%d of %d)" % [_lost(units[0]), want])
	assert_true(get_tree().get_nodes_in_group(TimedSkill.GROUP).is_empty(), "then it is gone")


func test_aim() -> void:
	print("\n--- Where they throw ---")
	var mage := await _fresh([MAGE])
	mage.set_physics_process(false)
	_grunt(Vector3(-3, 0, 0))
	for z in 3:
		_grunt(Vector3(7, 0, z - 1))
	_grunt(Vector3(0, 0, 20))
	await _wait(0.05)
	var spot := mage._spot_for(mage.data.skill_at(1))
	assert_true(_flat(spot, Vector3(7, 0, 0)) < 0.5, "in the middle of the crowd, not at the nearest one (%s)" % spot)
	for z in 3:
		var bat := _grunt(Vector3(9.5, 0, z - 1))
		bat.data = bat.data.duplicate()
		bat.data.is_flying = true
	spot = mage._spot_for(mage.data.skill_at(1))
	assert_true(_flat(spot, Vector3(7, 0, 0)) < 0.5, "those that fly do not draw it off (%s)" % spot)
	assert_true(mage.crowded_enemy(2.0, 3.0) == null, "nobody in reach, nobody to throw at")


func test_throwers_by_themselves() -> void:
	print("\n--- When the Mage and the Archer cast ---")
	for id: StringName in [MAGE, ARCHER]:
		var hero := await _fresh([id])
		await _wait(0.5)
		assert_true(_cast.is_empty(), "with no enemy near they save them")
		_grunt(Vector3(6, 0, 0))
		await _wait(4.0)
		var all := hero.data.skills.map(func(skill: SkillData) -> StringName: return skill.id)
		assert_true(all.all(func(skill: StringName) -> bool: return _cast.has(skill)), "at a high level all three come (%s)" % [_cast])
		hero = await _fresh([id])
		hero.set_level(1)
		assert_true(hero.can_cast(0) and not hero.can_cast(1) and not hero.can_cast(2), "at level 1 only the first")


func _strike_down(ally: AllyHero) -> void:
	ally.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL))


func test_revival() -> void:
	print("\n--- The circle of revival ---")
	var heroes: Dictionary = SaveManager.get_section(SaveManager.META)["heroes"]
	var healer := await _fresh([HEALER, TANKER])
	var tanker := _squad.allies[1]
	_strike_down(tanker)
	await _wait(0.5)
	assert_true(tanker.is_dead and tanker.lives > 0 and _cast.is_empty(), "one that comes back by itself is no reason to cast")
	healer = await _fresh([HEALER, TANKER])
	tanker = _squad.allies[1]
	tanker.lives = 1
	heroes[String(TANKER)] = 1
	_strike_down(tanker)
	assert_true(tanker.lives == 0 and int(heroes[String(TANKER)]) == 0, "(the Tanker loses its last life)")
	var heard: Array = []
	var hear := func(slot: int, lives: int) -> void: heard.append([slot, lives])
	EventBus.ally_lives_changed.connect(hear)
	await _wait(0.3)
	assert_true(_cast == [&"ally_revival"] and tanker.is_dead, "the Healer opens the circle by itself (%s)" % [_cast])
	_strike_down(healer)
	await _wait(2.2)
	assert_true(tanker.is_dead and healer.uses_left(2) == 1, "struck down in the cast it brings nobody back, and may try again")
	healer._come_back(Vector3.ZERO)
	await _wait(2.5)
	assert_true(not tanker.is_dead and tanker.can_be_fought() and tanker.visible and tanker.lives == 1
			and tanker.health.hp == tanker.health.max_hp, "then the Tanker rises with full HP and one life")
	assert_true(heard.has([1, 1]) and int(heroes[String(TANKER)]) == 0, "the HUD hears of the life, the card keeps none")
	assert_true(healer.uses_left(2) == 0 and not healer.can_cast(2), "it was the only one of the run")
	heroes[String(TANKER)] = 5
	_strike_down(tanker)
	assert_true(tanker.lives == 0 and int(heroes[String(TANKER)]) == 5, "its next fall takes nothing off the card")
	await _wait(2.5)
	assert_true(tanker.is_dead and _cast.count(&"ally_revival") == 2, "and it stays down for good")
	EventBus.ally_lives_changed.disconnect(hear)


func test_rage() -> void:
	print("\n--- The rage ---")
	var tanker := await _fresh([TANKER])
	var skill := tanker.data.skill_at(2)
	var unit := _grunt(Vector3(1.5, 0, 0))
	await _wait(3.0)
	assert_true(not _cast.has(&"ally_rage"), "well off it stays calm")
	tanker.health.restore_state(roundi(tanker.health.max_hp * 0.25), tanker.health.max_hp, 0.0)
	await _wait(0.5)
	assert_true(not _cast.has(&"ally_rage"), "at a quarter of its HP as well")
	tanker.health.restore_state(roundi(tanker.health.max_hp * 0.15), tanker.health.max_hp, 0.0)
	var low := tanker.health.get_precise_hp()
	await _wait(1.5)
	assert_true(_cast.has(&"ally_rage") and is_equal_approx(tanker.haste, 1.0 + skill.get_value(&"attack_speed", 1)), "below a fifth it rages and strikes faster")
	var hp := unit.health.hp
	var before := tanker.health.get_precise_hp()
	await _wait(3.0)
	var gained := tanker.health.get_precise_hp() - before
	assert_true(before >= low and gained > 0.0 and absf(gained - (hp - unit.health.hp) * skill.get_value(&"lifesteal", 1)) < 1.0,
			"it gets back %.0f HP for %d damage" % [gained, hp - unit.health.hp])
	await _wait(skill.get_value(&"duration", 1) - 3.8)
	assert_true(tanker.haste == 1.0 and tanker.lifesteal == 0.0, "then it calms down")
	for i in 2:
		tanker._cooldowns.fill(0.0)
		tanker.health.restore_state(10, tanker.health.max_hp, 0.0)
		await _wait(1.5)
	assert_true(_cast.count(&"ally_rage") == 2 and not tanker.can_cast(2), "twice in a run and no more (%d)" % _cast.count(&"ally_rage"))
	_strike_down(tanker)
	await _wait(0.1)
	assert_true(tanker.haste == 1.0 and tanker.lifesteal == 0.0, "a fall ends it")
