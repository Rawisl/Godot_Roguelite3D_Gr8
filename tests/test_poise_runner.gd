extends Node

## Poise and the melee rhythm (docs: poise of the units and the melee rhythm): sword hits take
## poise, a broken unit is pushed by every sword hit for enemy_poise_break_time, bosses never
## break, the third combo hit no longer pushes, the commander steps on each swing and recovers
## after the seventh hit, and only a knockback cuts its swing short.

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const BRUTE_SCENE: PackedScene = preload("res://entities/enemy/brute.tscn")
const COMMANDER_SCENE: PackedScene = preload("res://entities/commander/commander.tscn")
const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const UNDEAD_SCENE: PackedScene = preload("res://entities/enemy/undead.tscn")

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	await get_tree().process_frame
	test_poise_data()
	test_grunt_breaks_after_three_poise()
	test_poise_stays_until_the_break()
	test_sword_nudge()
	test_brute_pushed_only_when_broken()
	test_boss_never_breaks()
	test_other_sources_take_no_poise()
	await test_sword_takes_poise_and_hit3_no_longer_pushes()
	await test_commander_rhythm()
	await test_finisher_swing()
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


## A sword-like hit: 1 damage, the given poise, pushing along +X push metres.
func _sword(poise: int, push := 0.8) -> DamageInfo:
	var info := DamageInfo.new(1, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.RIGHT)
	info.poise_damage = poise
	info.sword_knockback = push
	return info


func _winding(e: Enemy) -> void:
	e.change_state(Enums.EnemyState.ATTACK)
	e.attack_windup_timer = 0.2


func test_poise_data() -> void:
	print("\n[CASE] poise values")
	var stats := load("res://data/config/commander_stats.tres") as CharacterStats
	assert_true([stats.poise_hit1, stats.poise_hit2, stats.poise_hit3] == [1, 1, 2], "Sword hits take 1, 1, 2")
	assert_true([stats.sword_knockback_hit1, stats.sword_knockback_hit2, stats.sword_knockback_hit3].hash() == [1.2, 1.2, 1.6].hash(),
			"Sword hits push 1.2, 1.2, 1.6 m")
	var table := {&"grunt": 2, &"archer": 2, &"suicide_squad": 2, &"sniper": 3, &"assassin": 3, &"undead": 3,
		&"rider": 6, &"brute": 6, &"knight": 6, &"captain": 6}
	for id: StringName in table:
		var p: int = (load("res://data/enemies/%s.tres" % id) as EnemyData).poise
		assert_true(p == table[id], "%s poise %d (expected %d)" % [id, p, table[id]])


func test_grunt_breaks_after_three_poise() -> void:
	print("\n[CASE] a Grunt breaks once its poise is spent")
	var g := _unit(GRUNT_SCENE)
	_winding(g)
	for i in range(g.max_poise() - 1):
		g.take_damage(_sword(1))
	assert_true(not g.is_poise_broken() and g.current_state == Enums.EnemyState.ATTACK, "One poise short: no break, the wind-up goes on")
	assert_true(g.attack_windup_timer > 0.0, "The wind-up is not cancelled")
	var start := g.global_position
	g.take_damage(_sword(1))
	assert_true(g.is_poise_broken(), "%d poise: broken" % g.max_poise())
	assert_true(is_equal_approx(g.poise_break_timer, GameConfig.enemy_poise_break_time), "Broken for %.1f s" % GameConfig.enemy_poise_break_time)
	assert_true(g.current_state == Enums.EnemyState.ATTACK and g.attack_windup_timer == 0.0,
			"A light unit: the breaking hit restarts its swing, no stagger")
	assert_true(g.anim_player == null or g.anim_player.current_animation != &"general/Hit_B", "It keeps its clip (no hit clip)")
	assert_true(g._markers != null and g._markers.is_poise_mark_visible(), "The break mark shows")
	for i in range(15):
		g._tick_sword_nudge(1.0 / 60.0)
	var moved := g.global_position.x - start.x
	assert_true(absf(moved - 0.8) < 0.03, "Slides back the hit's 0.8 m knockback (%.2f)" % moved)
	assert_true(g.knockback_immunity_timer == 0.0, "No knockback immunity after the slide")
	# A new swing inside the break is cut by the next sword hit.
	_winding(g)
	g.take_damage(_sword(1))
	assert_true(g.current_state == Enums.EnemyState.ATTACK and g.attack_windup_timer == 0.0, "Broken: each hit restarts the swing and slides again")
	g._tick_poise(GameConfig.enemy_poise_break_time)
	assert_true(not g.is_poise_broken() and g.poise_left == g.max_poise(), "After the break the poise is full")
	assert_true(not g._markers.is_poise_mark_visible(), "The mark hides")
	g.free()


func test_poise_stays_until_the_break() -> void:
	print("\n[CASE] poise taken stays")
	var g := _unit(GRUNT_SCENE)
	g.take_damage(_sword(g.max_poise() - 1))
	for i in range(10):
		g._tick_poise(1.0)
	assert_true(g.poise_left == 1, "10 s later 1 poise is left (%d)" % g.poise_left)
	g.take_damage(_sword(1))
	assert_true(g.is_poise_broken(), "One more poise breaks it")
	g.free()


func test_sword_nudge() -> void:
	print("\n[CASE] light units slide back the hit's knockback on each sword hit, the wind-up goes on")
	for id in [&"grunt", &"archer", &"undead", &"suicide_squad"]:
		var d := load("res://data/enemies/%s.tres" % id) as EnemyData
		assert_true(is_equal_approx(d.sword_nudge, 1.0), "%s takes the full knockback" % id)
	for id in [&"brute", &"knight", &"captain", &"rider", &"sniper", &"assassin", &"bulwark"]:
		var d := load("res://data/enemies/%s.tres" % id) as EnemyData
		assert_true(d.sword_nudge == 0.0, "%s is not pushed until broken" % id)
	var g := _unit(GRUNT_SCENE)
	_winding(g)
	var start := g.global_position
	var windup := g.attack_windup_timer
	g.take_damage(_sword(1))
	assert_true(not g.is_poise_broken() and g.current_state == Enums.EnemyState.ATTACK, "Not broken: still swinging")
	assert_true(is_equal_approx(g.attack_windup_timer, windup) and g.knockback_immunity_timer == 0.0, "The wind-up is not cancelled, no immunity")
	for i in range(12):
		g._tick_sword_nudge(1.0 / 60.0)
	var moved := g.global_position - start
	assert_true(absf(moved.x - 0.8) < 0.02 and absf(moved.z) < 0.01, "Slid 0.8 m along the hit (%.2f)" % moved.x)
	assert_true(g.current_state == Enums.EnemyState.ATTACK, "Still in its swing after the slide")
	g.free()
	var b := _unit(BRUTE_SCENE)
	var b_start := b.global_position
	b.take_damage(_sword(1))
	for i in range(12):
		b._tick_sword_nudge(1.0 / 60.0)
	assert_true(b.global_position.is_equal_approx(b_start), "A Brute is not nudged")
	b.free()


func test_brute_pushed_only_when_broken() -> void:
	print("\n[CASE] Brute: knockback immune, pushed when broken")
	var b := _unit(BRUTE_SCENE)
	b.change_state(Enums.EnemyState.CHASE)
	for i in range(b.max_poise() - 1):
		b.take_damage(_sword(1))
	assert_true(not b.is_poise_broken() and b.current_state != Enums.EnemyState.STAGGER, "One poise short: not broken, not pushed")
	b.take_damage(_sword(1))
	assert_true(b.is_poise_broken() and b.current_state == Enums.EnemyState.STAGGER, "%d poise: broken and pushed despite knockback_immune" % b.max_poise())
	var push_time := GameConfig.enemy_poise_push_stagger
	var push_speed := (0.8 + 0.5 * Enemy.KNOCKBACK_DECAY * push_time * push_time) / push_time
	assert_true(absf(Vector2(b.velocity.x, b.velocity.z).length() - push_speed) < 0.01,
			"The push carries it the hit's 0.8 m knockback")
	var dt := 1.0 / 60.0
	var t := 0.0
	while t < GameConfig.enemy_poise_push_stagger + 0.02:
		b._update_state(dt)
		t += dt
	assert_true(b.current_state == Enums.EnemyState.STAGGER and Vector2(b.velocity.x, b.velocity.z).is_zero_approx(),
			"After the push it stands still before choosing")
	while t < GameConfig.enemy_poise_push_stagger + GameConfig.enemy_poise_settle_time + 0.02:
		b._update_state(dt)
		t += dt
	assert_true(b.current_state != Enums.EnemyState.STAGGER and b.knockback_immunity_timer == 0.0,
			"After %.1f s standing it chooses again, with no knockback immunity" % GameConfig.enemy_poise_settle_time)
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
		g.take_damage(DamageInfo.new(1, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.RIGHT))
	assert_true(g.poise_left == -1 or g.poise_left == g.max_poise(), "Hits without poise damage leave the poise full")
	assert_true(not g.is_poise_broken(), "Not broken")
	g.free()


func test_sword_takes_poise_and_hit3_no_longer_pushes() -> void:
	print("\n[CASE] the commander's sword")
	var c := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(c)
	c.set_physics_process(false)
	c.global_position = Vector3.ZERO
	# An Undead: a light unit with 3 poise, so hit 7 alone does not break it.
	var g := _unit(UNDEAD_SCENE, Vector3(1.2, 0.0, 0.0))
	g.change_state(Enums.EnemyState.CHASE)
	await get_tree().physics_frame
	c.aim_dir = Vector3.RIGHT
	c._attack_strike_dir = Vector3.RIGHT
	c._execute_sword_strike(7)
	assert_true(g.poise_left == g.max_poise() - c.stats.poise_hit3, "Hit 7 takes %d poise" % c.stats.poise_hit3)
	assert_true(g.current_state != Enums.EnemyState.STAGGER, "Hit 7 does not stagger an unbroken unit")
	assert_true(absf(g._nudge_offset.length() - c.stats.sword_knockback_hit3) < 0.001 and g._nudge_offset.x > 0.0,
			"Hit 7 slides a light unit %.1f m back" % c.stats.sword_knockback_hit3)
	g._nudge_timer = 0.0
	c._execute_sword_strike(1)
	assert_true(g.is_poise_broken(), "The next hit breaks it")
	assert_true(absf(g._nudge_offset.length() - c.stats.sword_knockback_hit1) < 0.001,
			"and slides it hit 1's %.1f m" % c.stats.sword_knockback_hit1)
	g.free()
	var b := _unit(BRUTE_SCENE, Vector3(1.2, 0.0, 0.0))
	b.change_state(Enums.EnemyState.CHASE)
	await get_tree().physics_frame
	await get_tree().physics_frame
	c._execute_sword_strike(1)
	assert_true(b._nudge_timer <= 0.0 and b.current_state != Enums.EnemyState.STAGGER, "An unbroken Brute is not pushed")
	b.free()
	c.free()


func test_commander_rhythm() -> void:
	print("\n[CASE] step, recovery after hit 7, dodge")
	var c := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(c)
	c.set_physics_process(false)
	c.global_position = Vector3(0.0, 0.0, 30.0)
	await get_tree().physics_frame
	c.aim_dir = Vector3.RIGHT
	c._start_attack(1)
	assert_true(c._shift_timer > 0.0 and is_equal_approx(c._shift_velocity.length(), c.SWORD_STEP_MIN), "A swing with nobody ahead steps the minimum 0.2 m")
	var interval: float = c.get_stat(&"attack_interval", 0.45)
	assert_true(absf(c._attack_timer - (interval - c.stats.combo_hit1_time_cut)) < 0.001,
			"Hit 1 is %.2f s shorter, so hit 2 comes sooner" % c.stats.combo_hit1_time_cut)
	c._interrupt_attack()
	c._start_attack(2)
	assert_true(is_equal_approx(c._attack_timer, interval), "Hit 2 keeps the full interval")
	var length: float = c.COMBO_LIBRARY.get_animation(c.COMBO_ANIM_CLIPS[1]).length
	assert_true(is_equal_approx(length / c._swing_speed * c.COMBO_PLAYBACK_SPEED, interval),
			"Its clip plays %.2f times as fast, the interval stays" % c.COMBO_PLAYBACK_SPEED)
	c._interrupt_attack()
	# Hits 1 and 2 hold the commander still a moment, without blocking the next swing.
	c.current_combo_hit = 1
	c._start_attack(1)
	c._end_attack()
	assert_true(c.is_move_locked() and c.attack_lock_left() == 0.0, "After hit 1: no walking for a moment, the swing is free")
	c._update_cooldowns_and_timers(c.stats.combo_hit_move_lock + 0.01)
	assert_true(not c.is_move_locked(), "After %.1f s walking is free" % c.stats.combo_hit_move_lock)
	c._start_attack(2)
	c._end_attack()
	assert_true(c.is_move_locked(), "After hit 2: no walking for a moment")
	var dodge_cam := Camera3D.new()
	add_child(dodge_cam)
	c._try_dodge(dodge_cam)
	assert_true(c.is_dodging and not c.is_move_locked(), "A dodge lifts it")
	c._end_dodge()
	dodge_cam.free()
	c.current_combo_hit = 1
	c._dodge_cooldown_timer = 0.0
	var g := _unit(GRUNT_SCENE, c.global_position + Vector3(1.2, 0.0, 0.0))
	await get_tree().physics_frame
	c._start_attack(1)
	assert_true(c._shift_timer > 0.0 and is_equal_approx(c._shift_velocity.length(), c.SWORD_STEP_MIN), "An enemy already in reach: the step stays the minimum")
	c._interrupt_attack()
	g.free()
	# Past the reach less 0.2 m: the swing lunges (at most sword_lunge_max) and brings the enemy
	# sword_step_margin inside that; inside it only the minimum step.
	assert_true(is_equal_approx(c.stats.sword_step_reach_cut, 0.2), "Only an enemy 0.2 m inside the reach stops the step")
	var reach: float = c.get_stat(&"sword_range", 2.2) - c.stats.sword_step_reach_cut
	var margin: float = c.stats.sword_step_margin
	# [hit, metres the hurt shape is past the shortened reach, step expected (0 = only the minimum swing step)]
	var cases := [
		[1, -0.1, 0.0],
		[1, 0.1, 0.1 + margin],
		[1, 0.5, 0.5 + margin],
		[2, 1.0, 1.0 + margin],
		[2, 1.15, c.stats.sword_knockback_hit1],
		[7, 1.15, c.stats.sword_knockback_hit2],
		[1, 1.4, 1.4 + margin],
		[2, 1.4, c.stats.sword_knockback_hit1],
		[1, 1.7, c.stats.sword_knockback_hit3],
		[7, 2.3, c.stats.sword_knockback_hit2],
		[2, 2.6, 0.0],
		[1, 3.4, 0.0],
	]
	for case in cases:
		var near := _unit(GRUNT_SCENE, c.global_position + Vector3(5.0, 0.0, 0.0))
		var edge := near.get_flat_hit_point(c.global_position) - c.global_position
		edge.y = 0.0
		# The seventh hit reaches further (combo_hit3_range_mult): its cases count from its own reach.
		var hit_reach: float = c._hit_range(case[0]) - c.stats.sword_step_reach_cut
		near.global_position += Vector3(hit_reach + float(case[1]) - edge.length(), 0.0, 0.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		c._start_attack(case[0])
		var want: float = clampf(float(case[1]) + margin, c.SWORD_STEP_MIN, c.stats.sword_lunge_max) if float(case[1]) > 0.0 else c.SWORD_STEP_MIN
		var got: float = c._shift_velocity.length() if c._shift_timer > 0.0 else 0.0
		assert_true(absf(got - want) < 0.02, "Hit %d, enemy %.2f m past the reach less 0.2 m: steps %.2f m (%.2f)" % [case[0], case[1], want, got])
		c._interrupt_attack()
		near.free()
	await get_tree().physics_frame

	c._start_attack(7)
	assert_true(c._shift_velocity.x >= 0.0, "Hit 7 never steps back")
	c._update_cooldowns_and_timers(c._strike_timer + 0.001)
	assert_true(c.is_attacking and c._has_struck and c._shift_velocity.x >= 0.0,
			"No recoil when hit 7 lands")
	c._end_attack()
	assert_true(c.is_move_locked(), "After hit 7: no walking")
	assert_true(is_equal_approx(c.attack_lock_left(), c.stats.combo_hit3_attack_lock), "After hit 7: no swing for %.1f s" % c.stats.combo_hit3_attack_lock)
	c._try_attack()
	assert_true(not c.is_attacking, "A swing in the lock is refused")
	c._update_cooldowns_and_timers(c.stats.combo_hit3_move_lock + 0.01)
	assert_true(not c.is_move_locked() and c.attack_lock_left() > 0.0, "After the move lock walking is free, the swing still locked")
	c._update_cooldowns_and_timers(c.stats.combo_hit3_attack_lock)
	assert_true(c.attack_lock_left() == 0.0, "After the attack lock the swing is free")
	c._try_attack()
	assert_true(c.is_attacking, "Swings again after the lock")
	c._interrupt_attack()

	# A dodge is free at once and lifts only the move lock.
	c._start_attack(7)
	c._end_attack()
	var cam := Camera3D.new()
	add_child(cam)
	c._try_dodge(cam)
	assert_true(c.is_dodging, "Dodge right after hit 7")
	assert_true(not c.is_move_locked(), "The dodge lifts the move lock")
	assert_true(c.attack_lock_left() > 0.0, "The swing still waits for the attack lock")
	c._end_dodge()
	c._update_cooldowns_and_timers(c.stats.dodge_cooldown + 0.1)
	c._start_attack(5)
	c._end_attack()
	c._update_cooldowns_and_timers(c.stats.combo_window - 0.05)
	c._try_dodge(cam)
	c._update_cooldowns_and_timers(c.stats.dodge_iframe)
	c._end_dodge()
	assert_true(is_equal_approx(c._combo_reset_timer, c.stats.combo_window), "Late dodge preserves a full combo window")
	c._update_cooldowns_and_timers(c.stats.combo_window - 0.2)
	c._try_attack()
	assert_true(c.is_attacking and c.current_combo_hit == 6, "Resume hit 6 after dodge")
	c._dodge_cooldown_timer = 0.0
	c._try_dodge(cam)
	assert_true(c.is_dodging and c.current_combo_hit == 6, "Dodge before contact retries hit 6")
	c._end_dodge()
	c._try_attack()
	c._update_cooldowns_and_timers(c._strike_timer + 0.001)
	c._dodge_cooldown_timer = 0.0
	c._try_dodge(cam)
	assert_true(c.is_dodging and c.current_combo_hit == 7, "Dodge after contact keeps finisher ready")
	c._end_dodge()
	c._update_cooldowns_and_timers(c.stats.combo_window + 0.05)
	assert_true(c.current_combo_hit == 1, "Combo still expires after dodge")
	cam.free()
	c.free()


func test_finisher_swing() -> void:
	print("
[CASE] hit 7: a 90 degree cut ahead, its clip fills the recovery")
	var c := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(c)
	c.set_physics_process(false)
	c.global_position = Vector3(0.0, 0.0, -30.0)
	await get_tree().physics_frame
	assert_true(is_equal_approx(c.COMBO_HIT3_ARC_DEG, 90.0), "Hit 7 cuts a 90 degree fan")
	var reach: float = c.get_stat(&"sword_range", 2.2)
	c._attack_strike_dir = Vector3.RIGHT
	var inside := _unit(GRUNT_SCENE, c.global_position + Vector3(cos(deg_to_rad(30.0)), 0.0, sin(deg_to_rad(30.0))) * reach * 0.6)
	var outside := _unit(GRUNT_SCENE, c.global_position + Vector3(cos(deg_to_rad(80.0)), 0.0, -sin(deg_to_rad(80.0))) * reach * 0.6)
	await get_tree().physics_frame
	var hits: Array = c._query_sword_hits(reach, c.COMBO_HIT3_ARC_DEG, 1)
	assert_true(hits.has(inside), "An enemy 30 degrees off the cut is hit")
	assert_true(not hits.has(outside), "An enemy 80 degrees off the cut is not (no more spin)")
	inside.free()
	outside.free()

	var ap: AnimationPlayer = c._anim_player
	var clip: StringName = c.COMBO_ANIM_CLIPS[-1]
	assert_true(clip == &"Combo7_7" and ap.has_animation(clip), "Hit 7 has its own finisher clip")
	assert_true(c.ANIM_SKILL_SPIN != clip and ap.has_animation(c.ANIM_SKILL_SPIN), "Whirlwind keeps the spin clip")
	assert_true(c._combo_trail._paths.size() == 7, "Every swing has a recorded trail")
	c.aim_dir = Vector3.RIGHT
	c._start_attack(7)
	assert_true(ap.current_animation == clip, "Hit 7 plays the finisher clip")
	var windup: float = c._windup_left
	var slow := ap.get_playing_speed()
	ap.advance(windup)
	c._update_cooldowns_and_timers(windup)
	assert_true(ap.get_playing_speed() > slow * 2.0, "Finisher accelerates after the hold")
	ap.advance(c._strike_timer)
	assert_true(absf(ap.current_animation_position - c.CONTACT[-1]) < 0.02, "Strike matches forward reach")
	c._end_attack()
	c.velocity = Vector3.LEFT * 3.0
	c._turn_model(1.0 / 60.0, c._move_facing())
	assert_true(absf(angle_difference(c._aim_pivot.rotation.y, atan2(1.0, 0.0))) < 0.01,
			"Moving back during the hit 7 recovery it still faces the cut")
	c.free()


func test_knockback_interrupts_swing() -> void:
	print("\n[CASE] only a knockback interrupts the swing")
	var c := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(c)
	c.set_physics_process(false)
	await get_tree().physics_frame
	c.aim_dir = Vector3.RIGHT
	c._start_attack(1)
	c.take_damage(DamageInfo.new(3, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.LEFT))
	assert_true(c.is_attacking, "A plain hit does not interrupt the swing")
	c.take_damage(DamageInfo.new(3, Enums.DamageType.PHYSICAL, null, 1.5, Vector3.LEFT))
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
