extends Node3D
## Run headless: godot --headless res://tests/test_ally_skills_runner.tscn
## The skills of the Healer (the healing circle, the blessing and the undying light), of the Tanker (the taunt, the
## leap and the maelstrom), of the Mage
## (the blizzard, the ball and the meteor of fire or ice) and of the Archer (the arrow rain, the piercing arrow and the hawk eye),
## and when a hero casts them by itself. Nothing is written to disk.
## The whole takes about three minutes; "-- --part 1" to "-- --part 4" runs a quarter of it.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const HEALER := &"ally_healer"
const TANKER := &"ally_tanker"
const MAGE := &"ally_mage"
const ARCHER := &"ally_archer"
const KNIGHT := &"ally_swordmaster"
const FAR := Vector3(-100, 0, 0)
const PARTS := 4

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
	var tests: Array[Callable] = [
		test_heal_field,
		test_heal_by_itself,
		test_blessing,
		test_taunt,
		test_leap,
		test_leap_by_itself,
		test_zones,
		test_balls,
		test_pierce,
		test_hawk_eye,
		test_cast_again,
		test_aim,
		test_throwers_by_themselves,
		test_undying_light,
		test_undying_by_itself,
		test_maelstrom,
		test_maelstrom_by_itself,
	]
	var args := OS.get_cmdline_user_args()
	var part := int(args[args.find("--part") + 1]) if args.has("--part") else 0
	for i in tests.size():
		if part == 0 or i % PARTS == part - 1:
			await tests[i].call()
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
	var first := hero.max_hp * share
	var before := hero.get_precise_hp()
	healer.cast(0)
	await _wait(0.1)
	assert_true(absf(knight.health.get_precise_hp() - 20.0 - first) < 0.05 and absf(healer.health.get_precise_hp() - 20.0 - first) < 0.05
			and absf(hero.get_precise_hp() - before - first) < 0.05,
			"one pulse gives the commander, the caster and an ally %.1f each, %d%% of the commander's full HP" % [first, roundi(share * 100)])
	healer.global_position = Vector3(0, 0, 20)
	await _wait(1.0)
	assert_true(absf(knight.health.get_precise_hp() - 20.0 - first) < 0.05 and healer.health.get_precise_hp() > 20.0 + first * 1.5,
			"it goes with the caster and leaves out who is outside")
	await _wait(skill.get_value(&"duration", 1) + 0.6)
	var given := healer.health.get_precise_hp() - 20.0
	assert_true(get_tree().get_nodes_in_group(TimedSkill.GROUP).is_empty() and given > first * 4.9 and given < first * 6.0,
			"it ends after its five pulses (%.1f in all)" % given)
	hero.restore_state(hero.max_hp * 0.1, hero.max_hp, 0.0)
	assert_true(is_equal_approx(HealFieldSkill.pulse_amount(get_tree(), share), first), "a commander low on HP does not make it weaker")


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
	assert_true(healer._busy_left(&"skill_2") == INF and healer.can_cast(0), "the blessing opens later than the circle")


func test_blessing() -> void:
	print("\n--- The blessing ---")
	var healer := await _fresh([HEALER, TANKER], Vector3(3, 0, 0))
	var tanker := _squad.allies[1]
	for ally in _squad.allies:
		ally.set_physics_process(false)
	var skill := healer.data.skill_at(1)
	var unit := _grunt(Vector3(0, 0, 30))
	var plain := _blow_of(tanker, unit)
	var plain_hero := _blow_of(_commander, unit)
	healer.cast(1)
	await _wait(0.1)
	var more := 1.0 + skill.get_value(&"damage_bonus", 1)
	assert_true(absf(_blow_of(tanker, unit) - plain * more) <= 1.0 and absf(_blow_of(_commander, unit) - plain_hero * more) <= 1.0,
			"an ally and the commander deal half as much again (%d, then %d)" % [plain, _blow_of(tanker, unit)])
	for who: Node3D in [healer, tanker, _commander]:
		var health := who.get(&"health") as HealthComponent
		assert_true(who.blessing.ward == roundi(health.max_hp * 0.4), "%s has a layer of 40%% of its HP (%d)" % [who.name, who.blessing.ward])
	var hp := tanker.health.hp
	var ward := tanker.blessing.ward
	tanker.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL))
	assert_true(tanker.health.hp == hp and tanker.blessing.ward == ward - 50, "the layer takes a blow in place of its HP")
	tanker.take_damage(DamageInfo.new(ward, Enums.DamageType.PHYSICAL))
	assert_true(tanker.health.hp == hp - 50 and tanker.blessing.ward == 0, "what is too much for it goes through")
	var hero_hp: int = _commander.health.hp
	_commander.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	assert_true(_commander.health.hp == hero_hp and _commander.blessing.ward < 40, "it covers the commander too")
	await _wait(skill.get_value(&"duration", 1) + 0.1)
	assert_true(_blow_of(tanker, unit) == plain and healer.blessing.ward == 0 and _commander.blessing.ward == 0
			and _commander.blessing.dealt_mult() == 1.0, "after its time both are gone")
	await _fresh([HEALER], Vector3(30, 0, 0))
	_squad.allies[0].cast(1)
	await _wait(0.1)
	assert_true(_commander.blessing.ward == 0 and _squad.allies[0].blessing.ward > 0, "one outside gets nothing")
	await _fresh([HEALER])
	await _wait(0.5)
	assert_true(_cast.is_empty(), "with nobody to fight it is saved")
	_grunt(Vector3(5, 0, 0))
	await _wait(1.0)
	assert_true(_cast == [&"ally_blessing"], "by itself it comes with an enemy in reach (%s)" % [_cast])


## HP a hit of 100 from someone takes off a unit.
func _blow_of(who: Node, unit: Enemy) -> int:
	return unit.take_damage(DamageInfo.outgoing(100.0, 1.0, Enums.DamageType.PHYSICAL, who))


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
	for entry: Array in [[MAGE, 1, false], [MAGE, 1, true], [MAGE, 2, false], [MAGE, 2, true]]:
		var units := await _throw(entry[0], entry[1], spots)
		var skill := _squad.allies[0].data.skill_at(entry[1])
		var icy: bool = entry[2]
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


func test_pierce() -> void:
	print("\n--- The piercing arrow ---")
	# One near to the side, three in a row, one past its range.
	var units := await _throw(ARCHER, 1, [Vector3(0, 0, 3), Vector3(5, 0, 0), Vector3(8, 0, 0.3), Vector3(12, 0, -0.3), Vector3(19, 0, 0)])
	var archer := _squad.allies[0]
	var skill := archer.data.skill_at(1)
	assert_true(archer.aim_dir.dot(Vector3.RIGHT) > 0.99, "it aims along the row, not at the nearest one (%s)" % archer.aim_dir)
	await _wait(PierceArrowSkill.DRAW_TIME - 0.15)
	assert_true(units.all(func(unit: Enemy) -> bool: return _lost(unit) == 0), "nobody is hit while it draws")
	await _wait(0.8)
	var want := archer.get_attack() * skill.get_value(&"damage", 1) / 100.0
	assert_true([1, 2, 3].all(func(i: int) -> bool: return absf(_lost(units[i]) - want) <= 1.0),
			"each in the row is hit once (%d, %d, %d of %d)" % [_lost(units[1]), _lost(units[2]), _lost(units[3]), want])
	assert_true(_lost(units[0]) == 0 and _lost(units[4]) == 0, "one beside the line and one past its range are not")
	await _wait(0.6)
	assert_true(get_tree().get_nodes_in_group(TimedSkill.GROUP).is_empty(), "then it is gone")
	units = await _throw(ARCHER, 1, [Vector3(5, 0, 0)])
	await _wait(0.2)
	_squad.allies[0].take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL))
	await _wait(1.2)
	assert_true(_lost(units[0]) == 0, "an Archer struck down while it draws shoots nothing")
	archer = await _fresh([ARCHER])
	archer.set_physics_process(false)
	var bat := _grunt(Vector3(5, 0, 0))
	bat.data = bat.data.duplicate()
	bat.data.is_flying = true
	await _wait(0.05)
	assert_true(not archer.is_worth_casting(1, bat, 5.0), "it is not spent on one that flies")


func test_hawk_eye() -> void:
	print("\n--- The hawk eye ---")
	var archer := await _fresh([ARCHER])
	archer.set_physics_process(false)
	var skill := archer.data.skill_at(2)
	var unit := _grunt(Vector3(6, 0, 0))
	unit.data = unit.data.duplicate()
	unit.data.move_speed = 0.01
	var plain := _blow_of(archer, unit)
	archer.cast(2)
	await _wait(0.1)
	assert_true(absf(_blow_of(archer, unit) - plain * (1.0 + skill.get_value(&"damage_bonus", 1))) <= 1.0,
			"it hits much harder (%d, then %d)" % [plain, _blow_of(archer, unit)])
	archer._cooldowns.assign([10.0, 10.0, 10.0])
	archer._tick(1.0)
	assert_true(is_equal_approx(archer.cooldown_left(0), 8.0) and is_equal_approx(archer.cooldown_left(1), 8.0) and is_equal_approx(archer.cooldown_left(2), 9.0),
			"its other two skills are ready twice as fast, itself not")
	for index in 2:
		archer.health.restore_state(1, archer.health.max_hp, 0.0)
		var hp := unit.health.hp
		archer.cast(index)
		await _wait(1.0 if index == 0 else 1.3)
		var gained := archer.health.get_precise_hp() - 1.0
		var want := minf((hp - unit.health.hp) * skill.get_value(&"lifesteal", 1), archer.health.max_hp - 1.0)
		assert_true(gained > 0.0 and absf(gained - want) < 1.0, "%s gives HP back (%.0f for %d damage)" % [tr(archer.data.skill_at(index).name_key), gained, hp - unit.health.hp])
	await _wait(skill.get_value(&"duration", 1))
	assert_true(archer.power == 1.0 and archer.lifesteal == 0.0 and archer.recharge == 1.0 and _blow_of(archer, unit) == plain, "after its time all of it is gone")
	archer = await _fresh([ARCHER])
	_grunt(Vector3(6, 0, 0))
	await _wait(3.0)
	assert_true(not _cast.is_empty() and _cast[0] == &"ally_hawk_eye", "by itself it starts with it, so the other two gain (%s)" % [_cast])


## Cast again before it is over, the end of the first does not take away what the second gives.
func test_cast_again() -> void:
	print("\n--- Cast again while it runs ---")
	for entry: Array in [[HEALER, 1], [ARCHER, 2]]:
		var hero := await _fresh([entry[0]])
		hero.set_physics_process(false)
		var time := hero.data.skill_at(entry[1]).get_value(&"duration", 1)
		var gives := func() -> bool: return hero.get_buff_dealt_mult(false) > 1.0
		hero.cast(entry[1])
		await _wait(time - 1.0)
		hero.cast(entry[1])
		await _wait(2.0)
		assert_true(gives.call(), "%s: the second goes on" % tr(hero.data.skill_at(entry[1]).name_key))
		await _wait(time)
		assert_true(not gives.call(), "and ends in its turn")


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


func test_undying_light() -> void:
	print("\n--- The undying light ---")
	var healer := await _fresh([HEALER, TANKER], Vector3(3, 0, 0))
	var tanker := _squad.allies[1]
	tanker.global_position = Vector3(0, 0, 3)
	for ally in _squad.allies:
		ally.set_physics_process(false)
	var near := _grunt(Vector3(5, 0, 2))
	var far := _grunt(Vector3(0, 0, -12))
	var skill := healer.data.skill_at(2)
	var hero := _commander.health as HealthComponent
	healer.cast(2)
	await _wait(0.2)
	var light := get_tree().get_nodes_in_group(TimedSkill.GROUP).filter(func(node: Node) -> bool: return node is UndyingLightSkill)[0] as UndyingLightSkill
	hero.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	assert_true(hero.hp == hero.max_hp - 10 and light.gathered == 10, "a blow still takes HP, and is gathered (%d)" % light.gathered)
	_strike_down(tanker)
	hero.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL))
	hero.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL))
	assert_true(tanker.health.hp == 1 and not tanker.is_dead and hero.hp == 1 and not _commander.is_dead, "no blow takes the last HP of an ally or the commander")
	assert_true(light.bonus() == skill.get_value(&"bonus_cap", 1) and _lost(near) == 0, "what it gathers counts up to the cap, and nothing is hit yet")
	await _wait(skill.get_value(&"duration", 1))
	var share := skill.get_value(&"heal_share", 1)
	assert_true(absi(hero.hp - roundi(1 + hero.max_hp * share)) <= 1 and absi(tanker.health.hp - roundi(1 + tanker.health.max_hp * share)) <= 1,
			"the burst gives each a share of their own full HP (%d, %d)" % [hero.hp, tanker.health.hp])
	var want := healer.get_attack() * (skill.get_value(&"damage", 1) + skill.get_value(&"bonus_cap", 1)) / 100.0
	assert_true(absf(_lost(near) - want) <= 1.0 and _lost(far) == 0, "it hits those in the circle with the gathered damage on top (%d of %d)" % [_lost(near), want])
	_strike_down(tanker)
	assert_true(tanker.is_dead and not hero.undying, "after it a blow kills again")

	healer = await _fresh([HEALER, TANKER])
	tanker = _squad.allies[1]
	for ally in _squad.allies:
		ally.set_physics_process(false)
	near = _grunt(Vector3(5, 0, 0))
	healer.cast(2)
	await _wait(0.2)
	tanker.global_position = Vector3(0, 0, 9)
	await _wait(0.1)
	_strike_down(tanker)
	assert_true(tanker.is_dead, "one who leaves the circle is not kept alive")
	await _wait(1.0)
	healer.cast(2)
	await _wait(0.2)
	assert_true(healer.health.undying, "cast again the new one holds on")
	await _wait(skill.get_value(&"duration", 1))
	want = healer.get_attack() * skill.get_value(&"damage", 1) / 100.0
	assert_true(absf(_lost(near) - want) <= 1.0, "with nothing gathered it deals its own damage, once (%d of %d)" % [_lost(near), want])


func test_undying_by_itself() -> void:
	print("\n--- The undying light by itself ---")
	var healer := await _fresh([HEALER], Vector3(3, 0, 0))
	var hero := _commander.health as HealthComponent
	hero.restore_state(hero.max_hp * 0.3, hero.max_hp, 0.0)
	await _wait(0.5)
	assert_true(not _cast.has(&"ally_undying_light"), "without an enemy it waits")
	healer = await _fresh([HEALER], Vector3(3, 0, 0))
	_grunt(Vector3(5, 0, 0))
	hero.restore_state(hero.max_hp * 0.6, hero.max_hp, 0.0)
	await _wait(0.5)
	assert_true(not _cast.has(&"ally_undying_light"), "as it does while no one is badly hurt")
	healer = await _fresh([HEALER], Vector3(3, 0, 0))
	_grunt(Vector3(5, 0, 0))
	hero.restore_state(hero.max_hp * 0.3, hero.max_hp, 0.0)
	await _wait(0.5)
	assert_true(not _cast.is_empty() and _cast[0] == &"ally_undying_light", "with both it comes before the healing circle (%s)" % [_cast])
	healer.set_level(9)
	assert_true(not healer.can_cast(2), "below level 10 it is not open")


func test_maelstrom() -> void:
	print("\n--- The maelstrom ---")
	var units := await _throw(TANKER, 2, [Vector3(6, 0, 0), Vector3(0, 0, 5), Vector3(-4, 0, -3), Vector3(0, 0, -12)])
	var tanker := _squad.allies[0]
	var skill := tanker.data.skill_at(2)
	var hp := tanker.health.hp
	tanker.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL))
	assert_true(hp - tanker.health.hp == 20 and not tanker.apply_stun(1.0), "braced it takes half a blow and cannot be stunned (%d of 40)" % (hp - tanker.health.hp))
	await _wait(1.0)
	assert_true(_flat(units[0].global_position, Vector3.ZERO) < 4.5 and units[0].current_state != Enums.EnemyState.STAGGER, "they are dragged in bit by bit, not stunned yet")
	await _wait(skill.get_value(&"duration", 1) - 0.9)
	var inside := units.slice(0, 3)
	assert_true(inside.all(func(unit: Enemy) -> bool: return _flat(unit.global_position, Vector3.ZERO) < 2.6),
			"at the end they stand round it (%s)" % [inside.map(func(unit: Enemy) -> float: return snappedf(_flat(unit.global_position, Vector3.ZERO), 0.1))])
	assert_true(inside.all(func(unit: Enemy) -> bool: return unit.current_state == Enums.EnemyState.STAGGER), "and the stamp stuns them")
	var want := tanker.get_attack() * skill.get_value(&"damage", 1) / 100.0
	assert_true(inside.all(func(unit: Enemy) -> bool: return absf(_lost(unit) - want) <= MaelstromSkill.HITS), "its parts add up to its damage (%d of %d)" % [_lost(units[0]), want])
	assert_true(_lost(units[3]) == 0 and _flat(units[3].global_position, Vector3(0, 0, -12)) < 1.0, "one outside is left alone")
	assert_true(tanker.braced == 1.0, "after the stamp it is no longer braced")
	await _wait(0.6)
	assert_true(get_tree().get_nodes_in_group(TimedSkill.GROUP).is_empty(), "then it is gone")
	units = await _throw(TANKER, 2, [Vector3(4, 0, 0)])
	tanker = _squad.allies[0]
	await _wait(0.5)
	_strike_down(tanker)
	await _wait(2.5)
	assert_true(units[0].current_state != Enums.EnemyState.STAGGER and tanker.braced == 1.0, "struck down in it, it does not stamp")


func test_maelstrom_by_itself() -> void:
	print("\n--- When the Tanker casts the maelstrom ---")
	var tanker := await _fresh([TANKER])
	for z in 3:
		_grunt(Vector3(3, 0, z - 1))
	await _wait(3.0)
	assert_true(not _cast.has(&"ally_maelstrom"), "three are not worth it")
	_grunt(Vector3(-3, 0, 0))
	await _wait(2.0)
	assert_true(_cast.has(&"ally_maelstrom"), "four are (%s)" % [_cast])
	tanker.set_level(9)
	assert_true(not tanker.can_cast(2), "below level 10 it is not open")
