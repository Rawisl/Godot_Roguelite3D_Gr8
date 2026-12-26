extends Node3D

## Headless checks for the tower rework: Arrow volleys, Cannon shell scale, and the passive
## tower cards (Trong thuong wound, Bang gia slow, Loi Tien lightning, Phao Laser,
## Ten Chi Diem mark, Cu Tien giant arrow) plus the rule that towers without a card never push or stagger.

const ARROW_SCENE: PackedScene = preload("res://entities/tower/arrow.tscn")
const CANNON_SCENE: PackedScene = preload("res://entities/tower/cannon.tscn")
const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const POOL_SCENE: PackedScene = preload("res://entities/projectile/projectile_pool.tscn")
const ARROW_SHOT_SCENE: PackedScene = preload("res://entities/projectile/arrow_projectile.tscn")
const CANNON_SHOT_SCENE: PackedScene = preload("res://entities/projectile/cannon_projectile.tscn")
const BAT_SCENE: PackedScene = preload("res://levels/cave/enemies/units/bat.tscn")

@export var quit_when_done := true

var passes := 0
var fails := 0
var _state := RunSkillState.new()
var _run_node: Node


class FakeRun extends Node:
	var skill_state: RunSkillState
	var run_seed := 1234


func _ready() -> void:
	print("\n=== TOWER CARDS / VOLLEY RUNNER ===")
	add_child(POOL_SCENE.instantiate())
	_run_node = FakeRun.new()
	_run_node.skill_state = _state
	_run_node.add_to_group(&"run_state")
	add_child(_run_node)

	await test_volley_counts()
	await test_volley_targets()
	await test_volley_deterministic()
	test_cannon_scale()
	await test_wound_card()
	await test_frost_card()
	await test_no_crowd_control()
	await test_chain_card()
	await test_laser_card()
	await test_laser_hole()
	await test_laser_fires_add_up()
	await test_gravity_card()
	await test_gravity_pull_speed()
	await test_smoke_card()
	await test_smoke_leaves_covered_out()
	test_heal_cut()
	test_weaken()
	await test_mark_card()
	await test_giant_card()
	await test_giant_volley()
	await test_giant_aims_at_crowd()
	await test_crowd_count()
	await test_giant_throws_back()
	test_shock_stacks()
	await test_chain_veiled_bat()
	await test_laser_fire_of_fallen_tower()
	await test_tower_gone_under_a_chaser()

	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % name)


func _grunt(pos: Vector3, label: String) -> Enemy:
	var g := GRUNT_SCENE.instantiate() as Enemy
	var model := g.get_node_or_null(^"Model")
	if model != null:
		for c in model.get_children():
			model.remove_child(c)
			c.free()
	g.name = label
	g.position = pos
	add_child(g)
	g.set_physics_process(false)
	g.spawn_grace = false
	g.is_in_spawn_zone = false
	g.health.max_hp = 100000
	g.health.hp = 100000
	return g


func _tower(scene: PackedScene, level: int, slot: StringName) -> Tower:
	var t := scene.instantiate() as Tower
	t.slot_id = slot
	add_child(t)
	t.apply_level(level)
	t.set_physics_process(false)
	return t


func _frames(n := 2) -> void:
	for i in n:
		await get_tree().physics_frame


## Runs one whole volley by hand and returns the names of the targets, in firing order.
func _volley(t: Tower) -> PackedStringArray:
	var out := PackedStringArray()
	var cb := func(_pos: Vector3, tgt: Node3D) -> void: out.append(String(tgt.name))
	t.shot_released.connect(cb)
	t.target = t._pick_target()
	t._start_shot()
	for i in 6:
		if t._shot_target == null:
			break
		t._release_shot()
	t.shot_released.disconnect(cb)
	(get_tree().get_first_node_in_group(&"projectile_pool") as ProjectilePool).release_all()
	return out


func _crowd() -> Array[Enemy]:
	var list: Array[Enemy] = []
	for i in 5:
		list.append(_grunt(Vector3(-2.0 - i, 0, (i % 2) * 2.0 - 1.0), "E%d" % i))
	return list


func test_volley_counts() -> void:
	print("\n[GROUP 1] Arrows per volley by level")
	var crowd := _crowd()
	await _frames()
	for lv in [1, 2, 3]:
		var t := _tower(ARROW_SCENE, lv, &"W1")
		await _frames()
		var shots := _volley(t)
		assert_true(shots.size() == lv, "level %d fires %d arrow(s) (got %d)" % [lv, lv, shots.size()])
		assert_true(is_equal_approx(t._lv.volley_gap, 0.12), "level %d volley gap is 0.12 s" % lv)
		t.free()
	for e in crowd:
		e.free()


func test_volley_targets() -> void:
	print("\n[GROUP 2] Volley target picking")
	var crowd := _crowd()
	var t := _tower(ARROW_SCENE, 3, &"W1")
	await _frames()
	var nearest := t._pick_target().name
	var shots := _volley(t)
	assert_true(shots.size() == 3 and shots[0] == String(nearest), "first arrow goes to the nearest enemy (%s)" % [shots])
	var unique := {}
	for s in shots:
		unique[s] = true
	assert_true(unique.size() == 3, "later arrows take enemies not yet targeted (%s)" % [shots])
	for e in crowd:
		e.free()
	await _frames()
	# A single enemy in range takes every arrow.
	var lone := _grunt(Vector3(-3, 0, 0), "Lone")
	await _frames()
	var lone_shots := _volley(t)
	assert_true(lone_shots.size() == 3 and lone_shots.count("Lone") == 3, "one enemy in range: all arrows go to it (%s)" % [lone_shots])
	lone.free()
	t.free()


func test_volley_deterministic() -> void:
	print("\n[GROUP 3] Same run seed, same picks")
	var crowd := _crowd()
	var seqs: Array = []
	for i in 2:
		var t := _tower(ARROW_SCENE, 3, &"W2")
		await _frames()
		seqs.append(_volley(t))
		seqs.append(_volley(t))
		t.free()
	assert_true(seqs[0] == seqs[2] and seqs[1] == seqs[3], "two fresh towers on the same slot and seed pick alike (%s vs %s)" % [seqs[0], seqs[2]])
	for e in crowd:
		e.free()


func test_cannon_scale() -> void:
	print("\n[GROUP 4] Cannon shell scale and splash by level")
	var expected := {1: 1.0, 2: 1.3, 3: 1.6}
	var last_splash := 0.0
	for lv in [1, 2, 3]:
		var t := _tower(CANNON_SCENE, lv, &"W3")
		var p := CANNON_SHOT_SCENE.instantiate() as CannonProjectile
		add_child(p)
		var g := _grunt(Vector3(-6, 0, 0), "T")
		p.fire(Vector3.ZERO, g, 10, 12.0, t)
		var model := p.get_node_or_null(^"Model") as Node3D
		assert_true(model != null and is_equal_approx(model.scale.x, expected[lv]), "level %d shell scale %.1f" % [lv, expected[lv]])
		var splash: float = t._lv.splash_radius
		assert_true(splash > last_splash, "level %d splash %.1f is bigger than the level below" % [lv, splash])
		last_splash = splash
		p.free()
		g.free()
		t.free()


func test_wound_card() -> void:
	print("\n[GROUP 5] Trong thuong: Arrow hits wound, refresh only")
	var t := _tower(ARROW_SCENE, 1, &"W1")
	var g := _grunt(Vector3(-3, 0, 0), "W")
	_state.levels.erase(TowerCards.WOUND)
	var p := ARROW_SHOT_SCENE.instantiate() as Projectile
	add_child(p)
	p.fire(Vector3.ZERO, g, 5, 20.0, t)
	p._hit(g)
	assert_true(g.wound_pct == 0.0, "no card: no wound")
	for lv in [1, 2, 3]:
		_state.levels[TowerCards.WOUND] = lv
		g.wound_pct = 0.0
		g.wound_timer = 0.0
		var q := ARROW_SHOT_SCENE.instantiate() as Projectile
		add_child(q)
		q.fire(Vector3.ZERO, g, 5, 20.0, t)
		q._hit(g)
		var want: float = [0.05, 0.10, 0.20][lv - 1]
		assert_true(is_equal_approx(g.wound_pct, want) and g.wound_timer > 2.5, "card level %d wounds %.0f%% for 3 s" % [lv, want * 100.0])
	g.wound_timer = 1.0
	var q2 := ARROW_SHOT_SCENE.instantiate() as Projectile
	add_child(q2)
	q2.fire(Vector3.ZERO, g, 5, 20.0, t)
	q2._hit(g)
	assert_true(g.wound_timer > 2.5, "a new hit refreshes the timer")
	var mult := g.get_taken_mult()
	assert_true(is_equal_approx(mult, 1.2), "wound level 3 raises the damage taken by 20%% (%.2f)" % mult)
	_state.levels.erase(TowerCards.WOUND)
	g.free()
	t.free()


func test_frost_card() -> void:
	print("\n[GROUP 6] Bang gia: Cannon explosion slows")
	var t := _tower(CANNON_SCENE, 1, &"W3")
	var g := _grunt(Vector3(0.5, 0, 0), "F")
	_state.levels.erase(TowerCards.FROST)
	var p := CANNON_SHOT_SCENE.instantiate() as CannonProjectile
	add_child(p)
	p.fire(Vector3(0, 0, 0), g, 5, 12.0, t)
	p.explode(Vector3.ZERO)
	assert_true(g.slow_pct == 0.0 and _healed(g) == 100.0, "no card: no slow, full healing")
	for lv in [1, 2, 3]:
		_state.levels[TowerCards.FROST] = lv
		g._slows.clear()
		var q := CANNON_SHOT_SCENE.instantiate() as CannonProjectile
		add_child(q)
		q.fire(Vector3.ZERO, g, 5, 12.0, t)
		q.explode(Vector3.ZERO)
		var want: float = [0.10, 0.20, 0.30][lv - 1]
		assert_true(is_equal_approx(g.slow_pct, want), "card level %d slows %.0f%% (got %.2f)" % [lv, want * 100.0, g.slow_pct])
		assert_true(is_equal_approx(_healed(g), 75.0), "and cuts healing 25%")
	# The card combines with another source: smallest first, then x (1 + y).
	g._slows.clear()
	g.apply_slow(0.20, 2.0, -1, &"vortex")
	g.apply_slow(0.30, 2.0, -1, &"frost_card")
	assert_true(is_equal_approx(g.slow_pct, 0.26), "20%% and 30%% combine to 26%% (got %.3f)" % g.slow_pct)
	_state.levels.erase(TowerCards.FROST)
	g.free()
	t.free()


func test_no_crowd_control() -> void:
	print("\n[GROUP 7] Towers without a card never knock back or stagger")
	var t := _tower(ARROW_SCENE, 3, &"W1")
	var c := _tower(CANNON_SCENE, 3, &"W3")
	var g := _grunt(Vector3(-1, 0, 0), "C")
	var before := g.global_position
	var hp0: int = g.health.hp
	var p := ARROW_SHOT_SCENE.instantiate() as Projectile
	add_child(p)
	p.fire(Vector3.ZERO, g, 8, 20.0, t)
	p._hit(g)
	var q := CANNON_SHOT_SCENE.instantiate() as CannonProjectile
	add_child(q)
	q.fire(Vector3.ZERO, g, 20, 12.0, c)
	q.explode(Vector3.ZERO)
	assert_true(g.health.hp < hp0, "both shots hurt the enemy")
	assert_true(g.global_position.is_equal_approx(before) and g.knockback_immunity_timer == 0.0, "no knockback from towers")
	assert_true(g.stagger_timer == 0.0 and g.stun_immunity_timer == 0.0, "no stagger from towers")
	g.free()
	t.free()
	c.free()


func _lost(e: Enemy) -> int:
	return e.health.max_hp - e.health.hp


func test_chain_card() -> void:
	print("\n[GROUP 8] Loi Tien: lightning jumps to the enemies next to the one hit")
	var t := _tower(ARROW_SCENE, 1, &"W1")
	var first := _grunt(Vector3(-3, 0, 0), "First")
	# In a line 3 m apart, so each jump reaches only the next one; the last is out of reach.
	var line: Array[Enemy] = []
	for i in 3:
		line.append(_grunt(Vector3(-6.0 - 3.0 * i, 0, 0), "L%d" % i))
	var far := _grunt(Vector3(-3, 0, 20), "Far")
	var shoot := func() -> void:
		for e: Enemy in [first, far] + line:
			e.health.hp = e.health.max_hp
		var p := ARROW_SHOT_SCENE.instantiate() as Projectile
		add_child(p)
		p.fire(Vector3.ZERO, first, 100, 20.0, t)
		p._hit(first)
	shoot.call()
	assert_true(_lost(line[0]) == 0, "no card: no lightning")
	for lv in [1, 2, 3]:
		_state.levels[TowerCards.CHAIN] = lv
		shoot.call()
		var struck := 0
		for e in line:
			struck += 1 if _lost(e) == 10 else 0
		assert_true(struck == lv and _lost(first) == 100, "card level %d: %d jump(s) of 10%%, the target takes the arrow once" % [lv, struck])
	assert_true(_lost(far) == 0, "an enemy out of reach is not struck")
	# Not a target of the tower, but lightning does not aim.
	line[0].besieging = true
	assert_true(not t._is_valid_target(line[0]), "the tower cannot aim at a hidden unit")
	shoot.call()
	assert_true(_lost(line[0]) == 10, "lightning still strikes it")
	line[0].besieging = false
	line[0]._invuln_timer = 5.0
	line[1].spawn_grace = true
	shoot.call()
	assert_true(_lost(line[0]) == 0 and _lost(line[1]) == 0, "invulnerable and spawning units are left out")
	_state.levels.erase(TowerCards.CHAIN)
	for e: Enemy in [first, far] + line:
		e.free()
	t.free()


func test_laser_card() -> void:
	print("\n[GROUP 9] Phao Laser: the toughest enemy anywhere, every 2 s")
	var t := _tower(CANNON_SCENE, 1, &"W3")
	var near := _grunt(Vector3(-5, 0, 0), "Near")
	var tough := _grunt(Vector3(-90, 0, 30), "Tough")
	tough.health.max_hp = 500000
	tough.health.hp = 500000
	await _frames()
	assert_true(t._pick_target() == near, "no card: the nearest enemy in range")
	_state.levels[TowerCards.LASER] = 1
	assert_true(t._pick_target() == tough, "with the card: the enemy with the most HP, out of the cannon's range")
	tough.health.hp = 50000
	assert_true(t._pick_target() == near, "it goes by the HP left")
	tough.health.hp = 500000
	tough.in_hazard_room = true
	assert_true(t._pick_target() == near, "not into the Hazard room")
	tough.in_hazard_room = false
	tough._invuln_timer = 5.0
	assert_true(t._pick_target() == near, "not at an invulnerable unit")
	tough._invuln_timer = 0.0
	for lv in [1, 2, 3]:
		_state.levels[TowerCards.LASER] = lv
		tough.health.hp = 500000
		tough.burn_timer = 0.0
		t.target = t._pick_target()
		t._start_shot()
		t._release_shot()
		var want := roundi(t._lv.damage * [1.2, 1.35, 1.5][lv - 1])
		assert_true(_lost(tough) == want, "card level %d hits for %d (got %d)" % [lv, want, _lost(tough)])
		assert_true(is_equal_approx(tough.burn_timer, 5.0) and is_equal_approx(tough.burn_per_tick * 5.0, t._lv.damage * [0.5, 0.65, 0.8][lv - 1]),
				"card level %d sets it on fire for 5 s" % lv)
		assert_true(get_tree().get_nodes_in_group(LaserHole.GROUP).size() == (1 if lv == 3 else 0), "shot %d: a hole only on the third" % lv)
	assert_true(_lost(near) == 0, "only the target is hit")
	# Runs the tower's own clock.
	var shots: Array[float] = []
	var clock := [0.0]
	t.laser_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots.append(clock[0]))
	t._cooldown = 0.0
	for i in 130:
		clock[0] += 0.05
		t._physics_process(0.05)
	assert_true(shots.size() == 4 and absf(shots[2] - shots[1] - 2.0) < 0.11, "one shot every 2 s (%s)" % [shots])
	_state.levels.erase(TowerCards.LASER)
	for hole in get_tree().get_nodes_in_group(LaserHole.GROUP):
		hole.free()
	near.free()
	tough.free()
	t.free()


func test_gravity_card() -> void:
	print("\n[GROUP 10c] Phao Trong Truong: a pulling shell instead of a shot every 5 s, no blast")
	var t := _tower(CANNON_SCENE, 1, &"W3")
	var alone := _grunt(Vector3(-5, 0, 0), "Alone")
	var a := _grunt(Vector3(-10, 0, 0), "A")
	var b := _grunt(Vector3(-11, 0, 1), "B")
	var far := _grunt(Vector3(-60, 0, 0), "Far")
	await _frames()
	var shots := func() -> Array: return get_tree().get_nodes_in_group(GravityShot.GROUP)
	assert_true(not t._throw_gravity() and shots.call().is_empty(), "no card: no gravity shell")
	_state.levels[TowerCards.GRAVITY] = 1
	assert_true(t._pick_crowded(2.5, false) in [a, b], "it goes where most enemies stand, not to the nearest one")
	# Counts the shells and gravity shells of 20 s on the tower's own clock.
	var clock := [0.0]
	var pulls: Array[float] = []
	var all_shots := [0]
	t.shot_released.connect(func(_from: Vector3, _to: Node3D) -> void: all_shots[0] += 1)
	t._gravity_t = 0.0
	t._cooldown = 0.0
	t.target = alone
	for i in 400:
		clock[0] += 0.05
		var before: int = shots.call().size()
		t._physics_process(0.05)
		if shots.call().size() > before:
			pulls.append(clock[0])
	assert_true(pulls.size() == 4, "one gravity shell every 5 s (%s)" % [pulls])
	assert_true(absi(all_shots[0] - 8) <= 1, "each takes the place of a shot: %d shots in 20 s at 0.4 a second" % all_shots[0])
	for node: Node in shots.call().slice(1):
		node.free()
	for e: Enemy in [alone, a, b, far]:
		e.health.hp = e.health.max_hp
	t.set_physics_process(false)
	var shot: GravityShot = shots.call()[0]
	shot.set_physics_process(false)
	while not shot.landed:
		shot.tick(0.05)
	assert_true(_lost(a) == 0 and _lost(b) == 0, "landing deals nothing by itself")
	for i in 40:
		if shot.is_queued_for_deletion():
			break
		shot.tick(0.05)
	var want := float(t._lv.damage)
	assert_true(absf(_lost(a) - want) <= 3.0 and _lost(a) == _lost(b), "each enemy in it takes 100%% of a shell in all (%d of %.1f)" % [_lost(a), want])
	assert_true(_lost(alone) == 0 and _lost(far) == 0, "nobody outside is hurt")
	assert_true(shot.is_queued_for_deletion(), "the field closes after 1.5 s")
	_state.levels.erase(TowerCards.GRAVITY)
	await _frames()
	for node: Node in [alone, a, b, far, t]:
		node.free()


## The enemy and the field are stepped by hand at the tick length of each game speed.
func test_gravity_pull_speed() -> void:
	print("\n[GROUP 10d] The gravity field pulls at the speed in the data at x1, x2 and x3")
	var pull := TowerCards.gravity_value(&"pull_speed", 1)
	for speed: int in [1, 2, 3]:
		var e := _grunt(Vector3(8.0, 0, 0), "Pulled%d" % speed)
		await _frames()
		var shot := GravityShot.new()
		shot.setup(Vector3.ZERO, Vector3.ZERO, 100.0, 1.0, 1.0, 20.0, pull, null)
		add_child(shot)
		shot.set_physics_process(false)
		while not shot.landed:
			shot.tick(0.01)
		var from := e.global_position.x
		var delta := speed / 60.0
		for i in roundi(1.0 / delta):
			shot.tick(delta)
			e._tick_sword_nudge(delta)
		var moved := from - e.global_position.x
		assert_true(absf(moved - pull) <= pull * 0.1, "x%d: %.2f m in 1 s of %.1f" % [speed, moved, pull])
		shot.free()
		e.free()


func test_laser_fires_add_up() -> void:
	print("\n[GROUP 10b] The fires of several cannons add up, each further one at half")
	var e := _grunt(Vector3.ZERO, "Burnt")
	var a := _tower(CANNON_SCENE, 1, &"W1")
	var b := _tower(CANNON_SCENE, 1, &"W2")
	var c := _tower(CANNON_SCENE, 1, &"W3")
	LaserHole.ignite(e, 50.0, 1.0, a)
	LaserHole.ignite(e, 50.0, 1.0, a)
	assert_true(is_equal_approx(e.burn_per_tick, 10.0), "the same cannon only refreshes its fire")
	LaserHole.ignite(e, 50.0, 1.0, b)
	assert_true(is_equal_approx(e.burn_per_tick, 15.0), "a second cannon adds half (%s)" % e.burn_per_tick)
	LaserHole.ignite(e, 100.0, 1.0, c)
	assert_true(is_equal_approx(e.burn_per_tick, 30.0), "the strongest fire counts whole, the others at half (%s)" % e.burn_per_tick)
	e._tick_status(2.5)
	LaserHole.ignite(e, 50.0, 1.0, a)
	e._tick_status(2.6)
	assert_true(is_equal_approx(e.burn_per_tick, 10.0), "only the cannon that keeps firing is left (%s)" % e.burn_per_tick)
	e._tick_status(2.5)
	assert_true(e.burn_timer == 0.0 and e._laser_fires.is_empty(), "then the fire is out")
	e.apply_burn(1500.0, 5.0, Enums.DamageType.PHYSICAL)
	assert_true(not LaserHole.ignite(e, 50.0, 1.0, a) and is_equal_approx(e.burn_per_tick, 300.0), "a stronger fire of another kind stays")
	e.burn_timer = 0.0
	e._laser_fires.clear()
	LaserHole.ignite(e, 80.0, 1.0, a)
	assert_true(not e.apply_burn(10.0, 5.0, Enums.DamageType.PHYSICAL) and is_equal_approx(e.burn_per_tick, 16.0) and e.burn_typeless,
			"a weak Burn sword does not put out a stronger laser fire (%s)" % e.burn_per_tick)
	assert_true(e.apply_burn(10.0, 5.0, Enums.DamageType.PHYSICAL, null, 10.0) and not e.burn_typeless,
			"a sword fire that is stronger with its multiplier takes over")
	e.hold_effect_ward(1.0)
	assert_true(e.burn_timer == 0.0 and e._laser_fires.is_empty() and not LaserHole.ignite(e, 80.0, 1.0, a)
			and not e.apply_commander_mark(0.2, 0.8, 5.0), "a ward keeps the laser fire and the mark off")
	await _frames()
	for node: Node in [e, a, b, c]:
		node.free()


func test_laser_hole() -> void:
	print("\n[GROUP 10] The laser's hole slows and burns whoever stands in it, for 6 s")
	var inside := _grunt(Vector3(0.5, 0, 0), "In")
	var outside := _grunt(Vector3(6, 0, 0), "Out")
	var hot := _grunt(Vector3(-0.5, 0, 0), "Hot")
	hot.apply_burn(900.0, 3.0, Enums.DamageType.PHYSICAL)
	var hole := LaserHole.new()
	hole.setup(1.5, 50.0, 1.0, null)
	add_child(hole)
	hole.set_physics_process(false)
	hole.tick(0.1)
	assert_true(is_equal_approx(inside.burn_per_tick, 10.0) and inside.burn_timer > 4.9, "an enemy in the hole catches fire")
	assert_true(is_equal_approx(inside.get_slow_factor(), 0.8) and outside.get_slow_factor() == 1.0, "it is slowed 20%, one outside is not")
	assert_true(is_equal_approx(_healed(inside), 50.0) and _healed(outside) == 100.0, "it heals half as much, one outside heals in full")
	assert_true(outside.burn_timer == 0.0, "one outside does not")
	assert_true(is_equal_approx(hot.burn_per_tick, 300.0), "a stronger fire is not replaced")
	for i in 5:
		inside._tick_status(1.0)
	assert_true(inside.get_slow_factor() == 1.0, "out of the hole the slow ends")
	assert_true(_lost(inside) == 50, "the fire deals its whole damage (%d)" % _lost(inside))
	hole.tick(5.8)
	assert_true(not hole.is_queued_for_deletion(), "the hole is there before 6 s")
	hole.tick(0.2)
	assert_true(hole.is_queued_for_deletion(), "and gone after")
	await _frames()
	for e: Enemy in [inside, outside, hot]:
		e.free()


func _commander_hit(e: Enemy) -> int:
	e.health.hp = e.health.max_hp
	var info := DamageInfo.outgoing(100.0, 1.0, Enums.DamageType.PHYSICAL)
	info.hit_by_commander = true
	return e.take_damage(info)


func test_smoke_card() -> void:
	print("\n[GROUP 14] Dan Khoi: a smoke shell every 6 s at the thickest group")
	var t := _tower(CANNON_SCENE, 1, &"W1")
	var near := _grunt(Vector3(-4, 0, 0), "Near")
	var a := _grunt(Vector3(-11, 0, 0), "A")
	var b := _grunt(Vector3(-11, 0, 1.2), "B")
	await _frames()
	var shots := func() -> Array: return get_tree().get_nodes_in_group(SmokeShot.GROUP)
	assert_true(not t._throw_smoke(), "no card: no smoke")
	_state.levels[TowerCards.SMOKE] = 1
	assert_true(t._throw_smoke() and shots.call().size() == 1, "with the card a smoke shell leaves")
	assert_true(is_equal_approx(t._smoke_t, 6.0) and not t._throw_smoke(), "the next one is 6 s away")
	var shot: SmokeShot = shots.call()[0]
	shot.set_physics_process(false)
	t._smoke_t = 0.0
	near.is_in_spawn_zone = true
	assert_true(not t._throw_smoke(), "none goes to a group that has smoke coming")
	near.is_in_spawn_zone = false
	shot.tick(shot._flight + 0.01)
	assert_true(shot.landed and is_equal_approx(a.weaken_pct, 0.25) and is_equal_approx(b.weaken_pct, 0.25), "the group in it is weakened")
	assert_true(is_equal_approx(_healed(a), 75.0) and _healed(near) == 100.0, "and heals 25% less, one outside does not")
	assert_true(near.weaken_pct == 0.0, "one outside is not")
	assert_true(_lost(a) == 0 and _lost(b) == 0 and a.get_slow_factor() == 1.0, "the smoke does nothing else")
	a._tick_status(0.6)
	assert_true(a.get_weaken_mult() == 1.0, "out of the smoke it hits as hard as before")
	shot.tick(3.2)
	assert_true(not shot.is_queued_for_deletion() and t._throw_smoke(), "a cloud about to go lets the next one come")
	shot.tick(0.9)
	assert_true(shot.is_queued_for_deletion(), "the cloud is gone after 4 s")
	_state.levels.erase(TowerCards.SMOKE)
	for node: Node in shots.call():
		node.free()
	for node: Node in [near, a, b, t]:
		node.free()


func test_smoke_leaves_covered_out() -> void:
	print("\n[GROUP 14d] Dan Khoi: a second cannon smokes the thickest group that has none")
	_state.levels[TowerCards.SMOKE] = 1
	var first := _tower(CANNON_SCENE, 1, &"W1")
	var second := _tower(CANNON_SCENE, 1, &"W2")
	var units: Array[Enemy] = []
	for i in 4:
		units.append(_grunt(Vector3(-10, 0, float(i) - 1.5), "Smoked%d" % i))
	for i in 3:
		units.append(_grunt(Vector3(10, 0, float(i) - 1.0), "Clear%d" % i))
	units.append(_grunt(Vector3(0, 0, 8), "Alone"))
	await _frames()
	var names: Array[String] = []
	for t: Tower in [first, second]:
		t.shot_released.connect(func(_from: Vector3, to: Node3D) -> void: names.append(String(to.name)))
	assert_true(first._throw_smoke() and names[0].begins_with("Smoked"), "the first goes to the 4 (%s)" % [names])
	assert_true(second._throw_smoke() and names[1].begins_with("Clear"), "the second to the 3 without smoke (%s)" % [names])
	second._smoke_t = 0.0
	assert_true(second._throw_smoke() and names[2] == "Alone", "the next to the one left (%s)" % [names])
	second._smoke_t = 0.0
	assert_true(not second._throw_smoke(), "none when everyone has smoke")
	_state.levels.erase(TowerCards.SMOKE)
	for node: Node in get_tree().get_nodes_in_group(SmokeShot.GROUP):
		node.free()
	for unit in units:
		unit.free()
	first.free()
	second.free()


## HP a heal of 100 gives e; its HP is put back.
func _healed(e: Enemy) -> float:
	var top := e.health.max_hp
	var before := e.health.get_precise_hp()
	e.health.max_hp = 100000
	e.health.hp = 1000
	var got := e.health.heal_fractional(100.0)
	e.health.max_hp = top
	e.health._precise_hp = before
	return got


func test_heal_cut() -> void:
	print("\n[GROUP 14c] Healing cuts: the strongest counts, they never add up")
	var e := _grunt(Vector3.ZERO, "Heal")
	e.apply_heal_cut(0.25, 2.0, TowerCards.FROST)
	e.apply_heal_cut(0.25, 0.5, TowerCards.SMOKE)
	assert_true(is_equal_approx(_healed(e), 75.0), "frost and smoke together still cut 25%")
	e.apply_heal_cut(0.5, 0.5, TowerCards.LASER)
	assert_true(is_equal_approx(_healed(e), 50.0), "in the fire hole it is 50%")
	e._tick_status(0.6)
	assert_true(is_equal_approx(_healed(e), 75.0), "out of the hole the frost's 25% is left")
	e._tick_status(1.5)
	assert_true(_healed(e) == 100.0, "then it heals in full")
	e.apply_heal_cut(0.5, 1.0, TowerCards.LASER)
	e.hold_effect_ward(1.0)
	assert_true(_healed(e) == 100.0 and not e.apply_heal_cut(0.5, 1.0, TowerCards.LASER), "a ward keeps it off")
	e.free()


func test_weaken() -> void:
	print("\n[GROUP 14b] A weakened unit deals less to towers, the Fortress and the commander")
	var e := _grunt(Vector3.ZERO, "Weak")
	var t := _tower(ARROW_SCENE, 1, &"W1")
	var hit := func() -> DamageInfo: return DamageInfo.new(40, Enums.DamageType.PHYSICAL, e)
	var plain := t.take_damage(hit.call())
	var gate := StructureDamage.apply_fortress(hit.call(), get_tree()).amount
	e.apply_weaken(0.25, 1.0)
	var weak := t.take_damage(hit.call())
	assert_true(plain > 0 and absi(weak - roundi(plain * 0.75)) <= 1, "a tower loses %d instead of %d" % [weak, plain])
	var weak_gate := StructureDamage.apply_fortress(hit.call(), get_tree()).amount
	assert_true(absi(weak_gate - roundi(gate * 0.75)) <= 1, "the Fortress is hit for %d instead of %d" % [weak_gate, gate])
	assert_true(t.take_damage(DamageInfo.true_damage(10, e)) == 10, "true damage stays")
	e.apply_weaken(0.25, 1.0)
	assert_true(is_equal_approx(e.get_weaken_mult(), 0.75), "it never adds up")
	var cmd := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(cmd)
	cmd.set_physics_process(false)
	cmd.health.max_hp = 1000
	var losses: Array[int] = []
	for pct: float in [0.0, 0.25]:
		e.weaken_pct = pct
		cmd.health.hp = 1000
		cmd.take_damage(hit.call())
		losses.append(1000 - cmd.health.hp)
	assert_true(losses[0] > 0 and absi(losses[1] - roundi(losses[0] * 0.75)) <= 1, "the commander loses %d instead of %d" % [losses[1], losses[0]])
	e.hold_effect_ward(1.0)
	assert_true(e.get_weaken_mult() == 1.0 and not e.apply_weaken(0.25, 1.0), "a ward keeps it off")
	for node: Node in [cmd, e, t]:
		node.free()


func test_mark_card() -> void:
	print("\n[GROUP 11] Ten Chi Diem: weak fast arrows, more damage from the commander")
	var t := _tower(ARROW_SCENE, 1, &"W1")
	var e := _grunt(Vector3(-3, 0, 0), "Marked")
	e.health.max_hp = 5000
	e.health.hp = 5000
	var gap := t._shot_gap()
	var hit := func() -> void:
		var p := ARROW_SHOT_SCENE.instantiate() as Projectile
		add_child(p)
		p.fire(Vector3.ZERO, e, 10, 20.0, t)
		p._hit(e)
	hit.call()
	assert_true(e.mark_timer == 0.0 and t._shot_damage() == t._lv.damage, "no card: no mark, full damage")
	_state.levels[TowerCards.MARK] = 1
	assert_true(t._shot_damage() == roundi(t._lv.damage * 0.3), "arrows lose 70%% of their damage (%d of %d)" % [t._shot_damage(), t._lv.damage])
	assert_true(is_equal_approx(t._shot_gap() * 1.1, gap), "and leave 10% faster")
	var cannon := _tower(CANNON_SCENE, 1, &"W3")
	assert_true(cannon._shot_damage() == cannon._lv.damage, "cannons are not touched")
	for want: int in [120, 140, 160, 180, 180]:
		hit.call()
		var got := _commander_hit(e)
		assert_true(got == want, "the commander's 100 deals %d (got %d)" % [want, got])
	e.health.hp = e.health.max_hp
	assert_true(e.take_damage(DamageInfo.outgoing(100.0, 1.0, Enums.DamageType.PHYSICAL, t)) == 100, "a tower's hit is not raised")
	e._tick_status(4.0)
	hit.call()
	e._tick_status(4.0)
	assert_true(_commander_hit(e) == 180, "a new arrow starts the 5 s over")
	e._tick_status(1.1)
	assert_true(_commander_hit(e) == 100 and e.mark_pct == 0.0, "after 5 s the whole mark is gone")
	_state.levels.erase(TowerCards.MARK)
	e.free()
	cannon.free()
	t.free()


func test_giant_card() -> void:
	print("\n[GROUP 12] Cu Tien: a giant arrow every 10 / 7 / 5 shots")
	var pool := get_tree().get_first_node_in_group(&"projectile_pool") as ProjectilePool
	var own_pool := pool == null
	if own_pool:
		pool = ProjectilePool.new()
		add_child(pool)
	var t := _tower(ARROW_SCENE, 1, &"W1")
	var e := _grunt(Vector3(-3, 0, 0), "Close")
	var base := t._lv.attack_range
	for lv in [1, 2, 3]:
		_state.levels[TowerCards.GIANT] = lv
		var every: int = [10, 7, 5][lv - 1]
		var size: float = [2.0, 3.0, 5.0][lv - 1]
		t._shots_since_giant = 0
		t._refresh_giant()
		var giants: Array[int] = []
		var fine := true
		for i in range(1, every * 2 + 1):
			t.target = e
			t._start_shot()
			t._release_shot()
			var p := pool._active.back() as ArrowProjectile
			if p._size > 1.0:
				giants.append(i)
				fine = fine and p._size == size and p.damage == t._lv.damage and is_equal_approx(p.get_node("Model").scale.x, size)
			else:
				fine = fine and p.damage == t._lv.damage and is_equal_approx(p.get_node("Model").scale.x, 1.0)
			t._release_t = -1.0
			pool.release_all()
		assert_true(giants.size() == 2 and giants[0] == every and giants[1] == every * 2, "card level %d: shots %s are giant" % [lv, giants])
		assert_true(fine, "card level %d: %d times the size at the damage of a normal arrow" % [lv, int(size)])
	t._shots_since_giant = 0
	t._refresh_giant()
	e.global_position = Vector3(-base * 1.3, 0, 0)
	e.force_update_transform()
	assert_true(not t._is_valid_target(e), "a normal arrow does not reach past the range")
	t._shots_since_giant = 4
	t._refresh_giant()
	assert_true(t._is_valid_target(e) and is_equal_approx((t.range_shape.shape as CylinderShape3D).radius, base * 1.5), "a giant one goes 1.5 times as far")
	assert_true(is_equal_approx(t.get_attack_range(), base), "the range shown stays the tower's own")
	_state.levels.erase(TowerCards.GIANT)
	t._refresh_giant()
	assert_true(not t._is_valid_target(e), "without the card the range is back")
	e.free()
	t.free()
	if own_pool:
		pool.free()


func test_giant_volley() -> void:
	print("\n[GROUP 12b] Cu Tien: the normal arrows of a volley keep the normal range")
	_state.levels[TowerCards.GIANT] = 3
	var t := _tower(ARROW_SCENE, 3, &"W1")
	var near := _grunt(Vector3(-10, 0, 0), "Near")
	var beyond := _grunt(Vector3(-t._lv.attack_range * 1.25, 0, 0), "Beyond")
	await _frames()
	var names: Array[String] = []
	t.shot_released.connect(func(_from: Vector3, to: Node3D) -> void: names.append(String(to.name)))
	# The 4th volley: the one after it opens with the giant arrow.
	t._shots_since_giant = 3
	t.target = t._pick_target()
	t._start_shot()
	for i in t._lv.arrows_per_volley:
		t._release_shot()
		# Scans go on between the arrows of a volley.
		await _frames()
		t._scan()
	assert_true(names.size() == 3 and not names.has("Beyond"), "no arrow of the volley flies past the range (%s)" % [names])
	assert_true(t.giant_mult == 5.0 and is_equal_approx((t.range_shape.shape as CylinderShape3D).radius, t._lv.attack_range * 1.5),
			"after the volley the tower looks further for its giant arrow")
	(get_tree().get_first_node_in_group(&"projectile_pool") as ProjectilePool).release_all()
	_state.levels.erase(TowerCards.GIANT)
	for node: Node in [near, beyond, t]:
		node.free()


func test_giant_aims_at_crowd() -> void:
	print("\n[GROUP 12c] Cu Tien: the giant arrow goes to the thickest group, the others to the nearest")
	var t := _tower(ARROW_SCENE, 1, &"W1")
	var units: Array[Enemy] = [_grunt(Vector3(-4, 0, 0), "Alone")]
	for i in 4:
		units.append(_grunt(Vector3(-15, 0, float(i) - 1.5), "Group%d" % i))
	await _frames()
	_state.levels[TowerCards.GIANT] = 1
	t._shots_since_giant = 0
	assert_true(t._pick_target() == units[0], "a normal arrow takes the nearest")
	t._shots_since_giant = 9
	var e := t._pick_target()
	assert_true(e != null and String(e.name).begins_with("Group"), "the giant one takes the group")
	_state.levels.erase(TowerCards.GIANT)
	t.free()
	for unit in units:
		unit.free()


func test_crowd_count() -> void:
	print("\n[GROUP 12e] The crowd count agrees with measuring every hurt box")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var units: Array[Enemy] = []
	for i in 40:
		var e := _grunt(Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)), "Crowd%d" % i)
		e.rotation.y = rng.randf_range(0.0, TAU)
		if i % 4 == 0:
			# A wide body whose hurt box is not over its position.
			var shape_node := e.get_node(^"HurtBox/CollisionShape3D") as CollisionShape3D
			var box := BoxShape3D.new()
			box.size = Vector3(1.0, 2.0, 3.0)
			shape_node.shape = box
			shape_node.position += Vector3(0.0, 0.0, 2.0)
		units.append(e)
	await _frames()
	for radius: float in [0.5, 2.5, 3.5]:
		var want := PackedInt32Array()
		for e in units:
			want.append(units.filter(func(other: Enemy) -> bool:
				return other != e and other.flat_hit_distance_sq(e.global_position) <= radius * radius).size())
		assert_true(Tower._count_neighbours(units, radius) == want, "radius %.1f: the same count for all 40" % radius)
	for unit in units:
		unit.free()


func test_giant_throws_back() -> void:
	print("\n[GROUP 12d] Cu Tien: everyone round the hit is stunned and thrown back, only the target is hurt")
	var t := _tower(ARROW_SCENE, 1, &"W1")
	for lv in [1, 2, 3]:
		_state.levels[TowerCards.GIANT] = lv
		var hit := _grunt(Vector3(-10, 0, 0), "Hit")
		var beside := _grunt(Vector3(-10, 0, 1.5), "Beside")
		var away := _grunt(Vector3(-10, 0, -9), "Away")
		var units: Array[Enemy] = [hit, beside, away]
		await _frames()
		var from: Array[Vector3] = [hit.global_position, beside.global_position, away.global_position]
		var p := ARROW_SHOT_SCENE.instantiate() as ArrowProjectile
		add_child(p)
		p.fire(Vector3.ZERO, hit, 8, 20.0, t)
		p.set_size(2.0)
		p.global_position = hit.global_position
		p._hit(hit)
		assert_true(_lost(hit) == 8 and _lost(beside) == 0, "card level %d: normal damage, to the target only" % lv)
		assert_true(is_equal_approx(hit.stagger_timer, TowerCards.giant_value(&"stun", lv)) and beside.stagger_timer > 0.0
				and away.stagger_timer == 0.0, "card level %d: the group is stunned, not the one away" % lv)
		# The push alone: the stagger code of the unit on a flat floor.
		var step := 1.0 / 60.0
		while hit.stagger_timer > step * 1.5:
			for unit: Enemy in [hit, beside]:
				unit._physics_process(step)
			await get_tree().physics_frame
		var gone := hit.global_position - from[0]
		var push := TowerCards.giant_value(&"push", lv)
		assert_true(gone.x < 0.0 and absf(Vector2(gone.x, gone.z).length() - push) < 0.5, "card level %d: thrown %.2f m of %.1f away from the tower" % [lv, gone.length(), push])
		assert_true(beside.global_position.z > from[1].z + 0.3, "card level %d: the one beside also goes outwards" % lv)
		# No second throw while the stun's immunity lasts.
		assert_true(not hit.apply_stun_push(Vector3.LEFT, 0.5), "card level %d: not thrown again right away" % lv)
		for unit in units:
			unit.free()
	_state.levels.erase(TowerCards.GIANT)
	t.free()


func test_shock_stacks() -> void:
	print("\n[GROUP 8c] Loi Tien: five zaps stun")
	_state.levels[TowerCards.CHAIN] = 1
	var t := _tower(ARROW_SCENE, 1, &"W1")
	var first := _grunt(Vector3(-3, 0, 0), "First")
	var next := _grunt(Vector3(-6, 0, 0), "Next")
	for i in 4:
		t.strike_chain(first, 100.0)
	assert_true(next.shock_stacks == 4 and next.stagger_timer == 0.0 and first.shock_stacks == 0, "four zaps only count, on the one struck")
	next._tick_status(4.1)
	assert_true(next.shock_stacks == 0, "they are gone after 4 s without a new one")
	for i in 5:
		t.strike_chain(first, 100.0)
	assert_true(is_equal_approx(next.stagger_timer, 1.0) and next.shock_stacks == 0, "the fifth stuns for 1 s and the count starts over")
	t.strike_chain(first, 100.0)
	assert_true(next.shock_stacks == 0, "none is added while it cannot be stunned again")
	_state.levels.erase(TowerCards.CHAIN)
	for node: Node in [first, next, t]:
		node.free()


func test_chain_veiled_bat() -> void:
	print("\n[GROUP 8b] Loi Tien: lightning is not spent on a bat nothing from a tower can hurt")
	var t := _tower(ARROW_SCENE, 1, &"W1")
	var first := _grunt(Vector3(-3, 0, 0), "First")
	var bat := BAT_SCENE.instantiate() as Enemy
	bat.position = Vector3(-5, 0, 0)
	add_child(bat)
	bat.set_physics_process(false)
	bat.spawn_grace = false
	bat.is_in_spawn_zone = false
	var next := _grunt(Vector3(-7, 0, 0), "Next")
	await _frames()
	assert_true(bat.is_hidden_from_towers() and bat.can_be_targeted(), "the bat is on its way, veiled")
	_state.levels[TowerCards.CHAIN] = 1
	t.strike_chain(first, 100.0)
	assert_true(_lost(next) == 10, "the jump goes to the enemy it can hurt (%d)" % _lost(next))
	_state.levels.erase(TowerCards.CHAIN)
	for node: Node in [first, bat, next, t]:
		node.free()


func test_laser_fire_of_fallen_tower() -> void:
	print("\n[GROUP 10d] The hole of a fallen cannon still counts as that cannon's fire")
	var e := _grunt(Vector3.ZERO, "Burnt")
	var t := _tower(CANNON_SCENE, 1, &"W1")
	var hole := LaserHole.new()
	hole.setup(1.5, 50.0, 1.0, t)
	add_child(hole)
	hole.set_physics_process(false)
	LaserHole.ignite(e, 50.0, 1.0, t)
	t.free()
	hole.tick(0.1)
	assert_true(is_equal_approx(e.burn_per_tick, 10.0), "one cannon's fire stays one cannon's fire (%s)" % e.burn_per_tick)
	hole.free()
	e.free()


func test_tower_gone_under_a_chaser() -> void:
	print("\n[GROUP 13] A tower removed while a unit walks up to it")
	var t := _tower(ARROW_SCENE, 1, &"W1")
	var e := _grunt(Vector3(-20, 0, 0), "Chaser")
	e.current_state = Enums.EnemyState.CHASE
	e.current_target = t
	t.free()
	# A script error inside would give back 0 instead of a speed factor.
	assert_true(GameConfig.lane_march_mult > 1.0 and e._march_target_mult() >= 1.0, "the unit still reads its march speed")
	e.free()
