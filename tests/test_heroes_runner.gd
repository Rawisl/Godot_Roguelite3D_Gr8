extends Node3D
## Automated test runner for the places that ask where the commander is, with two of them on the field
## as on a co-op server, and with one as in a normal run:
## - a unit goes for the nearer one, keeps it while the other is only a little nearer, and leaves alone
##   one that is down or in the town
## - a taunt holds the unit to the one who cried, whoever is nearer
## - stealth, the march down the lane and waiting behind a commander count both
## - a tower takes the aura of either; the Fortress and the Necromancer count the field as empty only
##   when nobody is left on it

const GRUNT := preload("res://entities/enemy/grunt.tscn")
const ASSASSIN := preload("res://entities/enemy/assassin.tscn")
const ARROW := preload("res://entities/tower/arrow.tscn")
const FORTRESS := preload("res://entities/fortress/fortress.tscn")
const NECROMANCER := preload("res://entities/enemy/necromancer/necromancer.tscn")

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	test_one_commander()
	test_nearer_commander()
	test_taunt_holds()
	test_units_mind_both()
	test_tower_aura()
	test_field_left_empty()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Tests
func test_one_commander() -> void:
	var unit := _unit(GRUNT)
	assert_true(unit._get_valid_commander() == null, "nobody on the field: no commander to go for")
	var hero := _hero(Vector3(0.0, 0.0, 30.0))
	assert_true(unit._get_valid_commander() == hero, "the only commander counts however far it is")
	hero.in_town = true
	assert_true(unit._get_valid_commander() == null, "in the town it does not")
	_done([unit, hero])


func test_nearer_commander() -> void:
	var first := _hero(Vector3(0.0, 0.0, 10.0))
	var second := _hero(Vector3(0.0, 0.0, 4.0))
	var unit := _unit(GRUNT)
	assert_true(unit._get_valid_commander() == second, "of two commanders the nearer one counts, whoever joined first")
	unit.current_target = first
	first.position.z = 5.0
	assert_true(unit._get_valid_commander() == first, "the one it goes for is kept while the other is only a little nearer")
	first.position.z = 9.0
	assert_true(unit._get_valid_commander() == second, "it turns once the other is much nearer")
	second.in_town = true
	assert_true(unit._get_valid_commander() == first, "one in the town is left alone")
	second.in_town = false
	unit.current_target = second
	second.health.hp = 0
	assert_true(unit._get_valid_commander() == first, "so is one that is down")
	_done([unit, first, second])


func test_taunt_holds() -> void:
	var crier := _hero(Vector3(0.0, 0.0, 12.0))
	var other := _hero(Vector3(0.0, 0.0, 2.0))
	var unit := _unit(GRUNT)
	unit.apply_commander_taunt(crier, 3.0)
	assert_true(unit._taunt_target() == crier, "a taunted unit goes for the one who cried, not for the nearer one")
	unit._find_best_target()
	assert_true(unit.current_target == crier, "and keeps going for it when it looks for a target again")
	unit._clear_taunt_flags()
	assert_true(unit._get_valid_commander() == other, "once the taunt is over the nearer one counts")
	_done([unit, crier, other])


func test_units_mind_both() -> void:
	var far := _hero(Vector3(0.0, 0.0, 40.0))
	var near := _hero(Vector3(0.0, 0.0, 40.0))
	var assassin := _unit(ASSASSIN)
	assert_true(assassin.is_in_stealth(), "both commanders far off: the stealth holds")
	near.position.z = assassin.data.stealth_reveal_radius * 0.5
	assert_true(not assassin.is_in_stealth(), "the second commander close by reveals it")

	var grunt := _unit(GRUNT)
	near.position.z = 1.0
	grunt.nav.target_position = Vector3(0.0, 0.0, 20.0)
	assert_true(grunt._is_blocked_by_commander(), "the second commander in the way is waited for")
	near.position.z = 40.0
	assert_true(not grunt._is_blocked_by_commander(), "with both far off nobody is in the way")

	var lane := Path3D.new()
	add_child(lane)
	grunt.lane_path = lane
	grunt.current_state = Enums.EnemyState.ADVANCE
	assert_true(grunt._march_target_mult() > 1.0, "with both far off it marches")
	near.position.z = grunt.data.aggro_range * 0.5
	assert_true(is_equal_approx(grunt._march_target_mult(), 1.0), "near the second commander it walks")
	_done([assassin, grunt, lane, far, near])


func test_tower_aura() -> void:
	var tower := ARROW.instantiate() as Tower
	add_child(tower)
	tower.set_physics_process(false)
	var radius := GameConfig.frontline_aura_radius
	var first := _hero(Vector3(radius + 5.0, 0.0, 0.0))
	var second := _hero(Vector3(radius - 1.0, 0.0, 0.0))
	tower._update_aura()
	assert_true(tower.aura_active, "the second commander near a tower lends it the aura")
	second.gives_aura = false
	tower._update_aura()
	assert_true(not tower.aura_active, "not when that one has none and the first is too far")
	first.position.x = 1.0
	tower._update_aura()
	assert_true(tower.aura_active, "the first one near it does as well")
	_done([tower, first, second])


func test_field_left_empty() -> void:
	var fortress := FORTRESS.instantiate() as Fortress
	add_child(fortress)
	assert_true(not fortress._commander_away(), "no commander at all is not one that left")
	var first := _hero(Vector3(0.0, 0.0, 5.0))
	var second := _hero(Vector3(0.0, 0.0, 8.0))
	first.in_town = true
	assert_true(not fortress._commander_away(), "one in the town, one on the field: the walls are defended")
	second.is_dead = true
	assert_true(fortress._commander_away(), "one in the town and one down: they are not")

	var boss := NECROMANCER.instantiate() as Necromancer
	add_child(boss)
	boss.set_physics_process(false)
	boss._tick_clocks(1.0)
	assert_true(is_zero_approx(boss.town_time), "one down on the field: the Necromancer does not count them as hiding")
	second.in_town = true
	boss._tick_clocks(1.0)
	assert_true(is_equal_approx(boss.town_time, 1.0), "with everyone in the town its clock runs")
	first.in_town = false
	boss._tick_clocks(1.0)
	assert_true(is_zero_approx(boss.town_time), "and stops when the first comes out")
	_done([fortress, boss, first, second])
#endregion


#region Helpers
func _hero(at: Vector3) -> MockHero:
	var hero := MockHero.new()
	hero.add_to_group(&"commander")
	hero.position = at
	add_child(hero)
	return hero


func _unit(scene: PackedScene) -> Enemy:
	var unit := scene.instantiate() as Enemy
	add_child(unit)
	unit.set_physics_process(false)
	unit.global_position = Vector3.ZERO
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	return unit


func _done(nodes: Array) -> void:
	for node: Node in nodes:
		node.free()


class MockHero extends CharacterBody3D:
	var health := HealthComponent.new()
	var is_dead := false
	var in_town := false
	var gives_aura := true

	func _init() -> void:
		health.max_hp = 100
		health.hp = 100
		add_child(health)

	func is_in_town() -> bool:
		return in_town

	func is_aura_source() -> bool:
		return gives_aura
#endregion
