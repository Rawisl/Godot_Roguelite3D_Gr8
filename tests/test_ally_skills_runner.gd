extends Node3D
## Run headless: godot --headless res://tests/test_ally_skills_runner.tscn
## The skills of the Healer (the healing circle and the pushing wave) and of the Tanker (the taunt and the leap), and when
## a hero casts them by itself. Nothing is written to disk.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const HEALER := &"ally_healer"
const TANKER := &"ally_tanker"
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
	for id: StringName in [HEALER, TANKER]:
		var hero := AllyRoster.find(id)
		for index in 2:
			var skill := hero.skill_at(index)
			var about := SkillText.description(skill)
			assert_true(skill.icon != null and tr(skill.name_key) != String(skill.name_key) and not about.contains("{") and about != "",
					"%s: %s" % [tr(skill.name_key), about])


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
