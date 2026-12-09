extends Node3D

## Headless checks for the tower rework: Arrow volleys, Cannon shell scale, and the two passive
## tower cards (Trong thuong wound, Bang gia slow) plus the rule that towers never push or stagger.

const ARROW_SCENE: PackedScene = preload("res://entities/tower/arrow.tscn")
const CANNON_SCENE: PackedScene = preload("res://entities/tower/cannon.tscn")
const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const POOL_SCENE: PackedScene = preload("res://entities/projectile/projectile_pool.tscn")
const ARROW_SHOT_SCENE: PackedScene = preload("res://entities/projectile/arrow_projectile.tscn")
const CANNON_SHOT_SCENE: PackedScene = preload("res://entities/projectile/cannon_projectile.tscn")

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
		p.fire(Vector3.ZERO, g, 10, Enums.DamageType.BLAST, 12.0, t)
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
	p.fire(Vector3.ZERO, g, 5, Enums.DamageType.PIERCE, 20.0, t)
	p._hit(g)
	assert_true(g.wound_pct == 0.0, "no card: no wound")
	for lv in [1, 2, 3]:
		_state.levels[TowerCards.WOUND] = lv
		g.wound_pct = 0.0
		g.wound_timer = 0.0
		var q := ARROW_SHOT_SCENE.instantiate() as Projectile
		add_child(q)
		q.fire(Vector3.ZERO, g, 5, Enums.DamageType.PIERCE, 20.0, t)
		q._hit(g)
		var want: float = [0.05, 0.10, 0.20][lv - 1]
		assert_true(is_equal_approx(g.wound_pct, want) and g.wound_timer > 2.5, "card level %d wounds %.0f%% for 3 s" % [lv, want * 100.0])
	g.wound_timer = 1.0
	var q2 := ARROW_SHOT_SCENE.instantiate() as Projectile
	add_child(q2)
	q2.fire(Vector3.ZERO, g, 5, Enums.DamageType.PIERCE, 20.0, t)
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
	p.fire(Vector3(0, 0, 0), g, 5, Enums.DamageType.BLAST, 12.0, t)
	p.explode(Vector3.ZERO)
	assert_true(g.slow_pct == 0.0, "no card: no slow")
	for lv in [1, 2, 3]:
		_state.levels[TowerCards.FROST] = lv
		g._slows.clear()
		var q := CANNON_SHOT_SCENE.instantiate() as CannonProjectile
		add_child(q)
		q.fire(Vector3.ZERO, g, 5, Enums.DamageType.BLAST, 12.0, t)
		q.explode(Vector3.ZERO)
		var want: float = [0.10, 0.20, 0.30][lv - 1]
		assert_true(is_equal_approx(g.slow_pct, want), "card level %d slows %.0f%% (got %.2f)" % [lv, want * 100.0, g.slow_pct])
	# The card combines with another source: smallest first, then x (1 + y).
	g._slows.clear()
	g.apply_slow(0.20, 2.0, -1, &"vortex")
	g.apply_slow(0.30, 2.0, -1, &"frost_card")
	assert_true(is_equal_approx(g.slow_pct, 0.26), "20%% and 30%% combine to 26%% (got %.3f)" % g.slow_pct)
	_state.levels.erase(TowerCards.FROST)
	g.free()
	t.free()


func test_no_crowd_control() -> void:
	print("\n[GROUP 7] Towers never knock back or stagger")
	var t := _tower(ARROW_SCENE, 3, &"W1")
	var c := _tower(CANNON_SCENE, 3, &"W3")
	var g := _grunt(Vector3(-1, 0, 0), "C")
	var before := g.global_position
	var hp0: int = g.health.hp
	var p := ARROW_SHOT_SCENE.instantiate() as Projectile
	add_child(p)
	p.fire(Vector3.ZERO, g, 8, Enums.DamageType.PIERCE, 20.0, t)
	p._hit(g)
	var q := CANNON_SHOT_SCENE.instantiate() as CannonProjectile
	add_child(q)
	q.fire(Vector3.ZERO, g, 20, Enums.DamageType.BLAST, 12.0, c)
	q.explode(Vector3.ZERO)
	assert_true(g.health.hp < hp0, "both shots hurt the enemy")
	assert_true(g.global_position.is_equal_approx(before) and g.knockback_immunity_timer == 0.0, "no knockback from towers")
	assert_true(g.stagger_timer == 0.0 and g.stun_immunity_timer == 0.0, "no stagger from towers")
	g.free()
	t.free()
	c.free()
