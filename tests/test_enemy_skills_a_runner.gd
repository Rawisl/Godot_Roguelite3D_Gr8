extends Node3D
## Runner for the skills of the Grunt, the Archer, the Sniper and the Assassin.
## Units run with physics off; the state step and the walking are done by hand.

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const ARCHER_SCENE: PackedScene = preload("res://entities/enemy/archer.tscn")
const SNIPER_SCENE: PackedScene = preload("res://entities/enemy/sniper.tscn")
const ASSASSIN_SCENE: PackedScene = preload("res://entities/enemy/assassin.tscn")
const MINER_SCENE: PackedScene = preload("res://levels/cave/enemies/units/miner.tscn")
const FROST_ARCHER_SCENE: PackedScene = preload("res://levels/cave/enemies/units/frost_archer.tscn")
const STEP := 0.05
const OBJECTS := &"enemy_skill_object"

var passes: int = 0
var fails: int = 0
var _warned: Array[StringName] = []
var _cancelled: Array[StringName] = []


class Hero extends Node3D:
	var health := HealthComponent.new()
	var is_dodging := false
	var hits: Array[DamageInfo] = []

	func _init() -> void:
		health.max_hp = 1000
		add_child(health)
		add_to_group(&"commander")

	func take_damage(info: DamageInfo) -> void:
		if not is_dodging:
			hits.append(info)


func _ready() -> void:
	# The chance of using a skill has cases of its own in test_enemy_skill_base_runner.
	GameConfig.enemy_skill_chance = 1.0
	GameConfig.enemy_skill_hesitation = Vector2.ZERO
	EventBus.telegraph_started.connect(func(kind: StringName, _p: Vector3, _r: float, _d: float) -> void:
		_warned.append(kind))
	EventBus.melee_telegraph_started.connect(
		func(kind: StringName, _o: Vector3, _f: Vector3, _r: float, _a: float, _w: float, _d: float) -> void:
			_warned.append(kind))
	EventBus.telegraph_cancelled.connect(func(kind: StringName, _p: Vector3) -> void:
		_cancelled.append(kind))
	test_who_has_a_skill()
	test_grunt_blows_in_order()
	test_grunt_blows_can_be_dodged()
	test_skill_waits_for_the_swing()
	test_skills_have_a_motion()
	test_skills_are_heard()
	test_arrow_rain_stays_put()
	test_arrow_rain_and_the_archer()
	test_sniper_locks_its_aim()
	test_sniper_pushed_mid_aim()
	test_clip_outlasts_a_state_change()
	test_assassin_stealth()
	test_assassin_dashes()
	test_assassin_skill_ends()
	test_cut_short_leaves_nothing()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		print("  [FAIL] %s" % test_name)


func _hero(at: Vector3) -> Hero:
	var hero := Hero.new()
	add_child(hero)
	hero.global_position = at
	return hero


## A unit at the origin, ready to use its skill on the hero.
func _unit(scene: PackedScene, elite: bool, hero: Node3D) -> SkillEnemy:
	var unit := scene.instantiate() as SkillEnemy
	add_child(unit)
	unit.set_physics_process(false)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.is_elite = elite
	unit.skill_cooldown = 0.0
	unit.set_target(hero)
	unit.change_state(Enums.EnemyState.CHASE)
	_warned.clear()
	_cancelled.clear()
	return unit


func _step(unit: SkillEnemy) -> void:
	unit._update_state(STEP)
	unit.global_position += Vector3(unit.velocity.x, 0.0, unit.velocity.z) * STEP


## Steps until the skill ends; false when it does not within ten seconds.
func _run_skill(unit: SkillEnemy) -> bool:
	for i in 200:
		if unit.skill == &"":
			return true
		_step(unit)
	return false


func _objects() -> Array:
	return get_tree().get_nodes_in_group(OBJECTS).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())


func _clear(nodes: Array) -> void:
	for node: Node in nodes:
		node.free()
	for node in get_tree().get_nodes_in_group(OBJECTS):
		node.free()


func test_who_has_a_skill() -> void:
	var hero := _hero(Vector3(0, 0, 2))
	for scene: PackedScene in [GRUNT_SCENE, ARCHER_SCENE, SNIPER_SCENE]:
		var unit := _unit(scene, false, hero)
		unit._update_state(STEP)
		assert_true(unit.skill == &"", "A normal %s starts no skill" % unit.data.id)
		unit.free()
	for scene: PackedScene in [MINER_SCENE, FROST_ARCHER_SCENE]:
		var unit := _unit(scene, true, hero)
		for i in 5:
			unit._update_state(STEP)
		# What they can do of their own is in test_cave_elite_skills_runner.
		assert_true(not unit.has_skill() and not unit.skill in [&"blade_combo", &"arrow_rain"],
				"An elite %s has none of the arena's skills" % unit.data.id)
		unit.free()
	_clear([hero])


func test_grunt_blows_in_order() -> void:
	var hero := _hero(Vector3(0, 0, 2))
	var grunt := _unit(GRUNT_SCENE, true, hero)
	var numbers := grunt.data.skill as GruntSkillData
	grunt._update_state(STEP)
	assert_true(grunt.skill != &"" and _warned == [&"grunt_slash"], "The elite Grunt warns of the slash first")
	assert_true(_run_skill(grunt), "The Grunt's skill ends")
	assert_true(_warned == [&"grunt_slash", &"grunt_stab"], "Then of the stab")
	assert_true(hero.hits.size() == 2
			and hero.hits[0].amount == roundi(grunt.hit_damage() * numbers.slash_damage)
			and hero.hits[1].amount == roundi(grunt.hit_damage() * numbers.stab_damage), "Both blows land, slash then stab")
	assert_true(is_equal_approx(grunt.skill_cooldown, numbers.cooldown), "It cools down")
	_clear([grunt, hero])


## The clip of a plain swing plays out before a skill that is ready starts.
func test_skill_waits_for_the_swing() -> void:
	var hero := _hero(Vector3(0, 0, 1.5))
	var grunt := _unit(GRUNT_SCENE, true, hero)
	grunt.skill_cooldown = 99.0
	grunt.change_state(Enums.EnemyState.ATTACK)
	while not grunt.is_attacking_active:
		_step(grunt)
	grunt.skill_cooldown = 0.0
	_step(grunt)
	assert_true(grunt.skill == &"" and grunt.is_attacking_active, "The swing that landed plays on")
	var waited := 0.0
	while grunt.skill == &"" and waited < 2.0:
		_step(grunt)
		waited += STEP
	var rest := grunt.anim_player.get_animation(grunt.data.anim_attack).length - grunt.data.anim_attack_hit_time
	assert_true(grunt.skill != &"" and waited >= rest - STEP * 2.0, "Then the skill starts")
	_clear([grunt, hero])


## No skill is cast walking or standing about: a clip of its own plays from the first moment.
func test_skills_have_a_motion() -> void:
	var hero := _hero(Vector3(0, 0, 2.5))
	for id: String in ["grunt", "archer", "sniper", "assassin", "suicide_squad", "captain", "rider", "undead", "brute"]:
		hero.global_position = Vector3(0, 0, 5.0 if id != "grunt" else 2.0)
		var unit := _unit(load("res://entities/enemy/%s.tscn" % id) as PackedScene, true, hero)
		unit.rush_active = false
		for i in 4:
			_step(unit)
		var clip := unit.anim_player.current_animation
		assert_true(unit.skill != &"" and not clip.contains("Idle") and not clip.contains("Walk") and not clip.contains("Run"),
				"%s casts with %s" % [id, clip])
		unit.free()
	_clear([hero])


## Each skill asks for sounds of its own as it starts and as it lands, and the library has them all.
func test_skills_are_heard() -> void:
	var known: Array = (load("res://audio/sfx_library.tres") as SfxLibrary).entries.map(func(e: SfxEntry) -> StringName: return e.id)
	var heard: Array[StringName] = []
	var on_sound := func(id: StringName, _at: Vector3, _priority: int) -> void: heard.append(id)
	EventBus.sfx_requested.connect(on_sound)
	var wanted := {
		"grunt": [&"grunt_windup", &"grunt_slash", &"grunt_stab"], "archer": [&"archer_draw", &"archer_loose"],
		"sniper": [&"sniper_draw", &"sniper_lock", &"sniper_shot"], "assassin": [&"assassin_gather", &"assassin_dash"],
		"captain": [&"bomb_throw"], "rider": [&"rider_rear", &"rider_charge", &"rider_hit"], "brute": [&"guard_up"],
	}
	for id: String in wanted:
		var hero := _hero(Vector3(0, 0, 5.0 if id != "grunt" else 2.0))
		heard.clear()
		var unit := _unit(load("res://entities/enemy/%s.tscn" % id) as PackedScene, true, hero)
		_step(unit)
		_run_skill(unit)
		var missing: Array = wanted[id].filter(func(sound: StringName) -> bool: return not sound in heard)
		var unknown := heard.filter(func(sound: StringName) -> bool: return not sound in known)
		assert_true(missing.is_empty() and unknown.is_empty(), "%s is heard: missing %s, not in the library %s" % [id, missing, unknown])
		_clear([unit, hero])
	EventBus.sfx_requested.disconnect(on_sound)


func test_grunt_blows_can_be_dodged() -> void:
	for dodged: StringName in [&"grunt_slash", &"grunt_stab"]:
		var hero := _hero(Vector3(0, 0, 2))
		var grunt := _unit(GRUNT_SCENE, true, hero)
		var numbers := grunt.data.skill as GruntSkillData
		grunt._update_state(STEP)
		while grunt.skill != &"":
			hero.is_dodging = _warned.back() == dodged
			_step(grunt)
		var other := numbers.stab_damage if dodged == &"grunt_slash" else numbers.slash_damage
		assert_true(hero.hits.size() == 1 and hero.hits[0].amount == roundi(grunt.hit_damage() * other),
				"%s can be dodged on its own" % dodged)
		_clear([grunt, hero])


func _loose(archer: SkillEnemy) -> Node3D:
	for i in 40:
		if not _objects().is_empty():
			break
		_step(archer)
	var rain := _objects()[0] as Node3D
	rain.set_physics_process(false)
	return rain


func test_arrow_rain_stays_put() -> void:
	var start := Vector3(0, 0, 6)
	var hero := _hero(start)
	var archer := _unit(ARCHER_SCENE, true, hero)
	var numbers := archer.data.skill as ArcherSkillData
	archer._update_state(STEP)
	assert_true(archer.skill != &"" and _warned == [&"arrow_rain"], "The elite Archer warns with a circle")
	hero.global_position = Vector3(8, 0, 6)
	var rain := _loose(archer)
	assert_true(rain.global_position.is_equal_approx(start), "The circle stays where the commander stood")
	assert_true(_run_skill(archer) and _cancelled.is_empty(), "The warning is left to run its time")
	rain.call(&"tick", (rain.get(&"delay") as float) + 0.01)
	assert_true(hero.hits.is_empty(), "Out of the circle nothing hits")
	hero.global_position = start
	for i in ceili(numbers.duration / STEP) + 2:
		if not rain.is_queued_for_deletion():
			rain.call(&"tick", STEP)
	assert_true(hero.hits.size() == numbers.ticks - 1
			and hero.hits[0].amount == maxi(1, roundi(archer.hit_damage() * numbers.tick_damage)),
			"Inside it the later ticks hit")
	assert_true(rain.is_queued_for_deletion(), "The rain goes away")
	_clear([archer, hero])


func test_arrow_rain_and_the_archer() -> void:
	var hero := _hero(Vector3(0, 0, 6))
	var archer := _unit(ARCHER_SCENE, true, hero)
	var numbers := archer.data.skill as ArcherSkillData
	archer._update_state(STEP)
	var rain := _loose(archer)
	var delay: float = rain.get(&"delay")
	archer.free()
	assert_true(_cancelled.is_empty() and is_instance_valid(rain), "Loosed arrows fall though the archer is gone")
	rain.call(&"tick", delay - 0.01)
	assert_true(hero.hits.is_empty(), "Nothing hits before the warning ends")
	for i in ceili(numbers.duration / STEP) + 2:
		if not rain.is_queued_for_deletion():
			rain.call(&"tick", STEP)
	assert_true(hero.hits.size() == numbers.ticks, "Every tick hits a commander who stays")
	_clear([hero])

	hero = _hero(Vector3(0, 0, 6))
	archer = _unit(ARCHER_SCENE, true, hero)
	archer._update_state(STEP)
	archer.change_state(Enums.EnemyState.STAGGER)
	assert_true(_cancelled == [&"arrow_rain"] and _objects().is_empty(), "Cut short before loosing: no rain, no warning")
	_clear([archer, hero])


func test_sniper_locks_its_aim() -> void:
	var hero := _hero(Vector3(0, 0, 10))
	var sniper := _unit(SNIPER_SCENE, true, hero)
	var numbers := sniper.data.skill as SniperSkillData
	sniper._update_state(STEP)
	assert_true(sniper.skill != &"" and _objects().is_empty() and _warned == [&"sniper_shot"], "The strip alone shows the aim")
	var turned: Array[Vector3] = []
	var on_turned := func(_kind: StringName, _at: Vector3, forward: Vector3) -> void: turned.append(forward)
	EventBus.telegraph_turned.connect(on_turned)
	hero.global_position = Vector3(6, 0, 8)
	sniper._update_state(STEP)
	assert_true(sniper._facing().is_equal_approx(hero.global_position.normalized()), "The aim follows the commander")
	assert_true(turned.back().is_equal_approx(sniper._facing()), "And the strip turns with it")
	while not sniper.get(&"_locked"):
		_step(sniper)
	var locked: Vector3 = sniper.get(&"_aim")
	assert_true(_warned == [&"sniper_shot"] and locked.is_equal_approx(hero.global_position.normalized()),
			"Then the direction locks")
	turned.clear()
	hero.global_position = Vector3(-6, 0, 8)
	for i in 5:
		_step(sniper)
	EventBus.telegraph_turned.disconnect(on_turned)
	assert_true(turned.is_empty() and (sniper.get(&"_aim") as Vector3).is_equal_approx(locked) and sniper._facing().is_equal_approx(locked),
			"The locked direction does not change")
	assert_true(_run_skill(sniper) and hero.hits.is_empty(), "A commander off the line is missed")
	_clear([sniper, hero])

	hero = _hero(Vector3(0, 0, 10))
	sniper = _unit(SNIPER_SCENE, true, hero)
	sniper._update_state(STEP)
	assert_true(_run_skill(sniper) and hero.hits.size() == 1
			and hero.hits[0].amount == roundi(sniper.hit_damage() * numbers.damage), "One on the line is shot")
	var left := _objects()
	assert_true(left.size() == 1, "Only the tracer is left")
	left[0].call(&"tick", 1.0)
	assert_true(_objects().is_empty(), "And it goes")
	_clear([sniper, hero])


func test_sniper_pushed_mid_aim() -> void:
	var hero := _hero(Vector3(0, 0, 10))
	var sniper := _unit(SNIPER_SCENE, true, hero)
	sniper._update_state(STEP)
	while not sniper.get(&"_locked"):
		_step(sniper)
	sniper.global_position.x += 3.0
	assert_true(_run_skill(sniper) and hero.hits.size() == 1, "Pushed aside, it still shoots along the strip it showed")
	_clear([sniper, hero])


func test_clip_outlasts_a_state_change() -> void:
	var hero := _hero(Vector3(0, 0, 2))
	var grunt := _unit(GRUNT_SCENE, true, hero)
	grunt._update_state(STEP)
	var clip: String = grunt.anim_player.current_animation
	grunt.change_state(Enums.EnemyState.CHASE)
	assert_true(grunt.skill != &"" and not clip.is_empty() and grunt.anim_player.current_animation == clip,
			"Turning on the commander mid-cast does not replace the clip of the skill")
	_clear([grunt, hero])


func test_assassin_stealth() -> void:
	var hero := _hero(Vector3(0, 0, 8))
	var assassin := _unit(ASSASSIN_SCENE, false, hero)
	var model := assassin.get_node(^"Model").get_child(0)
	var hidden := assassin.data.stealth_opacity
	assert_true(assassin.is_hidden_from_towers() and is_equal_approx(model.call(&"get_opacity"), hidden),
			"Beyond 6 m it is hidden, to the eye and to towers")
	hero.global_position = Vector3(0, 0, 5.5)
	model.call(&"_process", 0.1)
	var midway: float = model.call(&"get_opacity")
	model.call(&"_process", 1.0)
	assert_true(not assassin.is_hidden_from_towers() and midway > hidden and midway < 1.0
			and is_equal_approx(model.call(&"get_opacity"), 1.0), "Within 6 m it fades in and towers see it")
	hero.global_position = Vector3(0, 0, 6.5)
	model.call(&"_process", 1.0)
	assert_true(assassin.is_hidden_from_towers() and is_equal_approx(model.call(&"get_opacity"), hidden),
			"Past 6 m again it fades out")
	# Any blow that lands, on a wall as on the commander, ends its stealth for good.
	hero.global_position = Vector3(0, 0, 40)
	var wall := _hero(assassin.global_position + Vector3(0, 0, 0.8))
	wall.remove_from_group(&"commander")
	wall.add_to_group(&"fortress")
	assassin.current_target = wall
	assassin._execute_melee_strike()
	model.call(&"_process", 1.0)
	assert_true(assassin.has_struck and not assassin.is_hidden_from_towers() and is_equal_approx(model.call(&"get_opacity"), 1.0),
			"Once it hits a structure it stays in the open, far from the commander too")
	_clear([assassin, wall])
	var cutter := _unit(ASSASSIN_SCENE, false, hero)
	hero.global_position = cutter.global_position + Vector3(0, 0, 2)
	cutter._origin = cutter.global_position
	cutter._way = Vector3(0, 0, 1)
	cutter._cut(0.0)
	assert_true(not cutter.has_struck, "A dash that has not reached anyone leaves it its stealth")
	cutter._cut(3.0)
	hero.global_position = Vector3(0, 0, 40)
	assert_true(cutter.has_struck and not cutter.is_in_stealth(), "The dash that cuts the commander ends it")
	_clear([cutter, hero])


func test_assassin_dashes() -> void:
	for elite: bool in [false, true]:
		var hero := _hero(Vector3(0, 0, 4))
		var assassin := _unit(ASSASSIN_SCENE, elite, hero)
		var numbers := assassin.data.skill as AssassinSkillData
		assassin.release_commander_aggro()
		assassin._update_state(STEP)
		assert_true(assassin.skill != &"", "It dashes at a commander it is not after")
		var count := numbers.elite_dashes if elite else 1
		var mult := numbers.elite_damage if elite else numbers.damage
		assert_true(_run_skill(assassin) and _warned.count(&"assassin_dash") == count,
				"%d dash(es) when elite is %s" % [count, elite])
		assert_true(hero.hits.size() == count and hero.hits[0].amount == roundi(assassin.hit_damage() * mult),
				"Each cuts once on its way through")
		if not elite:
			assert_true(is_equal_approx(assassin.global_position.z, numbers.dash_length), "It ends past the commander")
		_clear([assassin, hero])


func test_assassin_skill_ends() -> void:
	var hero := _hero(Vector3(0, 0, 4))
	var assassin := _unit(ASSASSIN_SCENE, true, hero)
	assassin._update_state(STEP)
	hero.health.hp = 0
	assert_true(_run_skill(assassin) and hero.hits.is_empty(), "It ends when the commander dies")
	hero.health.hp = 100
	assassin.skill_cooldown = 0.0
	hero.global_position = assassin.global_position + Vector3(0, 0, 4)
	assassin._update_state(STEP)
	assert_true(assassin.skill != &"", "Another starts")
	hero.free()
	assert_true(_run_skill(assassin), "It ends when the commander is gone")
	_clear([assassin])


func test_cut_short_leaves_nothing() -> void:
	var cases := {GRUNT_SCENE: [&"grunt_slash", 2.0], SNIPER_SCENE: [&"sniper_shot", 10.0],
			ASSASSIN_SCENE: [&"assassin_dash", 4.0]}
	for scene: PackedScene in cases:
		var kind: StringName = cases[scene][0]
		for removed: bool in [false, true]:
			var hero := _hero(Vector3(0, 0, cases[scene][1]))
			var unit := _unit(scene, true, hero)
			unit._update_state(STEP)
			while _warned.is_empty():
				_step(unit)
			if removed:
				unit.free()
			else:
				unit.change_state(Enums.EnemyState.STAGGER)
				unit.free()
			assert_true(_cancelled == [kind] and _objects().is_empty(),
					"%s: nothing left after %s" % [kind, "removal" if removed else "a stagger"])
			_clear([hero])
	var hero := _hero(Vector3(0, 0, 10))
	var sniper := _unit(SNIPER_SCENE, true, hero)
	sniper._update_state(STEP)
	sniper.change_state(Enums.EnemyState.STAGGER)
	assert_true(sniper.skill == &"" and _objects().is_empty(), "A stagger takes the thin aim away")
	_clear([sniper, hero])
