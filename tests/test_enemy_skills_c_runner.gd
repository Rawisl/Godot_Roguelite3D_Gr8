extends Node3D
## Runner for the skills of the Undead (thrown scythe), the Brute (guard and counter shock) and the
## Knight (holy ground and wards). Units run with physics off; the steps are called by hand.

const UNDEAD_SCENE: PackedScene = preload("res://entities/enemy/undead.tscn")
const BRUTE_SCENE: PackedScene = preload("res://entities/enemy/brute.tscn")
const KNIGHT_SCENE: PackedScene = preload("res://entities/enemy/knight.tscn")
const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const Boomerang := preload("res://entities/enemy/skills/scythe_boomerang.gd")
const STEP := 0.05

var passes: int = 0
var fails: int = 0
var _lines: Array[Dictionary] = []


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
	EventBus.melee_telegraph_started.connect(func(kind: StringName, origin: Vector3, forward: Vector3,
			reach: float, _arc: float, width: float, duration: float) -> void:
		_lines.append({"kind": kind, "origin": origin, "forward": forward, "reach": reach, "width": width,
				"duration": duration}))
	test_normal_units_have_no_skill()
	await test_scythe_path_and_hits()
	await test_scythe_outlives_thrower()
	await test_brute_guard_and_counter()
	await test_brute_no_hit_and_hazard()
	await test_knight_heals()
	await test_knight_wards()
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


func _unit(scene: PackedScene, at: Vector3, elite: bool) -> Enemy:
	var unit := scene.instantiate() as Enemy
	unit.position = at
	add_child(unit)
	unit.set_physics_process(false)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.rush_active = false
	unit.is_elite = elite
	return unit


## A caster that has turned on the commander and is ready to use its skill.
func _caster(scene: PackedScene, elite: bool, hero: Hero) -> SkillEnemy:
	var unit := _unit(scene, Vector3.ZERO, elite) as SkillEnemy
	unit.skill_cooldown = 0.0
	unit.face(hero.global_position)
	unit.set_target(hero)
	unit.change_state(Enums.EnemyState.CHASE)
	return unit


func _run(unit: Enemy, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		unit._update_state(STEP)


func _blades() -> Array[Node]:
	var found: Array[Node] = []
	for node in get_tree().get_nodes_in_group(&"enemy_skill_object"):
		if node.get_script() == Boomerang and not node.is_queued_for_deletion():
			found.append(node)
	return found


func _cleanup(nodes: Array) -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	for blade in _blades():
		blade.free()
	for i in 3:
		await get_tree().process_frame
	assert_true(get_tree().get_nodes_in_group(&"enemy_skill_object").is_empty(), "No skill node is left behind")


func test_normal_units_have_no_skill() -> void:
	var hero := _hero(Vector3(0, 0, 4))
	var undead := _caster(UNDEAD_SCENE, false, hero)
	var brute := _caster(BRUTE_SCENE, false, hero)
	_run(undead, 0.5)
	_run(brute, 0.5)
	assert_true(undead.skill == &"" and brute.skill == &"", "A normal Undead and Brute never start a skill")
	for node: Node in [undead, brute, hero]:
		node.free()


## Throws and returns the blade.
func _throw(undead: SkillEnemy) -> Node3D:
	var numbers := undead.data.skill as UndeadSkillData
	_run(undead, STEP)
	_run(undead, numbers.windup + STEP)
	var found := _blades()
	var blade: Node3D = found[0] if not found.is_empty() else null
	if blade != null:
		blade.set_physics_process(false)
	return blade


func test_scythe_path_and_hits() -> void:
	var hero := _hero(Vector3(0, 0, 5))
	var undead := _caster(UNDEAD_SCENE, true, hero)
	var numbers := undead.data.skill as UndeadSkillData
	var scythe := undead.find_child("Scythe", true, false) as Node3D
	var blade := _throw(undead)
	assert_true(blade != null and undead.skill == &"scythe", "An elite Undead throws its scythe")
	assert_true(not scythe.visible, "The scythe on the model is gone while the blade flies")
	var reach := 5.0 + numbers.overshoot
	assert_true(blade.point_at(1.0).is_equal_approx(Vector3(0, 0, reach)), "The far end lies behind the commander")
	var straight := true
	var spots: Array[float] = []
	while not blade.done:
		blade.tick(STEP)
		straight = straight and absf(blade.global_position.x) < 0.01
		spots.append(blade.global_position.z)
	assert_true(straight and absf(spots.max() - reach) < 0.1, "It flies straight out to there")
	var half := spots.find(spots.max())
	assert_true(spots[1] - spots[0] > 3.0 * (spots[half] - spots[half - 1]) and spots.back() < 0.1,
			"Fast from the hand, slow to the far end, and back to the hand")
	assert_true(hero.hits.size() == 2, "A commander that stands still is cut once each way")
	hero.hits.clear()
	undead._update_state(STEP)
	assert_true(undead.skill != &"" and scythe.visible, "It has the scythe back and finishes the move")
	undead.current_target = null
	_run(undead, 1.5)
	assert_true(undead.skill == &"" and scythe.visible and undead.skill_cooldown > numbers.cooldown - 1.5,
			"The catch gives the scythe back and starts the cooldown")
	await get_tree().process_frame

	undead.skill_cooldown = 0.0
	undead.set_target(hero)
	undead.change_state(Enums.EnemyState.CHASE)
	blade = _throw(undead)
	while not blade.done:
		blade.tick(STEP)
		# The commander steps in and out of the blade: it may still cut only once each way.
		hero.global_position = blade.global_position * Vector3(1, 0, 1) + Vector3.RIGHT * (3.0 if hero.global_position.x < 1.0 else 0.0)
	assert_true(hero.hits.size() == 2 and hero.hits[0].amount == roundi(undead.hit_damage() * numbers.damage),
			"Two cuts at most, one out and one back")
	_run(undead, 1.5)
	await get_tree().process_frame

	hero.hits.clear()
	hero.is_dodging = true
	hero.global_position = Vector3(0, 0, 5)
	undead.skill_cooldown = 0.0
	undead.set_target(hero)
	undead.change_state(Enums.EnemyState.CHASE)
	blade = _throw(undead)
	while not blade.done:
		blade.tick(STEP)
		hero.global_position = blade.global_position * Vector3(1, 0, 1)
	assert_true(hero.hits.is_empty(), "A dodge through the blade misses")
	await _cleanup([undead, hero])


func test_scythe_outlives_thrower() -> void:
	var hero := _hero(Vector3(0, 0, 5))
	var undead := _caster(UNDEAD_SCENE, true, hero)
	var scythe := undead.find_child("Scythe", true, false) as Node3D
	var blade := _throw(undead)
	blade.tick(STEP)
	undead.take_damage(DamageInfo.new(undead.health.max_hp * 2))
	assert_true(undead.is_reviving and undead.skill == &"" and scythe.visible and not blade.done,
			"A lying Undead ends the skill, the blade flies on")
	while not blade.done:
		blade.tick(STEP)
	undead._tick_revive(undead.data.revive_delay + 0.1)
	assert_true(scythe.visible and not undead.is_reviving, "The scythe is in its hand after the revive")
	await get_tree().process_frame

	undead.skill_cooldown = 0.0
	undead.set_target(hero)
	undead.change_state(Enums.EnemyState.CHASE)
	blade = _throw(undead)
	undead.take_damage(DamageInfo.new(undead.health.max_hp * 2))
	assert_true(undead.is_dead and not blade.done, "Killed mid flight, the blade flies on")
	undead.free()
	var steps := 0
	while not blade.done and steps < 200:
		blade.tick(STEP)
		steps += 1
	assert_true(blade.done, "It finishes its path with its thrower gone")
	await _cleanup([hero])

	hero = _hero(Vector3(0, 0, 5))
	undead = _caster(UNDEAD_SCENE, true, hero)
	_run(undead, STEP * 2)
	assert_true(_lines.back().kind == &"undead_scythe" and is_equal_approx(_lines.back().width, 1.6), "The flight is drawn in the windup")
	undead.apply_stun(1.0)
	await get_tree().process_frame
	assert_true(undead.skill == &"" and get_tree().get_nodes_in_group(&"enemy_skill_object").is_empty(),
			"A windup cut short takes the line with it")
	await _cleanup([undead, hero])


func _sword(hero: Hero, amount := 5) -> DamageInfo:
	return DamageInfo.new(amount, Enums.DamageType.PHYSICAL, hero)


func _guard(hero: Hero) -> Brute:
	var brute := _caster(BRUTE_SCENE, true, hero) as Brute
	_run(brute, STEP)
	return brute


func test_brute_guard_and_counter() -> void:
	var hero := _hero(Vector3(0, 0, 4))
	var brute := _guard(hero)
	var numbers := brute.data.skill as BruteSkillData
	assert_true(brute.skill == &"guard" and brute.is_steady(), "An elite Brute raises its guard")
	var hp := brute.health.hp
	brute.take_damage(DamageInfo.new(5))
	assert_true(brute.health.hp < hp, "A tower hit lands")
	hp = brute.health.hp
	brute.take_damage(DamageInfo.outgoing(3.0, 1.0, Enums.DamageType.PHYSICAL, hero, 0.0, Vector3.ZERO, true))
	assert_true(brute.health.hp < hp, "A burn tick lands")
	hp = brute.health.hp
	hero.global_position = Vector3(0, 0, -3)
	brute.take_damage(_sword(hero))
	assert_true(brute.health.hp < hp, "A hit from behind lands")
	hero.global_position = Vector3(0, 0, 4)
	hp = brute.health.hp
	_lines.clear()
	assert_true(brute.take_damage(_sword(hero)) == 0 and brute.health.hp == hp,
			"The shield, still up, takes one front hit whole")
	brute.take_damage(_sword(hero))
	assert_true(brute.health.hp < hp, "The next hit lands")
	var line: Dictionary = _lines[0] if not _lines.is_empty() else {}
	assert_true(_lines.size() == 1 and line.reach == numbers.line_length and line.width == numbers.line_width
			and is_equal_approx(line.duration, numbers.counter_windup), "The counter is warned: 8 by 2 for 1 s")
	hero.global_position = Vector3(3, 0, 4)
	_run(brute, numbers.counter_windup - STEP * 2)
	assert_true(brute._facing().is_equal_approx(Vector3.BACK) and hero.hits.is_empty(), "The line does not turn")
	_run(brute, STEP * 4)
	assert_true(hero.hits.is_empty(), "Stepping off the line dodges the shock")
	_run(brute, numbers.recover + STEP * 2)
	assert_true(brute.skill == &"" and brute.skill_cooldown > 0.0, "It recovers and cools down")
	brute.free()

	hero.global_position = Vector3(0, 0, 4)
	brute = _guard(hero)
	brute.take_damage(_sword(hero))
	_run(brute, numbers.counter_windup - STEP * 2)
	assert_true(hero.hits.is_empty(), "No shock before 2 s")
	_run(brute, STEP * 4)
	assert_true(hero.hits.size() == 1 and hero.hits[0].amount == roundi(brute.hit_damage() * numbers.line_damage),
			"The shock hits a commander who stays on the line")
	await get_tree().create_timer(1.5).timeout
	await _cleanup([brute, hero])


func test_brute_no_hit_and_hazard() -> void:
	var hero := _hero(Vector3(0, 0, 4))
	var brute := _guard(hero)
	var numbers := brute.data.skill as BruteSkillData
	_lines.clear()
	_run(brute, numbers.guard_time + STEP * 2)
	assert_true(brute.skill == &"" and _lines.is_empty() and hero.hits.is_empty(), "No hit, no counter")
	brute.free()
	brute = _caster(BRUTE_SCENE, true, hero) as Brute
	brute.in_hazard_room = true
	_run(brute, STEP * 4)
	assert_true(brute.skill == &"", "No guard in the Hazard room")
	brute.in_hazard_room = false
	brute.rush_active = true
	_run(brute, STEP * 4)
	assert_true(brute.skill == &"guard", "The shield comes up in the opening rush too")
	brute.end_skill(0.0)
	brute.current_target = null
	brute.rotation.y = PI
	_run(brute, STEP * 4)
	assert_true(brute._facing().dot(brute.global_position.direction_to(hero.global_position)) > 0.99, "It turns the shield to the commander at once")
	assert_true(brute.skill == &"guard", "And on its way to the Fortress, with the commander near")
	await _cleanup([brute, hero])


func _wounded(at: Vector3) -> Enemy:
	var grunt := _unit(GRUNT_SCENE, at, false)
	grunt.health.max_hp = 1000
	grunt.health.hp = 500
	return grunt


func test_knight_heals() -> void:
	var knight := _unit(KNIGHT_SCENE, Vector3.ZERO, false)
	var numbers := knight.data.skill as KnightSkillData
	var near := _wounded(Vector3(3, 0, 0))
	var far := _wounded(Vector3(numbers.aura_radius + 1.0, 0, 0))
	knight.health.hp = 10
	TimeManager.game_time = 100.0
	knight.tick_aura(numbers.heal_tick)
	var gain := roundi(numbers.heal_rate * 1000 * numbers.heal_tick)
	assert_true(near.health.hp == 500 + gain, "It heals an ally in range")
	assert_true(far.health.hp == 500 and knight.health.hp == 10, "Not one out of range, nor itself")
	var second := _unit(KNIGHT_SCENE, Vector3(1, 0, 0), false)
	second.health.hp = 10
	second.tick_aura(numbers.heal_tick)
	assert_true(near.health.hp == 500 + gain, "A second Knight adds nothing in the same window")
	TimeManager.game_time += numbers.heal_tick
	second.tick_aura(numbers.heal_tick)
	knight.tick_aura(numbers.heal_tick)
	assert_true(near.health.hp == 500 + gain * 2, "One heal a window, whichever comes first")
	assert_true(knight.health.hp == 10 and second.health.hp == 10, "Knights do not heal each other")
	TimeManager.game_time += numbers.heal_tick
	knight.spawn_grace = true
	knight.tick_aura(numbers.heal_tick)
	assert_true(near.health.hp == 500 + gain * 2, "No healing in spawn grace")
	knight.spawn_grace = false
	var bare := _unit(KNIGHT_SCENE, Vector3(3, 0, 1), false)
	bare.data = bare.data.duplicate()
	bare.data.skill = null
	bare.tick_aura(numbers.heal_tick)
	assert_true(bare.find_child("Ring", true, false) == null, "Without a skill there is no holy ground")
	await _cleanup([knight, second, near, far, bare])


func test_knight_wards() -> void:
	var near := _wounded(Vector3(3, 0, 0))
	var far := _wounded(Vector3(9, 0, 0))
	var knight := _unit(KNIGHT_SCENE, Vector3.ZERO, false)
	knight.take_damage(DamageInfo.new(ceili(knight.health.max_hp * 0.6)))
	assert_true(knight.is_invulnerable() and not near.has_ward, "A normal Knight wards nobody")
	knight.free()
	knight = _unit(KNIGHT_SCENE, Vector3.ZERO, true)
	var other := _unit(KNIGHT_SCENE, Vector3(2, 0, 0), true)
	knight.take_damage(DamageInfo.new(ceili(knight.health.max_hp * 0.6)))
	assert_true(not near.has_ward, "The sword goes up first")
	knight.skill_cooldown = 0.0
	knight.change_state(Enums.EnemyState.ADVANCE)
	_run(knight, 0.6)
	assert_true(near.has_ward and not far.has_ward and not knight.has_ward, "An elite wards the allies round it")
	assert_true(not other.has_ward, "Nor another Knight")
	other.free()
	assert_true(near.has_meta(&"ward_bubble"), "A warded ally wears a bubble")
	var hp := near.health.hp
	near.take_damage(DamageInfo.new(5))
	assert_true(not near.has_ward and near.health.hp == hp and not near.has_meta(&"ward_bubble"),
			"The ward takes one hit and the bubble bursts")
	near.take_damage(DamageInfo.new(5))
	knight._check_invuln_trigger()
	_run(knight, 2.0)
	assert_true(near.health.hp < hp and not near.has_ward, "Only once, at the trigger")
	near.grant_ward()
	load("res://entities/enemy/skills/ward_bubble.gd").put_on(near)
	load("res://entities/enemy/skills/ward_bubble.gd").put_on(near)
	var bubbles := near.get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"enemy_skill_object") and not n.is_queued_for_deletion())
	assert_true(bubbles.size() == 1, "No bubble twice")
	near.free()
	await get_tree().create_timer(0.5).timeout
	await _cleanup([knight, far])
