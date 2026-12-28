extends Node
## Runner for what the skills of the arena's units share: who may use one, the limit on casters, the
## shapes of the blows, the one-hit ward and stealth that ends near the commander.
## Units run with physics off; the state step is called by hand.

const ENEMY_SCENE: PackedScene = preload("res://entities/enemy/enemy.tscn")
const STEP := 0.05

var passes: int = 0
var fails: int = 0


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


class Caster extends SkillEnemy:
	func _try_skill() -> void:
		start_skill(&"test")

	func _tick_skill(_delta: float) -> void:
		if skill_time >= 0.5:
			end_skill(data.skill.cooldown)


func _ready() -> void:
	var chance := GameConfig.enemy_skill_chance
	GameConfig.enemy_skill_chance = 1.0
	# The cases below are about who casts and what, not when: no holding back but in its own case.
	var hesitation := GameConfig.enemy_skill_hesitation
	GameConfig.enemy_skill_hesitation = Vector2.ZERO
	test_who_may_cast()
	test_caster_limit()
	test_shapes()
	test_hurt_commander()
	test_ward()
	test_stealth()
	test_swing_warning()
	test_elite_size()
	test_frenzy_kept()
	test_cull_ends_the_skill()
	GameConfig.enemy_skill_chance = chance
	test_skill_chance()
	test_skill_scan()
	test_skill_out_of_range_is_not_rolled()
	test_always_used_skills()
	GameConfig.enemy_skill_hesitation = hesitation
	test_skill_hesitation()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		print("  [FAIL] %s" % test_name)


func _hero(at := Vector3.ZERO) -> Hero:
	var hero := Hero.new()
	add_child(hero)
	hero.global_position = at
	return hero


func _caster(skill: EnemySkillData, elite: bool, hero: Node3D) -> Caster:
	var unit := ENEMY_SCENE.instantiate()
	unit.set_script(Caster)
	var data := EnemyData.new()
	data.skill = skill
	unit.set(&"data", data)
	add_child(unit)
	unit.set_physics_process(false)
	unit.set(&"spawn_grace", false)
	unit.set(&"is_in_spawn_zone", false)
	unit.set(&"is_elite", elite)
	unit.set(&"skill_cooldown", 0.0)
	(unit as Node3D).global_position = Vector3(4, 0, 0)
	unit.call(&"set_target", hero)
	unit.call(&"change_state", Enums.EnemyState.CHASE)
	return unit as Caster


func _skill() -> EnemySkillData:
	var skill := EnemySkillData.new()
	skill.cooldown = 6.0
	skill.cast_range = 5.0
	return skill


func test_who_may_cast() -> void:
	var hero := _hero()
	var for_elites := _skill()
	for_elites.elite_only = true
	var normal := _caster(for_elites, false, hero)
	normal._update_state(STEP)
	assert_true(normal.skill == &"", "A normal unit has no elite skill")
	var elite := _caster(for_elites, true, hero)
	elite._update_state(STEP)
	assert_true(elite.skill == &"test", "An elite uses it")
	for i in 11:
		elite._update_state(STEP)
	assert_true(elite.skill == &"" and is_equal_approx(elite.skill_cooldown, for_elites.cooldown), "It ends and cools down")
	var common := _caster(_skill(), false, hero)
	common._update_state(STEP)
	assert_true(common.skill == &"test", "A skill for all is used by a normal unit")
	common.change_state(Enums.EnemyState.STAGGER)
	assert_true(common.skill == &"" and not common.is_in_group(SkillEnemy.CASTER_GROUP), "A stagger cuts it short and frees its place")
	var run_state := RunState.new()
	run_state.add_to_group(&"run_state")
	add_child(run_state)
	run_state.is_tutorial = true
	assert_true(not elite.has_skill() and common.has_skill(), "No elite skill in the tutorial")
	for node: Node in [normal, elite, common, run_state, hero]:
		node.free()


func test_caster_limit() -> void:
	var hero := _hero()
	var units: Array[Caster] = []
	for i in GameConfig.enemy_skill_max_casters + 2:
		units.append(_caster(_skill(), false, hero))
	for unit in units:
		unit._update_state(STEP)
	var casting := units.filter(func(u: Caster) -> bool: return u.skill != &"").size()
	assert_true(casting == GameConfig.enemy_skill_max_casters, "Only %d cast at once" % GameConfig.enemy_skill_max_casters)
	units[0].free()
	units.back()._update_state(STEP)
	assert_true(units.back().skill == &"test", "One gone makes room for another")
	units.remove_at(0)
	for unit in units:
		unit.free()
	hero.free()


func test_skill_chance() -> void:
	var hero := _hero()
	var used := 0
	for i in 400:
		var unit := _caster(_skill(), false, hero)
		unit.hero_rng.seed = hash([i, "skill"])
		unit._update_state(STEP)
		used += 1 if unit.skill != &"" else 0
		unit.free()
	assert_true(is_equal_approx(GameConfig.enemy_skill_chance, 0.7) and used > 250 and used < 310, "About 70%% use their skill (%d of 400)" % used)
	hero.free()


func test_skill_scan() -> void:
	var hero := _hero()
	var chance := GameConfig.enemy_skill_chance
	var unit := _caster(_skill(), false, hero)
	GameConfig.enemy_skill_chance = 0.0
	unit._update_state(STEP)
	assert_true(unit.skill == &"" and is_equal_approx(unit.skill_cooldown, 2.0), "One that does not use it decides again in 2 seconds")
	GameConfig.enemy_skill_chance = 1.0
	var waited := 0.0
	while unit.skill == &"" and waited < 5.0:
		unit.set_target(hero)
		unit._update_state(STEP)
		waited += STEP
	assert_true(absf(waited - GameConfig.enemy_skill_scan_interval) < STEP * 1.5, "Then it does (%.2f s)" % waited)
	GameConfig.enemy_skill_chance = chance
	unit.free()
	hero.free()


## At distances where the skill cannot start nothing is decided yet.
func test_skill_out_of_range_is_not_rolled() -> void:
	var chance := GameConfig.enemy_skill_chance
	GameConfig.enemy_skill_chance = 0.0
	var hero := _hero()
	var unit := _caster(_skill(), false, hero)
	unit.data.skill.min_range = 2.0
	for x: float in [6.0, 1.0]:
		unit.global_position = Vector3(x, 0, 0)
		unit._update_state(STEP)
		assert_true(unit.skill == &"" and is_zero_approx(unit.skill_cooldown), "At %.0f m it has nothing to decide" % x)
	unit.global_position = Vector3(4, 0, 0)
	unit._update_state(STEP)
	assert_true(unit.skill_cooldown > 0.0, "In between it decides")
	GameConfig.enemy_skill_chance = chance
	unit.free()
	hero.free()


## A unit that could use its skill holds back a moment first, and then does.
func test_skill_hesitation() -> void:
	var chance := GameConfig.enemy_skill_chance
	var hesitation := GameConfig.enemy_skill_hesitation
	assert_true(hesitation.x > 0.0 and hesitation.y <= 1.5, "It holds back, and not for long (%s)" % hesitation)
	GameConfig.enemy_skill_chance = 1.0
	var hero := _hero()
	for i in 5:
		var unit := _caster(_skill(), false, hero)
		unit.hero_rng.seed = hash([i, "wait"])
		var waited := 0.0
		while unit.skill == &"" and waited < 3.0:
			unit.set_target(hero)
			unit._update_state(STEP)
			waited += STEP
		assert_true(waited > hesitation.x - STEP and waited < hesitation.y + STEP * 2.0, "Not at once, soon after (%.2f s)" % waited)
		unit.free()
	GameConfig.enemy_skill_chance = chance
	hero.free()


## Fighting for the commander, warding itself or leaping at a building, a unit does not leave it to chance.
func test_always_used_skills() -> void:
	var hero := _hero()
	var unit := _caster(_skill(), false, hero)
	assert_true(unit._rolls_for_skill(), "A unit against the commander decides")
	unit.is_ally = true
	assert_true(not unit._rolls_for_skill(), "One on their side does not")
	unit.free()
	var knight := (load("res://entities/enemy/knight.tscn") as PackedScene).instantiate() as SkillEnemy
	add_child(knight)
	assert_true(not knight._rolls_for_skill(), "The Knight's ward always comes")
	knight.free()
	var squad := (load("res://entities/enemy/suicide_squad.tscn") as PackedScene).instantiate() as SkillEnemy
	add_child(squad)
	squad.set_physics_process(false)
	squad.current_target = hero
	assert_true(squad._rolls_for_skill(), "The Bomber decides on a leap at the commander")
	var tower := Node3D.new()
	add_child(tower)
	squad.current_target = tower
	assert_true(not squad._rolls_for_skill(), "And never on one at a building")
	squad.free()
	tower.free()
	hero.free()


func test_shapes() -> void:
	var ahead := Vector3.BACK
	assert_true(SkillEnemy.in_cone(Vector3(0, 0, 2), ahead, 2.5, 90.0), "In front is in the cone")
	assert_true(not SkillEnemy.in_cone(Vector3(2, 0, 0.5), ahead, 2.5, 90.0), "To the side is not")
	assert_true(not SkillEnemy.in_cone(Vector3(0, 0, 3), ahead, 2.5, 90.0), "Nor out of reach")
	assert_true(SkillEnemy.in_strip(Vector3(0.9, 0, 7), ahead, 8.0, 2.0), "On the strip")
	assert_true(not SkillEnemy.in_strip(Vector3(1.1, 0, 7), ahead, 8.0, 2.0), "Beside the strip")
	assert_true(not SkillEnemy.in_strip(Vector3(0, 0, -1), ahead, 8.0, 2.0), "Behind the strip")


func test_hurt_commander() -> void:
	var hero := _hero()
	assert_true(SkillEnemy.hurt_commander(hero, 7, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.RIGHT)
			and hero.hits.size() == 1 and hero.hits[0].amount == 7, "A hit lands with no source left")
	hero.is_dodging = true
	assert_true(not SkillEnemy.hurt_commander(hero, 7, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.RIGHT)
			and hero.hits.size() == 1, "A dodge makes it a miss")
	hero.free()


func test_ward() -> void:
	var hero := _hero()
	var unit := _caster(null, false, hero)
	var full := unit.health.hp
	var changes: Array[bool] = []
	unit.ward_changed.connect(func(on: bool) -> void: changes.append(on))
	unit.grant_ward()
	unit.grant_ward()
	unit.take_damage(DamageInfo.outgoing(3.0, 1.0, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.ZERO, true))
	assert_true(unit.has_ward and unit.health.hp < full, "Burning goes through the ward and leaves it")
	var before := unit.health.hp
	unit.take_damage(DamageInfo.new(5))
	assert_true(not unit.has_ward and unit.health.hp == before, "The ward takes one hit whole")
	unit.take_damage(DamageInfo.new(5))
	assert_true(unit.health.hp < before, "The next one lands")
	assert_true(changes == [true, false], "It came on once and went once")
	unit.free()
	hero.free()


func test_stealth() -> void:
	var hero := _hero()
	var unit := _caster(null, false, hero)
	unit.data.is_stealth = true
	assert_true(unit.is_hidden_from_towers(), "Without a radius stealth holds next to the commander")
	unit.data.stealth_reveal_radius = 6.0
	assert_true(not unit.is_hidden_from_towers(), "Within the radius it is in the open")
	unit.global_position = Vector3(6.5, 0, 0)
	assert_true(unit.is_hidden_from_towers(), "Outside it is hidden")
	unit.free()
	hero.free()


## A slow swing warned on the ground takes its warning with it when the unit is staggered.
func test_swing_warning() -> void:
	var hero := _hero(Vector3(3, 0, 0))
	var unit := _caster(null, false, hero)
	unit.data.attack_windup = 0.7
	unit.skill_cooldown = 99.0
	var started: Array[Vector3] = []
	var cancelled: Array[Vector3] = []
	var on_start := func(_k: StringName, at: Vector3, _f: Vector3, _r: float, _a: float, _w: float, _d: float) -> void: started.append(at)
	var on_cancel := func(kind: StringName, at: Vector3) -> void:
		if kind == &"enemy_swing":
			cancelled.append(at)
	EventBus.melee_telegraph_started.connect(on_start)
	EventBus.telegraph_cancelled.connect(on_cancel)
	unit.rotation.y = -PI * 0.5
	unit.change_state(Enums.EnemyState.ATTACK)
	unit._update_state(STEP)
	unit._update_state(STEP)
	unit.global_position += Vector3(0.3, 0, 0)
	unit.change_state(Enums.EnemyState.STAGGER)
	assert_true(started.size() == 1 and cancelled == started, "A stagger takes the warning of the swing away")
	unit.global_position = Vector3(4, 0, 0)
	unit.change_state(Enums.EnemyState.ATTACK)
	for i in 16:
		unit._update_state(STEP)
	unit.change_state(Enums.EnemyState.CHASE)
	assert_true(started.size() == 2 and cancelled.size() == 1, "A swing that landed cancels nothing")
	EventBus.melee_telegraph_started.disconnect(on_start)
	EventBus.telegraph_cancelled.disconnect(on_cancel)
	unit.free()
	hero.free()


func test_frenzy_kept() -> void:
	var hero := _hero()
	var unit := _caster(_skill(), false, hero)
	unit.enter_frenzy()
	unit.set_target(hero)
	unit._update_state(STEP)
	assert_true(unit.skill == &"test", "A unit in frenzy still uses its skill")
	for i in 12:
		unit._update_state(STEP)
	assert_true(unit.skill == &"" and unit.current_state == Enums.EnemyState.FRENZY, "Then goes back to its frenzy")
	unit.free()
	hero.free()


func test_cull_ends_the_skill() -> void:
	var hero := _hero()
	var unit := _caster(_skill(), false, hero)
	unit._update_state(STEP)
	unit.cull(&"STUCK")
	assert_true(unit.skill == &"" and not unit.is_in_group(SkillEnemy.CASTER_GROUP), "A culled unit ends its skill at once")
	unit.free()
	hero.free()


func test_elite_size() -> void:
	var hero := _hero()
	var normal := _caster(_skill(), false, hero)
	var elite := _caster(_skill(), true, hero)
	assert_true(is_equal_approx(normal.sized(2.0), 2.0) and is_equal_approx(elite.sized(2.0), 2.6), "An elite's skill is 1.3 times as big")
	normal.free()
	elite.free()
	hero.free()
