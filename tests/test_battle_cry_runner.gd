extends Node

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED BATTLE CRY VERIFICATION RUNNER        ")
	print("=======================================================")

	test_stats_parameters()
	test_skill_activation_and_timers()
	test_damage_reduction()
	test_aoe_taunt()
	test_boss_immunity()
	test_leash_distance()
	test_event_bus_cooldown_signal()
	test_death_cleanup()
	test_max_aggro_melee_limit()
	test_hit_provocation_vs_taunt_aggro_range()
	test_zone_over_time()
	test_dodge_keeps_zone()

	print("=======================================================")
	print("BATTLE CRY TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")

	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func test_stats_parameters() -> void:
	print("\n[GROUP 1] Testing CharacterStats Battle Cry parameters")
	var stats: CharacterStats = load("res://data/config/commander_stats.tres")
	assert_true(stats != null, "commander_stats.tres loaded successfully")
	if stats == null:
		return

	assert_true(is_equal_approx(stats.skill_cooldown, 12.0), "skill_cooldown == 12.0 s")
	assert_true(is_equal_approx(stats.skill_animation_time, 0.5), "skill_animation_time == 0.5 s")
	assert_true(is_equal_approx(stats.battle_cry_radius, 6.0), "battle_cry_radius == 6.0 m")
	assert_true(is_equal_approx(stats.battle_cry_duration, 4.0), "battle_cry_duration == 4.0 s")
	assert_true(is_equal_approx(stats.battle_cry_damage_mult, 0.7), "battle_cry_damage_mult == 0.7")
	assert_true(is_equal_approx(stats.battle_cry_cast_time, 0.2), "battle_cry_cast_time == 0.2 s")
	assert_true(is_equal_approx(stats.battle_cry_zone_time, 2.0), "battle_cry_zone_time == 2.0 s")
	assert_true(is_equal_approx(stats.battle_cry_taunt_time, 10.0), "battle_cry_taunt_time == 10.0 s")


func test_skill_activation_and_timers() -> void:
	print("\n[GROUP 2] Testing Skill Activation and Timers")
	var scene: PackedScene = load("res://entities/commander/commander.tscn")
	var commander: CharacterBody3D = scene.instantiate()
	add_child(commander)

	assert_true(not commander.is_using_skill, "Initial is_using_skill is false")
	assert_true(is_equal_approx(commander._battle_cry_cd_timer, 0.0), "Initial cooldown timer is 0.0")

	commander._start_battle_cry()

	assert_true(commander.is_using_skill, "is_using_skill becomes true on activation")
	assert_true(is_equal_approx(commander._skill_timer, 0.2), "Skill lock timer set to the 0.2s cast")
	assert_true(is_equal_approx(commander._battle_cry_cd_timer, 12.0), "Cooldown initialized to 12.0s")
	assert_true(is_equal_approx(commander._battle_cry_active_timer, 4.0), "Buff duration initialized to 4.0s")
	assert_true(commander.velocity.is_zero_approx(), "Velocity reset on activation")

	# Simulate 0.2s passing
	commander._update_cooldowns_and_timers(0.2)

	assert_true(not commander.is_using_skill, "Skill lock ends after 0.2s")
	assert_true(is_equal_approx(commander._battle_cry_cd_timer, 11.8), "Cooldown timer decreased by 0.2s")
	# Verify skill cannot be triggered when dead
	commander.health.hp = 0
	commander._battle_cry_cd_timer = 0.0
	commander._try_battle_cry()
	assert_true(not commander.is_using_skill, "Skill cannot be activated when dead")

	commander.free()


func test_damage_reduction() -> void:
	print("\n[GROUP 3] Testing Damage Reduction and True Damage")
	var scene: PackedScene = load("res://entities/commander/commander.tscn")
	var commander: CharacterBody3D = scene.instantiate()
	add_child(commander)

	commander.health.hp = 100
	commander.stats.armor_pct = 0.0

	# Activate buff
	commander._battle_cry_active_timer = 4.0

	# 0 damage remains 0 damage
	var zero_dmg := DamageInfo.new(0, Enums.DamageType.SLASH)
	commander.take_damage(zero_dmg)
	assert_true(commander.health.hp == 100, "Zero damage does not deal 1 damage: remains 100")

	# 20 Slash damage with 30% reduction: ceil(20 * 0.7) = 14
	var slash_dmg := DamageInfo.new(20, Enums.DamageType.SLASH)
	commander.take_damage(slash_dmg)
	assert_true(commander.health.hp == 86, "Slash damage reduced by 30%: 100 -> 86 (took 14)")

	# 10 True damage: ignores reduction
	var true_dmg := DamageInfo.new(10, Enums.DamageType.TRUE)
	commander.take_damage(true_dmg)
	assert_true(commander.health.hp == 76, "True damage ignores reduction: 86 -> 76 (took 10)")

	# Buff expires
	commander._battle_cry_active_timer = 0.0

	# 20 Slash damage without buff: takes full 20
	commander.take_damage(slash_dmg)
	assert_true(commander.health.hp == 56, "Normal damage after buff expired: 76 -> 56 (took 20)")

	commander.free()


func test_aoe_taunt() -> void:
	print("\n[GROUP 4] Testing AoE Taunt Targeting")
	var cmd_scene: PackedScene = load("res://entities/commander/commander.tscn")
	var commander: CharacterBody3D = cmd_scene.instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO

	var grunt_scene: PackedScene = load("res://entities/enemy/grunt.tscn")
	var archer_scene: PackedScene = load("res://entities/enemy/archer.tscn")
	var brute_scene: PackedScene = load("res://entities/enemy/brute.tscn")

	# Target within 6.0m
	var close_grunt: Enemy = grunt_scene.instantiate()
	add_child(close_grunt)
	close_grunt.global_position = Vector3(3.0, 0.0, 0.0)
	close_grunt.spawn_grace = false
	close_grunt.is_in_spawn_zone = false

	# Target within 6.0m
	var close_archer: Enemy = archer_scene.instantiate()
	add_child(close_archer)
	close_archer.global_position = Vector3(-4.0, 0.0, 0.0)
	close_archer.spawn_grace = false
	close_archer.is_in_spawn_zone = false

	# Target within 6.0m (Brute at 5.5m)
	var close_brute: Enemy = brute_scene.instantiate()
	add_child(close_brute)
	close_brute.global_position = Vector3(0.0, 0.0, 5.5)
	close_brute.spawn_grace = false
	close_brute.is_in_spawn_zone = false

	# Target outside 6.0m (at 8.0m)
	var far_grunt: Enemy = grunt_scene.instantiate()
	add_child(far_grunt)
	far_grunt.global_position = Vector3(8.0, 0.0, 0.0)
	far_grunt.spawn_grace = false
	far_grunt.is_in_spawn_zone = false

	# Target inside spawn zone
	var spawn_grunt: Enemy = grunt_scene.instantiate()
	add_child(spawn_grunt)
	spawn_grunt.global_position = Vector3(2.0, 0.0, 0.0)
	spawn_grunt.spawn_grace = true
	spawn_grunt.is_in_spawn_zone = true

	# Trigger Battle Cry; the circle reaches its full radius after grow_time
	commander._start_battle_cry()
	commander._battle_cry_zone.tick(0.3)

	assert_true(close_grunt.taunted_by_player, "Close Grunt (3m) is taunted")
	assert_true(close_grunt.current_target == commander, "Close Grunt targets Commander")
	assert_true(is_equal_approx(close_grunt.taunt_timer, 10.0), "Close Grunt taunt timer is 10.0s")

	assert_true(close_archer.taunted_by_player, "Close Archer (4m) is taunted")
	assert_true(close_archer.current_target == commander, "Close Archer targets Commander")

	# 70/30 rule: Battle Cry pulls every regular unit, a rushing Brute too, and ends its rush.
	assert_true(close_brute.taunted_by_player and not close_brute.rush_active, "Close Brute is taunted and stops rushing")
	assert_true(close_brute.current_target == commander, "Battle Cry redirects the Brute")

	assert_true(not far_grunt.taunted_by_player, "Far Grunt (8m) is NOT taunted")
	assert_true(far_grunt.current_target != commander, "Far Grunt does NOT target Commander")

	assert_true(not spawn_grunt.taunted_by_player, "Spawn zone Grunt is NOT taunted")

	commander.free()
	close_grunt.free()
	close_archer.free()
	close_brute.free()
	far_grunt.free()
	spawn_grunt.free()


func test_boss_immunity() -> void:
	print("\n[GROUP 5] Testing Boss Taunt Immunity")
	var cmd_scene: PackedScene = load("res://entities/commander/commander.tscn")
	var commander: CharacterBody3D = cmd_scene.instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO

	var grunt_scene: PackedScene = load("res://entities/enemy/grunt.tscn")
	var boss_dummy: Enemy = grunt_scene.instantiate()
	add_child(boss_dummy)
	boss_dummy.global_position = Vector3(2.0, 0.0, 0.0)
	boss_dummy.spawn_grace = false
	boss_dummy.is_in_spawn_zone = false
	boss_dummy.add_to_group(&"boss")

	commander._start_battle_cry()
	commander._battle_cry_zone.tick(0.3)

	assert_true(not boss_dummy.provoked_by_player, "Boss node in 6m is immune to taunt")
	assert_true(boss_dummy.current_target != commander, "Boss node does not retarget Commander")

	# Verify null commander does not crash or set target
	boss_dummy.apply_commander_taunt(null, 4.0)
	assert_true(not boss_dummy.provoked_by_player, "Null commander node safely ignored")

	commander.free()
	boss_dummy.free()


func test_leash_distance() -> void:
	print("\n[GROUP 6] Testing Leash Distance")
	var cmd_scene: PackedScene = load("res://entities/commander/commander.tscn")
	var commander: CharacterBody3D = cmd_scene.instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO

	var grunt_scene: PackedScene = load("res://entities/enemy/grunt.tscn")
	var grunt: Enemy = grunt_scene.instantiate()
	add_child(grunt)
	grunt.global_position = Vector3(2.0, 0.0, 0.0)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false

	grunt.apply_commander_taunt(commander, 4.0)
	assert_true(grunt.taunted_by_player, "Grunt initially taunted")

	# Move commander past 25m leash distance
	commander.global_position = Vector3(30.0, 0.0, 0.0)
	grunt._update_timers(0.1)

	assert_true(not grunt.taunted_by_player, "Grunt taunt cancelled beyond leash distance")

	commander.free()
	grunt.free()


func test_event_bus_cooldown_signal() -> void:
	print("\n[GROUP 7] Testing EventBus Cooldown Signal")
	var cmd_scene: PackedScene = load("res://entities/commander/commander.tscn")
	var commander: CharacterBody3D = cmd_scene.instantiate()
	add_child(commander)

	var signal_data := {
		"received": false,
		"skill": &"",
		"remaining": -1.0,
		"total": -1.0
	}

	var cb := func(skill_id: StringName, remaining: float, total: float) -> void:
		if skill_id == &"battle_cry":
			signal_data.received = true
			signal_data.skill = skill_id
			signal_data.remaining = remaining
			signal_data.total = total

	EventBus.skill_cooldown_changed.connect(cb)

	commander._start_battle_cry()

	assert_true(signal_data.received, "skill_cooldown_changed signal emitted for battle_cry")
	assert_true(signal_data.skill == &"battle_cry", "Signal skill_id is battle_cry")
	assert_true(is_equal_approx(signal_data.remaining, 12.0), "Signal remaining cooldown is 12.0")
	assert_true(is_equal_approx(signal_data.total, 12.0), "Signal total cooldown is 12.0")

	EventBus.skill_cooldown_changed.disconnect(cb)
	commander.free()


func test_death_cleanup() -> void:
	print("\n[GROUP 8] Testing Death Cleanup")
	var cmd_scene: PackedScene = load("res://entities/commander/commander.tscn")
	var commander: CharacterBody3D = cmd_scene.instantiate()
	add_child(commander)

	commander._start_battle_cry()
	assert_true(commander.is_using_skill, "Skill active before death")
	assert_true(commander._battle_cry_active_timer > 0.0, "Buff active before death")

	# Death triggers cleanup
	commander._on_died()
	assert_true(not commander.is_using_skill, "Skill state cleanly ended on death")

	commander.free()


func test_max_aggro_melee_limit() -> void:
	print("\n[GROUP 9] Testing Melee Aggro Capacity (max_aggro_melee = 8)")
	var cmd_scene: PackedScene = load("res://entities/commander/commander.tscn")
	var commander: CharacterBody3D = cmd_scene.instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO

	var grunt_scene: PackedScene = load("res://entities/enemy/grunt.tscn")
	var archer_scene: PackedScene = load("res://entities/enemy/archer.tscn")

	var melee_enemies: Array[Enemy] = []
	# Spawn 9 melee grunts within 5m
	for i in range(9):
		var angle := (float(i) / 9.0) * TAU
		var grunt: Enemy = grunt_scene.instantiate()
		add_child(grunt)
		grunt.global_position = Vector3(cos(angle) * 3.5, 0.0, sin(angle) * 3.5)
		grunt.spawn_grace = false
		grunt.is_in_spawn_zone = false
		melee_enemies.append(grunt)

	# Spawn 1 ranged archer within 4m
	var archer: Enemy = archer_scene.instantiate()
	add_child(archer)
	archer.global_position = Vector3(2.0, 0.0, 2.0)
	archer.spawn_grace = false
	archer.is_in_spawn_zone = false

	# Execute Battle Cry
	commander._start_battle_cry()
	commander._battle_cry_zone.tick(0.3)

	var chasing_melee_count: int = 0
	var waiting_melee_count: int = 0

	for grunt in melee_enemies:
		assert_true(grunt.taunted_by_player, "All melee grunts are taunted by Battle Cry")
		if grunt.current_state == Enums.EnemyState.CHASE or grunt.current_state == Enums.EnemyState.ATTACK:
			chasing_melee_count += 1
		elif grunt.current_state == Enums.EnemyState.WAIT:
			waiting_melee_count += 1

	assert_true(chasing_melee_count == 8, "Exactly 8 melee grunts are attacking/chasing Commander (got %d)" % chasing_melee_count)
	assert_true(waiting_melee_count == 1, "Surplus 9th melee grunt is standing on outer ring in WAIT state (got %d)" % waiting_melee_count)

	# The surplus unit keeps waiting past crowd_wait_retarget_time instead of joining anyway.
	for step in int((GameConfig.crowd_wait_retarget_time + 1.0) * 10.0):
		for grunt in melee_enemies:
			grunt._update_state(0.1)
	var closing := 0
	for grunt in melee_enemies:
		if grunt.current_state == Enums.EnemyState.CHASE or grunt.current_state == Enums.EnemyState.ATTACK:
			closing += 1
	assert_true(closing == 8, "Still exactly 8 closing in after the wait time (got %d)" % closing)

	# Ranged archer is not constrained by melee slot
	assert_true(archer.taunted_by_player, "Ranged Archer is taunted")
	assert_true(archer.current_state == Enums.EnemyState.CHASE, "Ranged Archer enters CHASE without taking melee slot")

	commander.free()
	for grunt in melee_enemies:
		grunt.free()
	archer.free()


func test_hit_provocation_vs_taunt_aggro_range() -> void:
	print("\n[GROUP 10] Testing Hit Provocation vs Battle Cry Taunt Aggro Range")
	var cmd_scene: PackedScene = load("res://entities/commander/commander.tscn")
	var commander: CharacterBody3D = cmd_scene.instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO

	# Dummy fortress as a standard lane target ahead
	var fortress := CharacterBody3D.new()
	fortress.name = "Fortress"
	fortress.position = Vector3(-20.0, 0.0, 0.0)
	fortress.add_to_group(&"fortress")
	fortress.set_script(preload("res://tests/dummy_target.gd"))
	add_child(fortress)

	var grunt_scene: PackedScene = load("res://entities/enemy/grunt.tscn")

	# 1. 70/30 rule: a hit rolls player_switch_on_hit_chance; forced to 1.0 here, the Grunt chases.
	var old_chance := GameConfig.player_switch_on_hit_chance
	GameConfig.player_switch_on_hit_chance = 1.0
	var short_range_grunt: Enemy = grunt_scene.instantiate()
	short_range_grunt.data = short_range_grunt.data.duplicate() as EnemyData
	short_range_grunt.data.aggro_range = 4.0
	add_child(short_range_grunt)
	short_range_grunt.global_position = Vector3.ZERO
	short_range_grunt.spawn_grace = false
	short_range_grunt.is_in_spawn_zone = false
	commander.global_position = Vector3(3.0, 0.0, 0.0)

	var hit_info := DamageInfo.new(5, Enums.DamageType.SLASH, commander)
	short_range_grunt.take_damage(hit_info)
	assert_true(short_range_grunt.hero_mode == Enemy.HeroMode.CHASE, "A hit that wins the roll makes the Grunt chase the hero")
	assert_true(not short_range_grunt.taunted_by_player, "Hit Grunt is not taunted by Battle Cry")
	assert_true(not short_range_grunt.provoked_by_player, "Regular units no longer use the old 4 s provocation")
	assert_true(short_range_grunt.current_target == commander, "The chasing Grunt targets the hero")

	# The chase ignores aggro_range and holds up to the leash.
	commander.global_position = Vector3(8.0, 0.0, 0.0)
	short_range_grunt._find_best_target()
	assert_true(short_range_grunt.current_target == commander, "The chase holds beyond aggro_range (8m > 4m)")

	# 2. Battle Cry on top of the chase, then the hero runs past the leash.
	short_range_grunt.apply_commander_taunt(commander, 4.0)
	assert_true(short_range_grunt.taunted_by_player, "Battle Cry taunts the chasing Grunt")
	commander.global_position = Vector3(30.0, 0.0, 0.0)
	short_range_grunt._update_timers(0.1)
	assert_true(not short_range_grunt.taunted_by_player, "Taunted flag cleared beyond leash distance")
	assert_true(short_range_grunt.hero_mode != Enemy.HeroMode.CHASE, "The chase ends beyond leash distance")
	assert_true(short_range_grunt.current_target != commander, "The Grunt retargets beyond the leash distance")

	# 3. A lost roll keeps the Grunt advancing; a second hit within player_roll_cooldown does not roll.
	GameConfig.player_switch_on_hit_chance = 0.0
	var grunt: Enemy = grunt_scene.instantiate()
	add_child(grunt)
	grunt.global_position = Vector3.ZERO
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	commander.global_position = Vector3(20.0, 0.0, 0.0)
	grunt.take_damage(hit_info)
	assert_true(grunt.hero_mode == Enemy.HeroMode.OPEN, "A lost roll keeps the Grunt advancing")
	GameConfig.player_switch_on_hit_chance = 1.0
	grunt.take_damage(hit_info)
	assert_true(grunt.hero_mode == Enemy.HeroMode.CHASE, "A hit has no cooldown: the next winning hit turns the Grunt")

	# 4. The chase lasts player_chase_duration without a hit; a hit starts the clock over.
	commander.global_position = Vector3(3.0, 0.0, 0.0)
	grunt._update_timers(0.0)
	grunt._update_timers(GameConfig.player_chase_duration - 1.0)
	grunt.take_damage(hit_info)
	assert_true(is_equal_approx(grunt.hero_chase_left, GameConfig.player_chase_duration), "A hit during the chase refreshes it")
	var burn_info := DamageInfo.new(1, Enums.DamageType.SLASH, commander)
	burn_info.is_dot = true
	grunt._update_timers(1.0)
	grunt.take_damage(burn_info)
	assert_true(grunt.hero_chase_left < GameConfig.player_chase_duration, "A burn tick does not refresh the chase")
	grunt._update_timers(GameConfig.player_chase_duration + 0.1)
	assert_true(grunt.hero_mode == Enemy.HeroMode.LOCKED, "Left alone the Grunt locks while the hero is in range")
	grunt._update_timers(0.0)
	assert_true(grunt.hero_mode == Enemy.HeroMode.LOCKED, "A locked Grunt does not spot the hero again")
	grunt.take_damage(hit_info)
	assert_true(grunt.hero_mode == Enemy.HeroMode.CHASE, "A hit turns a locked Grunt")

	# 5. Running after the hero is capped for life; afterwards the unit only hits back up close.
	grunt.hero_chase_spent = GameConfig.player_chase_budget
	commander.global_position = grunt.global_position + Vector3(6.0, 0.0, 0.0)
	grunt._update_timers(0.1)
	assert_true(grunt.hero_mode != Enemy.HeroMode.CHASE, "A spent Grunt stops following a hero that backs off")
	grunt.take_damage(hit_info)
	assert_true(grunt.hero_mode != Enemy.HeroMode.CHASE, "A hit from afar no longer pulls a spent Grunt")
	commander.global_position = grunt.global_position + Vector3(2.0, 0.0, 0.0)
	grunt.take_damage(hit_info)
	assert_true(grunt.hero_mode == Enemy.HeroMode.CHASE, "A spent Grunt still hits back at a hero next to it")
	GameConfig.player_switch_on_hit_chance = old_chance

	commander.free()
	short_range_grunt.free()
	grunt.free()
	fortress.free()


func _free_units(units: Array) -> void:
	for unit in units:
		if is_instance_valid(unit):
			unit.free()


func _grunt_at(pos: Vector3) -> Enemy:
	var grunt: Enemy = (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate()
	add_child(grunt)
	grunt.global_position = pos
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	return grunt


func test_zone_over_time() -> void:
	print("\n[GROUP 11] Testing the Battle Cry circle over time")
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO
	var near := _grunt_at(Vector3(1.0, 0.0, 0.0))
	var mid := _grunt_at(Vector3(4.0, 0.0, 0.0))
	var boss := _grunt_at(Vector3(2.0, 0.0, 0.0))
	boss.add_to_group(&"boss")

	commander._start_battle_cry()
	var zone: BattleCryZone = commander._battle_cry_zone
	assert_true(zone != null and zone.get_parent() == commander, "Battle Cry lays a circle round the commander")
	assert_true(not HitReactionManager.body_meshes(commander).has(zone.get_child(0)), "The hit flash leaves the circle alone")
	assert_true(is_equal_approx(zone.current_radius(), 1.2), "The circle starts at 20%% of its radius (got %.2f)" % zone.current_radius())
	assert_true(near.taunted_by_player, "A unit inside the small circle is taunted at once")
	assert_true(not mid.taunted_by_player, "A unit 4 m away is not inside the circle yet")

	zone.tick(0.3)
	assert_true(is_equal_approx(zone.current_radius(), 6.0), "The circle reaches its full 6 m radius after 0.3 s")
	assert_true(mid.taunted_by_player and mid.current_target == commander, "The grown circle taunts the unit 4 m away")
	assert_true(is_equal_approx(mid.taunt_timer, 10.0), "The caught unit stays on the commander for 10 s")
	assert_true(not boss.taunted_by_player and boss.current_target != commander, "A boss inside the circle is left alone")

	# A unit that walks in while the circle stays is taunted too.
	var late := _grunt_at(Vector3(0.0, 0.0, 20.0))
	zone.tick(0.5)
	assert_true(not late.taunted_by_player, "A unit far away is not taunted")
	late.global_position = Vector3(0.0, 0.0, 3.0)
	zone.tick(0.5)
	assert_true(zone.is_taunting(), "The circle still taunts 1.3 s after the cast")
	assert_true(late.taunted_by_player and late.current_target == commander, "A unit walking into the circle is taunted")

	# After 2 s the circle stops taunting and fades out.
	var after := _grunt_at(Vector3(20.0, 0.0, 0.0))
	zone.tick(0.8)
	assert_true(not zone.is_taunting(), "The circle stops taunting after 2 s")
	after.global_position = Vector3(2.0, 0.0, 0.0)
	zone.tick(0.1)
	assert_true(not after.taunted_by_player, "A unit walking in after 2 s is not taunted")
	assert_true(zone.current_fade() < 1.0, "The circle fades out after 2 s")

	# The taunt runs out after 10 s and the 70/30 rule picks again.
	mid._update_timers(9.0)
	assert_true(mid.taunted_by_player, "The taunt still holds 9 s after the circle caught the unit")
	mid._update_timers(1.1)
	assert_true(not mid.taunted_by_player, "The taunt ends 10 s after the circle caught the unit")

	_free_units([near, mid, boss, late, after])
	commander.free()


func test_dodge_keeps_zone() -> void:
	print("\n[GROUP 12] Testing a dodge during the Battle Cry cast")
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO
	commander._start_battle_cry()
	var zone: BattleCryZone = commander._battle_cry_zone
	assert_true(commander._dodge_cuts_skill(), "A dodge may cut the Battle Cry cast")
	commander._interrupt_skill(true)
	assert_true(not commander.is_using_skill, "The dodge ends the cast")
	assert_true(is_instance_valid(zone) and zone.is_taunting(), "The circle stays after the dodge")
	var grunt := _grunt_at(Vector3(3.0, 0.0, 0.0))
	zone.tick(0.3)
	assert_true(grunt.taunted_by_player, "The circle still taunts after the dodge")
	commander._on_died()
	zone.tick(0.0)
	assert_true(not zone.is_taunting(), "Death stops the circle's taunt on its next step")
	grunt.free()
	commander.free()
