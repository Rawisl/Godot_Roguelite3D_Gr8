extends Node

## Poise and the melee rhythm (docs: poise of the units and the melee rhythm): sword hits take
## poise, a broken unit is pushed by every sword hit for enemy_poise_break_time, bosses never
## break, the third combo hit no longer pushes, the commander steps on each swing and recovers
## after the third hit, and only a knockback cuts its swing short.

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const BRUTE_SCENE: PackedScene = preload("res://entities/enemy/brute.tscn")
const COMMANDER_SCENE: PackedScene = preload("res://entities/commander/commander.tscn")
const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	await get_tree().process_frame
	test_poise_data()
	test_grunt_breaks_after_three_poise()
	test_poise_stays_until_the_break()
	test_brute_pushed_only_when_broken()
	test_boss_never_breaks()
	test_other_sources_take_no_poise()
	await test_sword_takes_poise_and_hit3_no_longer_pushes()
	await test_commander_rhythm()
	await test_knockback_interrupts_swing()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _unit(scene: PackedScene, pos: Vector3 = Vector3(5.0, 0.0, 0.0)) -> Enemy:
	var e := scene.instantiate() as Enemy
	add_child(e)
	e.set_physics_process(false)
	e.spawn_grace = false
	e.is_in_spawn_zone = false
	e.global_position = pos
	return e


## A sword-like hit: 1 damage, the given poise, pushing along +X.
func _sword(poise: int) -> DamageInfo:
	var info := DamageInfo.new(1, Enums.DamageType.SLASH, null, 0.0, Vector3.RIGHT)
	info.poise_damage = poise
	return info


func _winding(e: Enemy) -> void:
	e.change_state(Enums.EnemyState.ATTACK)
	e.attack_windup_timer = 0.2


func test_poise_data() -> void:
	print("\n[CASE] poise values")
	var low: int = (load("res://data/enemies/grunt.tres") as EnemyData).poise
	var high: int = (load("res://data/enemies/brute.tres") as EnemyData).poise
	var stats := load("res://data/config/commander_stats.tres") as CharacterStats
	assert_true(low == 3 and high == 9, "Grunt 3, Brute 9 (%d, %d)" % [low, high])
	assert_true([stats.poise_hit1, stats.poise_hit2, stats.poise_hit3] == [1, 1, 2], "Sword hits take 1, 1, 2")
	for id in [&"grunt", &"archer", &"sniper", &"assassin", &"rider", &"undead", &"suicide_squad"]:
		var p: int = (load("res://data/enemies/%s.tres" % id) as EnemyData).poise
		assert_true(p >= 3 * stats.poise_hit1, "%s poise %d >= 3 x a plain hit" % [id, p])
	for id in [&"brute", &"knight", &"captain"]:
		var p: int = (load("res://data/enemies/%s.tres" % id) as EnemyData).poise
		assert_true(p >= 3 * low, "%s poise %d >= 3 x the low poise" % [id, p])


func test_grunt_breaks_after_three_poise() -> void:
	print("\n[CASE] a Grunt breaks at 3 poise")
	var g := _unit(GRUNT_SCENE)
	_winding(g)
	g.take_damage(_sword(1))
	g.take_damage(_sword(1))
	assert_true(not g.is_poise_broken() and g.current_state == Enums.EnemyState.ATTACK, "2 poise: no break, the wind-up goes on")
	assert_true(g.attack_windup_timer > 0.0, "The wind-up is not cancelled")
	g.take_damage(_sword(1))
	assert_true(g.is_poise_broken(), "3 poise: broken")
	assert_true(is_equal_approx(g.poise_break_timer, GameConfig.enemy_poise_break_time), "Broken for %.1f s" % GameConfig.enemy_poise_break_time)
	assert_true(g.current_state == Enums.EnemyState.STAGGER and g.attack_windup_timer == 0.0, "The breaking hit cancels the wind-up and pushes")
	assert_true(g.velocity.x > 0.0, "Pushed along the hit")
	assert_true(is_equal_approx(g.stagger_timer, GameConfig.enemy_poise_push_stagger), "Short push stagger")
	assert_true(g._markers != null and g._markers.is_poise_mark_visible(), "The break mark shows")
	# The push ends without knockback immunity.
	g.stagger_timer = 0.0
	g._physics_process(0.016)
	assert_true(g.knockback_immunity_timer == 0.0, "No knockback immunity after the push")
	# A new swing inside the break is cut by the next sword hit.
	_winding(g)
	g.take_damage(_sword(1))
	assert_true(g.current_state == Enums.EnemyState.STAGGER and g.attack_windup_timer == 0.0, "Broken: each hit cancels the swing and pushes again")
	g._tick_poise(GameConfig.enemy_poise_break_time)
	assert_true(not g.is_poise_broken() and g.poise_left == g.max_poise(), "After the break the poise is full")
	assert_true(not g._markers.is_poise_mark_visible(), "The mark hides")
	g.free()


func test_poise_stays_until_the_break() -> void:
	print("\n[CASE] poise taken stays")
	var g := _unit(GRUNT_SCENE)
	g.take_damage(_sword(2))
	for i in range(10):
		g._tick_poise(1.0)
	assert_true(g.poise_left == 1, "10 s later 1 poise is left (%d)" % g.poise_left)
	g.take_damage(_sword(1))
	assert_true(g.is_poise_broken(), "One more poise breaks it")
	g.free()


func test_brute_pushed_only_when_broken() -> void:
	print("\n[CASE] Brute: knockback immune, pushed when broken")
	var b := _unit(BRUTE_SCENE)
	b.change_state(Enums.EnemyState.CHASE)
	for i in range(8):
		b.take_damage(_sword(1))
	assert_true(not b.is_poise_broken() and b.current_state != Enums.EnemyState.STAGGER, "8 poise: not broken, not pushed")
	b.take_damage(_sword(1))
	assert_true(b.is_poise_broken() and b.current_state == Enums.EnemyState.STAGGER, "9 poise: broken and pushed despite knockback_immune")
	b.free()


func test_boss_never_breaks() -> void:
	print("\n[CASE] bosses have no poise")
	var boss := BULWARK_SCENE.instantiate() as Enemy
	add_child(boss)
	boss.set_physics_process(false)
	boss.spawn_grace = false
	assert_true(boss.max_poise() == 0, "Boss poise 0")
	for i in range(20):
		boss.take_damage(_sword(2))
	assert_true(not boss.is_poise_broken(), "20 sword hits never break the boss")
	boss.free()


func test_other_sources_take_no_poise() -> void:
	print("\n[CASE] skills and towers take no poise")
	var g := _unit(GRUNT_SCENE)
	for i in range(5):
		g.take_damage(DamageInfo.new(1, Enums.DamageType.PIERCE, null, 0.0, Vector3.RIGHT))
	assert_true(g.poise_left == -1 or g.poise_left == g.max_poise(), "Hits without poise damage leave the poise full")
	assert_true(not g.is_poise_broken(), "Not broken")
	g.free()


func test_sword_takes_poise_and_hit3_no_longer_pushes() -> void:
	print("\n[CASE] the commander's sword")
	var c := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(c)
	c.set_physics_process(false)
	c.global_position = Vector3.ZERO
	var g := _unit(GRUNT_SCENE, Vector3(1.2, 0.0, 0.0))
	g.change_state(Enums.EnemyState.CHASE)
	await get_tree().physics_frame
	c.aim_dir = Vector3.RIGHT
	c._attack_strike_dir = Vector3.RIGHT
	c._execute_sword_strike(3)
	assert_true(g.poise_left == g.max_poise() - c.stats.poise_hit3, "Hit 3 takes %d poise" % c.stats.poise_hit3)
	assert_true(g.current_state != Enums.EnemyState.STAGGER, "Hit 3 does not push an unbroken unit")
	c._execute_sword_strike(1)
	assert_true(g.is_poise_broken() and g.current_state == Enums.EnemyState.STAGGER, "The next hit breaks and pushes")
	g.free()
	c.free()


func test_commander_rhythm() -> void:
	print("\n[CASE] step, recovery after hit 3, dodge")
	var c := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(c)
	c.set_physics_process(false)
	c.global_position = Vector3(0.0, 0.0, 30.0)
	await get_tree().physics_frame
	c.aim_dir = Vector3.RIGHT
	c._start_attack(1)
	assert_true(c._shift_timer > 0.0 and c._shift_velocity.x > 0.0, "A swing with nobody in reach steps forward")
	c._interrupt_attack()
	var g := _unit(GRUNT_SCENE, c.global_position + Vector3(1.2, 0.0, 0.0))
	await get_tree().physics_frame
	c._start_attack(1)
	assert_true(c._shift_timer <= 0.0, "No step with an enemy already in reach")
	c._interrupt_attack()
	g.free()

	c._start_attack(3)
	c._end_attack()
	assert_true(c.is_move_locked(), "After hit 3: no walking")
	assert_true(is_equal_approx(c.attack_lock_left(), c.stats.combo_hit3_attack_lock), "After hit 3: no swing for %.1f s" % c.stats.combo_hit3_attack_lock)
	assert_true(c._shift_velocity.x < 0.0, "Recoils back")
	c._try_attack()
	assert_true(not c.is_attacking, "A swing in the lock is refused")
	c._update_cooldowns_and_timers(c.stats.combo_hit3_move_lock + 0.01)
	assert_true(not c.is_move_locked() and c.attack_lock_left() > 0.0, "At 0.2 s walking is free, the swing still locked")
	c._update_cooldowns_and_timers(c.stats.combo_hit3_attack_lock)
	assert_true(c.attack_lock_left() == 0.0, "At 0.5 s the swing is free")
	c._try_attack()
	assert_true(c.is_attacking, "Swings again after the lock")
	c._interrupt_attack()

	# A dodge is free at once and lifts only the move lock.
	c._start_attack(3)
	c._end_attack()
	var cam := Camera3D.new()
	add_child(cam)
	c._try_dodge(cam)
	assert_true(c.is_dodging, "Dodge right after hit 3")
	assert_true(not c.is_move_locked(), "The dodge lifts the move lock")
	assert_true(c.attack_lock_left() > 0.0, "The swing still waits for 0.5 s")
	c._end_dodge()
	cam.free()
	c.free()


func test_knockback_interrupts_swing() -> void:
	print("\n[CASE] only a knockback interrupts the swing")
	var c := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(c)
	c.set_physics_process(false)
	await get_tree().physics_frame
	c.aim_dir = Vector3.RIGHT
	c._start_attack(1)
	c.take_damage(DamageInfo.new(3, Enums.DamageType.SLASH, null, 0.0, Vector3.LEFT))
	assert_true(c.is_attacking, "A plain hit does not interrupt the swing")
	c.take_damage(DamageInfo.new(3, Enums.DamageType.SLASH, null, 1.5, Vector3.LEFT))
	assert_true(not c.is_attacking, "A knockback interrupts the swing")
	var knight := load("res://data/enemies/knight.tres") as EnemyData
	var bomber := load("res://data/enemies/suicide_squad.tres") as EnemyData
	var captain := load("res://data/enemies/captain.tres") as EnemyData
	assert_true(is_equal_approx(knight.knockback_force, 1.5), "Knight pushes 1.5")
	assert_true(is_equal_approx(bomber.explode_knockback, 2.5), "Bomber blast pushes 2.5")
	assert_true(is_equal_approx(captain.explode_knockback, 2.0), "Captain bomb pushes 2.0")
	for id in [&"grunt", &"archer", &"sniper", &"assassin", &"rider", &"undead"]:
		var d := load("res://data/enemies/%s.tres" % id) as EnemyData
		assert_true(d.knockback_force == 0.0 and d.impact_knockback == 0.0 and d.explode_knockback == 0.0, "%s does not push" % id)
	c.free()
