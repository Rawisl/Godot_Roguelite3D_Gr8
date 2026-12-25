extends Node3D

## Automated test runner for the ground telegraph of the common melee swing:
## - every melee unit shows one cone per swing at the commander, as long as its wind-up; ranged
##   units and swings at anything else show none
## - the swing hurts the commander inside the cone and not outside it, also after the unit was
##   pushed in its wind-up
## - a swing cut short (stagger, stun, poise break, death, the unit freed) takes its cone away
## Headless it quits when done.

const GRUNT := preload("res://entities/enemy/grunt.tscn")
const STEP := 1.0 / 60.0
const MELEE_UNITS: PackedStringArray = [
	"res://entities/enemy/grunt.tscn", "res://entities/enemy/assassin.tscn",
	"res://entities/enemy/brute.tscn", "res://entities/enemy/captain.tscn",
	"res://entities/enemy/knight.tscn", "res://entities/enemy/rider.tscn",
	"res://entities/enemy/undead.tscn", "res://entities/enemy/demon/blade_breaker.tscn",
	"res://entities/enemy/demon/corpse_pile.tscn", "res://entities/enemy/demon/living_furnace.tscn",
	"res://entities/enemy/demon/mana_leech.tscn", "res://entities/enemy/demon/pile_giant.tscn",
]
const RANGED_UNITS: PackedStringArray = [
	"res://entities/enemy/archer.tscn", "res://entities/enemy/sniper.tscn",
]

@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var _fx: TelegraphFxManager
var _started: Array[Dictionary] = []
var _cancelled := 0


func _ready() -> void:
	print("\n[swing telegraph] start")
	_fx = TelegraphFxManager.new()
	add_child(_fx)
	EventBus.melee_telegraph_started.connect(func(kind: StringName, origin: Vector3, forward: Vector3, reach: float,
			arc_deg: float, _width: float, duration: float) -> void:
		if kind == Enemy.SWING_MARK:
			_started.append({"origin": origin, "forward": forward, "reach": reach, "arc": arc_deg, "time": duration}))
	EventBus.telegraph_cancelled.connect(func(kind: StringName, _p: Vector3) -> void: _cancelled += int(kind == Enemy.SWING_MARK))

	test_every_melee_unit_shows_its_swing()
	test_no_cone_for_shots_and_other_targets()
	test_cone_matches_hit()
	test_cone_follows_a_push()
	test_cut_swing_takes_cone_away()

	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Tests
func test_every_melee_unit_shows_its_swing() -> void:
	for path in MELEE_UNITS:
		var hero := _make_hero(Vector3(0.0, 0.0, 1.2))
		var unit := _start_swing(load(path) as PackedScene, hero)
		var windup := unit._get_attack_windup()
		assert_true(_started.size() == 1 and is_equal_approx(_started[0]["time"], windup),
				"%s: one cone for the %.2f s of its wind-up" % [path.get_file(), windup])
		_run(unit, windup + STEP * 2.0)
		assert_true(_started.size() == 1 and _cancelled == 0 and hero.hits == 1,
				"%s: the swing lands once and its cone is left to fade" % path.get_file())
		_done([unit, hero])


func test_no_cone_for_shots_and_other_targets() -> void:
	for path in RANGED_UNITS:
		var hero := _make_hero(Vector3(0.0, 0.0, 3.0))
		var unit := _start_swing(load(path) as PackedScene, hero)
		assert_true(_started.is_empty(), "%s: a shot shows no cone" % path.get_file())
		_done([unit, hero])
	var wall := _make_hero(Vector3(0.0, 0.0, 1.2), &"fortress")
	var grunt := _start_swing(GRUNT, wall)
	assert_true(_started.is_empty(), "a swing at the Fortress shows no cone")
	_done([grunt, wall])


## Walks the commander round the drawn edge. Outside it is never hit. The unit steps forward as it
## swings, so along the sides the hit area ends a little inside the drawn one; the hits are checked
## clear of that strip.
func test_cone_matches_hit() -> void:
	for degrees: float in [0.0, 35.0, 53.0, -35.0, -53.0]:
		for past: float in [-0.1, 0.1]:
			var hero := _make_hero(Vector3(0.0, 0.0, 1.2))
			var grunt := _start_swing(GRUNT, hero)
			var cone := _started[0]
			var way := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, deg_to_rad(degrees))
			hero.position = way * (float(cone["reach"]) + past)
			_run(grunt, grunt._get_attack_windup() + STEP * 2.0)
			var inside := past < 0.0 and absf(degrees) < float(cone["arc"]) * 0.5
			assert_true((hero.hits == 1) == inside, "%.0f degrees aside, %.1f m past the edge: %s" % [degrees, past, "hit" if inside else "not hit"])
			_done([grunt, hero])


func test_cone_follows_a_push() -> void:
	var hero := _make_hero(Vector3(0.0, 0.0, 1.2))
	var grunt := _start_swing(GRUNT, hero)
	_run(grunt, 0.1)
	grunt.position += Vector3(0.0, 0.0, -1.2)
	_run(grunt, STEP)
	var cone := _cone()
	assert_true(_fx.get_active_count() == 1 and cone.global_position.distance_to(Vector3(0.0, _fx.ring_lift, -1.2)) < 0.01,
			"a push moves the cone with the unit")
	assert_true(absf(float(_fx._rings[0]["elapsed"]) - grunt.attack_windup_timer) < 0.001, "its fill keeps the time of the wind-up")
	_run(grunt, grunt._get_attack_windup())
	assert_true(hero.hits == 0, "the commander left outside the moved cone is not hit")
	_done([grunt, hero])

	hero = _make_hero(Vector3(0.0, 0.0, 1.8))
	grunt = _start_swing(GRUNT, hero)
	var start := grunt.global_position
	_run(grunt, grunt._get_attack_windup() - STEP * 1.5)
	assert_true(grunt.global_position.distance_to(start) > 0.1, "the unit steps into its swing")
	assert_true(_cone().global_position.distance_to(start + Vector3.UP * _fx.ring_lift) < 0.01,
			"its own step does not move the cone, which already counts it")
	_done([grunt, hero])


func test_cut_swing_takes_cone_away() -> void:
	var cuts: Dictionary[String, Callable] = {
		"a knockback": func(unit: Enemy) -> void: unit.apply_knockback(Vector3(0.0, 0.0, -5.0)),
		"a stun": func(unit: Enemy) -> void: unit.apply_stun(1.0),
		"death": func(unit: Enemy) -> void: unit._on_died(),
		"being culled": func(unit: Enemy) -> void: unit.cull(&"TEST"),
		"being freed": func(unit: Enemy) -> void: unit.free(),
	}
	for cut in cuts:
		var hero := _make_hero(Vector3(0.0, 0.0, 1.2))
		var grunt := _start_swing(GRUNT, hero)
		_run(grunt, 0.1)
		cuts[cut].call(grunt)
		assert_true(_cancelled == 1 and _fx.get_active_count() == 0, "%s takes the cone away" % cut)
		_done([grunt, hero])

	var target := _make_hero(Vector3(0.0, 0.0, 1.2))
	var broken := _start_swing(GRUNT, target)
	_run(broken, 0.1)
	broken._poise_slide_back(Vector3(0.0, 0.0, -1.0), 0.0)
	assert_true(_cancelled == 1 and _fx.get_active_count() == 0, "a poise break takes the cone away")
	_run(broken, STEP)
	assert_true(_started.size() == 2 and _fx.get_active_count() == 1, "the swing that starts over shows a new one")
	_done([broken, target])
#endregion


#region Helpers
func _make_hero(pos: Vector3, group: StringName = &"commander") -> MockHero:
	var hero := MockHero.new()
	hero.add_to_group(group)
	hero.position = pos
	add_child(hero)
	return hero


## A unit at the origin facing +Z, one tick into its swing at target.
func _start_swing(scene: PackedScene, target: Node3D) -> Enemy:
	_started.clear()
	_cancelled = 0
	var unit := scene.instantiate() as Enemy
	add_child(unit)
	unit.set_physics_process(false)
	unit.global_position = Vector3.ZERO
	unit.rotation.y = 0.0
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.current_target = target
	# Straight to the plain swing: no blow of its kind first.
	if unit is DemonEnemy:
		(unit as DemonEnemy)._blow_rest_left = 100.0
	unit.change_state(Enums.EnemyState.ATTACK)
	_run(unit, STEP)
	return unit


func _run(unit: Enemy, seconds: float) -> void:
	var left := seconds
	while left > 0.0001:
		unit._update_state(STEP)
		left -= STEP


func _cone() -> MeshInstance3D:
	return _fx._rings[0]["mesh"] as MeshInstance3D


func _done(nodes: Array) -> void:
	for node: Variant in nodes:
		if is_instance_valid(node):
			(node as Node).free()
	_fx.clear()


class MockHero extends CharacterBody3D:
	var hits := 0

	func take_damage(_info: DamageInfo) -> void:
		hits += 1
#endregion
