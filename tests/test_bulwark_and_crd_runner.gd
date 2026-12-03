class_name TestBulwarkAndCrdRunner
extends Node3D

const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const ARCHER_DATA: EnemyData = preload("res://data/enemies/archer.tres")
const GRUNT_DATA: EnemyData = preload("res://data/enemies/grunt.tres")
const BRUTE_DATA: EnemyData = preload("res://data/enemies/brute.tres")
const BULWARK_DATA: BossData = preload("res://data/bosses/bulwark_boss.tres")
const ARROW_SCENE: PackedScene = preload("res://entities/tower/arrow.tscn")
const LEVEL_SCENE: PackedScene = preload("res://levels/corridor/level.tscn")

@export var quit_when_done: bool = true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []


func assert_true(condition: bool, message: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] %s" % message)
	else:
		fails += 1
		failed_names.append(message)
		print("  [FAIL] %s" % message)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("\n=======================================================")
	print("       BULWARK FRAMEWORK & CROWD DYNAMICS TESTS        ")
	print("=======================================================")

	test_agent_radii()
	await test_slot_freed_on_knockback()
	await test_slot_freed_on_target_changed()
	await test_commander_recall_clears_aggro()
	test_bulwark_attributes_and_resistances()
	test_bulwark_fortress_targeting_point()
	test_bulwark_anti_stuck_ladder_and_cull_protection()
	await test_bulwark_stomp_telegraph_and_shake()
	test_bulwark_stomp_no_friendly_fire()
	test_bulwark_stomp_commander_interaction()
	test_bulwark_stomp_dodge_evasion()
	test_bulwark_stomp_deploy_immunity()
	await test_wave_5_boss_spawn_and_defeat()
	await test_reward_pick_flow()
	await test_no_unit_collision_and_fortress_slots()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	if fails > 0:
		print("FAILURES:")
		for name in failed_names:
			print(" - %s" % name)
	print("=======================================================\n")

	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func test_agent_radii() -> void:
	print("\n[GROUP 1] Agent Radii Validation")
	assert_true(GRUNT_DATA.agent_radius == 0.5, "Grunt agent_radius is 0.5")
	assert_true(ARCHER_DATA.agent_radius == 0.5, "Archer agent_radius is 0.5")
	assert_true(BRUTE_DATA.agent_radius == 0.9, "Brute agent_radius is 0.9")
	assert_true(BULWARK_DATA.agent_radius == 1.6, "Bulwark agent_radius is 1.6")


func test_slot_freed_on_knockback() -> void:
	print("\n[GROUP 2] Slot Freed on Knockback Exceeding Distance")
	var tower := ARROW_SCENE.instantiate() as Tower
	tower.position = Vector3(0.0, 0.0, 0.0)
	add_child(tower)

	var grunt := GRUNT_SCENE.instantiate() as Enemy
	grunt.position = Vector3(2.0, 0.0, 0.0)
	add_child(grunt)

	var claimed := tower.claim_melee_slot(grunt)
	assert_true(claimed, "Enemy claimed a melee slot on tower")
	assert_true(tower.has_melee_slot(grunt), "Tower records enemy as slot holder")

	var slot_pos := tower.get_melee_slot_position(grunt)
	grunt.global_position = slot_pos + Vector3(GameConfig.crowd_claim_distance + 1.0, 0.0, 0.0)

	tower.melee_slots._audit()
	assert_true(not tower.has_melee_slot(grunt), "Slot freed after enemy knocked beyond claim distance")
	assert_true(tower.get_free_melee_slots() == GameConfig.max_attackers_per_tower, "All tower slots restored to free")

	grunt.free()
	tower.free()


func test_slot_freed_on_target_changed() -> void:
	print("\n[GROUP 3] Slot Freed on Target Changed")
	var tower_a := ARROW_SCENE.instantiate() as Tower
	var tower_b := ARROW_SCENE.instantiate() as Tower
	add_child(tower_a)
	add_child(tower_b)

	var grunt := GRUNT_SCENE.instantiate() as Enemy
	add_child(grunt)
	grunt.current_target = tower_a

	assert_true(tower_a.claim_melee_slot(grunt), "Grunt claimed slot on tower A")
	assert_true(tower_a.has_melee_slot(grunt), "Tower A has grunt slot")

	grunt.current_target = tower_b
	tower_a.melee_slots._audit()
	assert_true(not tower_a.has_melee_slot(grunt), "Slot freed when grunt switched target away from tower A")

	grunt.free()
	tower_a.free()
	tower_b.free()


func test_commander_recall_clears_aggro() -> void:
	print("\n[GROUP 4] Commander Recall Clears Aggro")
	var commander_node := Node3D.new()
	commander_node.add_to_group(&"commander")
	add_child(commander_node)

	var grunt := GRUNT_SCENE.instantiate() as Enemy
	add_child(grunt)
	grunt.provoked_by_player = true
	grunt.current_target = commander_node
	grunt.current_state = Enums.EnemyState.CHASE

	grunt.release_commander_aggro()
	await get_tree().process_frame

	assert_true(not grunt.provoked_by_player, "Provoked flag cleared on recall")
	assert_true(grunt.current_target != commander_node, "Current target cleared from commander")

	grunt.free()
	commander_node.free()


func test_bulwark_attributes_and_resistances() -> void:
	print("\n[GROUP 5] Bulwark Attributes & Resistances")
	var bulwark := BULWARK_SCENE.instantiate() as Bulwark
	add_child(bulwark)

	assert_true(bulwark.is_in_group(&"boss"), "Bulwark joins boss group")
	assert_true(bulwark.stomp_damage == 30, "Bulwark stomp damage is 30")
	assert_true(bulwark.stomp_radius == 3.0, "Bulwark stomp radius is 3.0")
	assert_true(bulwark.stomp_knockback == 3.0, "Bulwark stomp knockback is 3.0")
	assert_true(bulwark.stomp_stun_duration == 0.0, "Bulwark stomp stun duration default is 0.0")
	assert_true(bulwark.data.knockback_immune == true, "Bulwark is knockback immune")

	assert_true(bulwark.get_resist(Enums.DamageType.PIERCE) <= 0.0, "Phase 1 immune to PIERCE")
	assert_true(bulwark.get_resist(Enums.DamageType.MAGIC) <= 0.0, "Phase 1 immune to MAGIC")
	assert_true(bulwark.get_resist(Enums.DamageType.BLAST) == 1.0, "Phase 1 takes full BLAST damage")
	assert_true(bulwark.get_resist(Enums.DamageType.SLASH) == 0.6, "Phase 1 takes 60% SLASH damage")

	bulwark.current_phase = Enums.BossPhase.EXPOSED
	assert_true(bulwark.get_resist(Enums.DamageType.PIERCE) >= 1.0, "Phase 2 takes PIERCE damage")
	assert_true(bulwark.get_resist(Enums.DamageType.MAGIC) >= 1.0, "Phase 2 takes MAGIC damage")

	# Armor & Core HP and phase transition verification
	bulwark.current_phase = Enums.BossPhase.ARMORED
	bulwark.spawn_grace = false
	bulwark._init_boss_stats()
	assert_true(bulwark.current_armor_hp == 900, "Bulwark starts with 900 armor HP")
	assert_true(bulwark.current_core_hp == 700, "Bulwark starts with 700 core HP")
	assert_true(bulwark.health.hp == 1600, "Bulwark total HP is 1600")
	assert_true(bulwark.health.hit_by_commander == false, "Bulwark hit_by_commander initially false")

	var hp_before := bulwark.health.hp
	var dealt_zero := bulwark.take_damage(DamageInfo.new(100, Enums.DamageType.PIERCE))
	assert_true(dealt_zero == 0, "take_damage returns 0 on immune hit")
	assert_true(bulwark.health.hp == hp_before, "Pierce deals zero damage in phase 1")
	assert_true(bulwark.health.hit_by_commander == false, "Bulwark hit_by_commander remains false on zero damage")

	var dealt_normal := bulwark.take_damage(DamageInfo.new(100, Enums.DamageType.BLAST))
	assert_true(dealt_normal == 100, "take_damage returns actual HP deducted (100)")
	assert_true(bulwark.current_armor_hp == 800, "Armor absorbs 100 BLAST damage")
	assert_true(bulwark.health.hit_by_commander == false, "Bulwark hit_by_commander false for non-commander damage")

	var cmd_damage := DamageInfo.new(100, Enums.DamageType.BLAST)
	cmd_damage.hit_by_commander = true
	var dealt_cmd := bulwark.take_damage(cmd_damage)
	assert_true(dealt_cmd == 100, "take_damage returns actual HP deducted (100)")
	assert_true(bulwark.current_armor_hp == 700, "Armor absorbs commander BLAST damage")
	assert_true(bulwark.health.hit_by_commander == true, "Bulwark hit_by_commander true after commander damage")

	# Set up active attack state to verify interruption upon TRANSITION (Item 2)
	bulwark.current_state = Enums.EnemyState.ATTACK
	bulwark.attack_windup_timer = 0.8
	bulwark.attack_recovery_timer = 0.5
	bulwark.is_attacking_active = true

	var phase_data := {}
	var on_phase_changed := func(phase: StringName) -> void:
		phase_data["phase"] = phase
	EventBus.boss_phase_changed.connect(on_phase_changed)

	# Break armor: current_armor_hp is 700, hit is 2000.
	# Overkill discarded, actual damage returned should be 700 (Item 1).
	var dealt_break := bulwark.take_damage(DamageInfo.new(2000, Enums.DamageType.BLAST))
	assert_true(dealt_break == 700, "take_damage returns actual damage deducted (700) instead of incoming 2000 (no phantom damage)")
	assert_true(bulwark.current_armor_hp == 0, "Armor depleted to 0")
	assert_true(bulwark.health.hp == 700, "Overkill discarded; core HP intact at 700")
	assert_true(bulwark.current_phase == Enums.BossPhase.TRANSITION, "Enters TRANSITION phase upon armor break")
	assert_true(phase_data.get("phase") == &"TRANSITION", "boss_phase_changed emitted TRANSITION")

	# Verify attack state was cancelled upon TRANSITION (Item 2)
	assert_true(bulwark.attack_windup_timer == 0.0, "attack_windup_timer reset to 0.0 on TRANSITION")
	assert_true(bulwark.attack_recovery_timer == 0.0, "attack_recovery_timer reset to 0.0 on TRANSITION")
	assert_true(bulwark.is_attacking_active == false, "is_attacking_active cancelled on TRANSITION")
	assert_true(bulwark.current_state != Enums.EnemyState.ATTACK, "current_state reset from ATTACK on TRANSITION")

	# Phase TRANSITION resistances (Item 6: 1.5x for all types, no immunities)
	assert_true(bulwark.get_resist(Enums.DamageType.PIERCE) == 1.5, "TRANSITION takes 1.5x PIERCE")
	assert_true(bulwark.get_resist(Enums.DamageType.MAGIC) == 1.5, "TRANSITION takes 1.5x MAGIC")
	assert_true(bulwark.get_resist(Enums.DamageType.BLAST) == 1.5, "TRANSITION takes 1.5x BLAST")
	assert_true(bulwark.get_resist(Enums.DamageType.SLASH) == 1.5, "TRANSITION takes 1.5x SLASH")

	# Simulate 2.5s transition elapsed via _physics_process (Item 6)
	var dt: float = 0.1
	for i in range(25):
		bulwark._physics_process(dt)

	assert_true(bulwark.current_phase == Enums.BossPhase.EXPOSED, "Transitions from TRANSITION to EXPOSED after 2.5s")
	assert_true(phase_data.get("phase") == &"EXPOSED", "boss_phase_changed emitted EXPOSED")
	EventBus.boss_phase_changed.disconnect(on_phase_changed)

	# Phase 2 speed multiplier application (Item 6: 1.2x)
	assert_true(is_equal_approx(bulwark.speed_multiplier, 1.2), "Phase 2 speed multiplier 1.2 applied in EXPOSED")

	# Phase EXPOSED resistances (Item 6: 1.25x for all types, no immunities)
	assert_true(bulwark.get_resist(Enums.DamageType.PIERCE) == 1.25, "EXPOSED takes 1.25x PIERCE")
	assert_true(bulwark.get_resist(Enums.DamageType.MAGIC) == 1.25, "EXPOSED takes 1.25x MAGIC")
	assert_true(bulwark.get_resist(Enums.DamageType.BLAST) == 1.25, "EXPOSED takes 1.25x BLAST")
	assert_true(bulwark.get_resist(Enums.DamageType.SLASH) == 1.25, "EXPOSED takes 1.25x SLASH")

	# Boss death and boss_defeated signal emission upon core HP depletion (Item 6)
	var death_event := {"defeated": false}
	var on_boss_defeated := func() -> void:
		death_event["defeated"] = true
	EventBus.boss_defeated.connect(on_boss_defeated)

	# Fatal core hit: current_core_hp is 700. Hit with 2000 TRUE damage.
	# Actual damage deducted should be 700, not 2000 (Item 1).
	var fatal_dealt := bulwark.take_damage(DamageInfo.new(2000, Enums.DamageType.TRUE))
	assert_true(fatal_dealt == 700, "take_damage returns remaining core HP (700) instead of incoming 2000 on fatal hit")
	assert_true(bulwark.current_core_hp == 0, "Core HP reduced to 0")
	assert_true(bulwark.health.hp == 0, "Total health reduced to 0")
	assert_true(bulwark.is_dead == true, "Boss marked as dead")
	assert_true(death_event["defeated"] == true, "EventBus.boss_defeated signal emitted upon core HP depletion")
	EventBus.boss_defeated.disconnect(on_boss_defeated)

	bulwark.free()


func test_bulwark_fortress_targeting_point() -> void:
	print("\n[GROUP 6] Bulwark Fortress Targeting Point")
	var fortress := Node3D.new()
	fortress.add_to_group(&"fortress")
	add_child(fortress)

	var boss_point := Node3D.new()
	boss_point.name = "BossMeleePoint"
	boss_point.position = Vector3(-6.5, 0.0, 0.0)
	boss_point.add_to_group(&"boss_melee_point")
	add_child(boss_point)

	var bulwark := BULWARK_SCENE.instantiate() as Bulwark
	add_child(bulwark)

	var target_pt: Vector3 = bulwark._get_attack_point(fortress)
	assert_true(target_pt.is_equal_approx(boss_point.global_position), "Bulwark routes to dedicated boss melee point")

	bulwark.free()
	boss_point.free()
	fortress.free()


func test_bulwark_anti_stuck_ladder_and_cull_protection() -> void:
	print("\n[GROUP 6B] Bulwark Anti-Stuck Ladder & Protection")
	var grunt := GRUNT_SCENE.instantiate() as Enemy
	var bulwark := BULWARK_SCENE.instantiate() as Bulwark
	add_child(grunt)
	add_child(bulwark)

	assert_true(grunt.can_be_recycled() == true, "Normal enemy can be recycled")
	assert_true(grunt.can_be_culled() == true, "Normal enemy can be culled")
	assert_true(bulwark.can_be_recycled() == false, "Boss cannot be recycled")
	assert_true(bulwark.can_be_culled() == false, "Boss cannot be culled")

	grunt.free()

	var target_dummy := Node3D.new()
	target_dummy.position = Vector3(0.0, 0.0, 0.0)
	add_child(target_dummy)

	var barricade := Node3D.new()
	barricade.position = Vector3(18.0, 0.0, 0.0)
	barricade.add_to_group(&"barricade")
	add_child(barricade)

	bulwark.global_position = Vector3(20.0, 0.0, 0.0)
	bulwark.current_target = target_dummy
	bulwark.current_state = Enums.EnemyState.ADVANCE
	bulwark.spawn_grace = false
	bulwark.nav_progress = 10.0

	var logged_tiers: Array[int] = []
	var on_stuck := func(tier: int, _enemy_type: StringName, _pos: Vector3, _wave_idx: int):
		logged_tiers.append(tier)
	EventBus.stuck_event_logged.connect(on_stuck)

	bulwark._update_stuck_detection(1.0)
	assert_true(logged_tiers.is_empty(), "No stuck events before threshold")

	bulwark._update_stuck_detection(4.0)
	assert_true(logged_tiers.has(1), "Tier 1 event logged at 5s")
	assert_true(bulwark._current_stuck_tier == 1, "Current stuck tier is 1")

	bulwark._update_stuck_detection(5.0)
	assert_true(logged_tiers.has(2), "Tier 2 event logged at 10s")
	assert_true(bulwark._current_stuck_tier == 2, "Current stuck tier is 2")
	assert_true(bulwark.current_target == barricade, "Tier 2 switches target to blocking structure")

	var pos_before_hop := bulwark.global_position
	bulwark._update_stuck_detection(5.0)
	assert_true(logged_tiers.has(3), "Tier 3 event logged at 15s")
	assert_true(bulwark._current_stuck_tier == 0, "Stuck tier resets to 0 after Tier 3 hop")
	assert_true(bulwark._stuck_timer == 0.0, "Stuck timer resets to 0 after Tier 3 hop")
	assert_true(bulwark.global_position.distance_to(pos_before_hop) > 0.0, "Bulwark position hopped forward")

	bulwark._stuck_timer = 3.0
	bulwark.nav_progress += 2.0
	bulwark._update_stuck_detection(GameConfig.stuck_reset_time)
	assert_true(bulwark._stuck_timer == 0.0, "Stuck timer cleared after sustained progress")

	EventBus.stuck_event_logged.disconnect(on_stuck)
	barricade.free()
	target_dummy.free()
	bulwark.free()


func test_bulwark_stomp_telegraph_and_shake() -> void:
	print("\n[GROUP 7] Bulwark Stomp Telegraph and Screen Shake")
	var bulwark := BULWARK_SCENE.instantiate() as Bulwark
	bulwark.position = Vector3(5.0, 0.0, 0.0)
	add_child(bulwark)

	var telegraph_data := {}
	var on_telegraph := func(shape: StringName, pos: Vector3, radius: float, duration: float):
		telegraph_data["shape"] = shape
		telegraph_data["pos"] = pos
		telegraph_data["radius"] = radius
		telegraph_data["duration"] = duration
	EventBus.telegraph_started.connect(on_telegraph)

	bulwark._play_attack_anim()
	assert_true(telegraph_data.get("shape") == &"stomp", "Telegraph started with stomp shape")
	assert_true(telegraph_data.get("radius") == 3.0, "Telegraph radius is 3.0")
	assert_true(telegraph_data.get("duration") == 1.0, "Telegraph duration matches windup (1.0)")
	EventBus.telegraph_started.disconnect(on_telegraph)

	var shake_data := {}
	var on_shake := func(intensity: float, source: StringName):
		shake_data["intensity"] = intensity
		shake_data["source"] = source
	EventBus.screen_shake_requested.connect(on_shake)

	bulwark.execute_stomp()
	assert_true(shake_data.get("intensity") == 0.6, "Screen shake requested with 0.6 intensity")
	assert_true(shake_data.get("source") == &"stomp", "Screen shake source is stomp")
	EventBus.screen_shake_requested.disconnect(on_shake)

	bulwark.free()


func test_bulwark_stomp_no_friendly_fire() -> void:
	print("\n[GROUP 8] Bulwark Stomp Friendly Fire Check")
	var bulwark := BULWARK_SCENE.instantiate() as Bulwark
	bulwark.position = Vector3(0.0, 0.0, 0.0)
	add_child(bulwark)

	var ally_grunt := GRUNT_SCENE.instantiate() as Enemy
	ally_grunt.position = bulwark.get_stomp_center() + Vector3(1.0, 0.0, 0.0)
	add_child(ally_grunt)

	var initial_hp: int = ally_grunt.health.hp
	bulwark.execute_stomp()

	assert_true(ally_grunt.health.hp == initial_hp, "Allied enemy takes zero damage from boss stomp")

	ally_grunt.free()
	bulwark.free()


func test_bulwark_stomp_commander_interaction() -> void:
	print("\n[GROUP 9] Bulwark Stomp Commander Hit & Stun")
	var bulwark := BULWARK_SCENE.instantiate() as Bulwark
	bulwark.position = Vector3(0.0, 0.0, 0.0)
	add_child(bulwark)

	var cmd_mock := MockCommander.new()
	cmd_mock.position = bulwark.get_stomp_center() + Vector3(1.5, 0.0, 0.0)  # 1.5 m from where the mace lands
	add_child(cmd_mock)

	bulwark.execute_stomp()
	assert_true(cmd_mock.damage_taken == 30, "Commander takes 30 BLAST damage")
	assert_true(cmd_mock.knockback_taken == 3.0, "Commander receives 3.0 knockback")
	assert_true(cmd_mock.stun_duration == 0.0, "Commander receives zero stun by default")

	var boss_data := bulwark.data.duplicate() as BossData
	boss_data.stomp_stun_duration = 1.5
	bulwark.data = boss_data
	bulwark.execute_stomp()
	assert_true(cmd_mock.stun_duration == 1.5, "Commander receives 1.5s stun when configured")

	cmd_mock.free()
	bulwark.free()


func test_bulwark_stomp_dodge_evasion() -> void:
	print("\n[GROUP 10] Bulwark Stomp Dodge Evasion")
	var bulwark := BULWARK_SCENE.instantiate() as Bulwark
	bulwark.position = Vector3(0.0, 0.0, 0.0)
	add_child(bulwark)

	var boss_data := bulwark.data.duplicate() as BossData
	boss_data.stomp_stun_duration = 1.5
	bulwark.data = boss_data

	var cmd_mock := MockCommander.new()
	cmd_mock.position = bulwark.get_stomp_center() + Vector3(1.5, 0.0, 0.0)  # 1.5 m from where the mace lands
	cmd_mock.is_dodging = true
	add_child(cmd_mock)

	bulwark.execute_stomp()
	assert_true(cmd_mock.damage_taken == 0, "Dodging commander takes zero damage")
	assert_true(cmd_mock.knockback_taken == 0.0, "Dodging commander takes zero knockback")
	assert_true(cmd_mock.stun_duration == 0.0, "Dodging commander receives zero stun")

	cmd_mock.free()
	bulwark.free()


func test_bulwark_stomp_deploy_immunity() -> void:
	print("\n[GROUP 11] Bulwark Stomp Deploy Knockback Immunity")
	var bulwark := BULWARK_SCENE.instantiate() as Bulwark
	bulwark.position = Vector3(0.0, 0.0, 0.0)
	add_child(bulwark)

	var cmd_mock := MockCommander.new()
	cmd_mock.position = bulwark.get_stomp_center() + Vector3(1.5, 0.0, 0.0)  # 1.5 m from where the mace lands
	cmd_mock.is_deploying = true
	add_child(cmd_mock)

	bulwark.execute_stomp()
	assert_true(cmd_mock.damage_taken == 30, "Deploying commander still takes damage")
	assert_true(cmd_mock.knockback_taken == 0.0, "Deploying commander has zero knockback")
	assert_true(cmd_mock.stun_duration == 0.0, "Deploying commander receives zero stun by default")

	var boss_data := bulwark.data.duplicate() as BossData
	boss_data.stomp_stun_duration = 1.5
	bulwark.data = boss_data
	bulwark.execute_stomp()
	assert_true(cmd_mock.stun_duration == 1.5, "Deploying commander still takes stun when configured")

	cmd_mock.free()
	bulwark.free()


func test_wave_5_boss_spawn_and_defeat() -> void:
	print("\n[GROUP 12] Wave 5 Boss Spawn & Defeat")
	var wm := WaveManager.new()
	wm.auto_advance_summary = false
	wm.current_wave = 5
	add_child(wm)

	var record := {"spawned": false, "defeated": false}
	var on_boss_spawned := func(): record["spawned"] = true
	EventBus.boss_spawned.connect(on_boss_spawned)

	wm.start_combat()
	assert_true(wm.wave_state == Enums.WaveState.BOSS_COMBAT, "Wave 5 enters BOSS_COMBAT state")
	assert_true(record["spawned"], "EventBus.boss_spawned emitted on wave 5 start")

	var boss_node := get_tree().get_first_node_in_group(&"boss") as Bulwark
	assert_true(boss_node != null, "Bulwark boss instantiated into tree")

	EventBus.boss_spawned.disconnect(on_boss_spawned)

	var on_boss_defeated := func(): record["defeated"] = true
	EventBus.boss_defeated.connect(on_boss_defeated)

	boss_node.spawn_grace = false
	boss_node.take_damage(DamageInfo.new(999999, Enums.DamageType.TRUE))
	boss_node.take_damage(DamageInfo.new(999999, Enums.DamageType.TRUE))
	assert_true(record["defeated"], "Boss defeat signal emitted on Bulwark death")
	assert_true(wm.get("_boss_defeated_this_wave") == true, "WaveManager records boss defeated this wave")

	EventBus.boss_defeated.disconnect(on_boss_defeated)
	wm.free()


func test_reward_pick_flow() -> void:
	print("\n[GROUP 13] Reward Pick Flow (Contract Alignment with TV3 & TV4)")
	var wm := WaveManager.new()
	wm.enable_reward_pick = true
	wm.auto_advance_summary = false
	wm.current_wave = 1
	add_child(wm)

	var tracker: Node = wm.get("_xp_tracker")
	assert_true(tracker != null, "WaveManager has XpTracker child")

	tracker.set("pending_picks", 2)
	wm.wave_state = Enums.WaveState.SUMMARY

	wm.advance_from_summary()
	assert_true(wm.wave_state == Enums.WaveState.REWARD_PICK, "Advances from SUMMARY to REWARD_PICK when pending_picks > 0")
	assert_true(TimeManager.has_pause_reason(TimeManager.REASON_REWARD_PICK), "Simulation paused under REWARD_PICK reason")

	EventBus.reward_picked.emit(&"vitality", &"STAT", 1)
	assert_true(tracker.get("pending_picks") == 1, "First pick decrements pending_picks to 1")
	assert_true(wm.wave_state == Enums.WaveState.REWARD_PICK, "Remains in REWARD_PICK while pending_picks > 0")

	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	assert_true(tracker.get("pending_picks") == 0, "Second pick decrements pending_picks to 0")
	assert_true(wm.wave_state == Enums.WaveState.PREP, "Transitions to PREP once all picks consumed")
	assert_true(not TimeManager.has_pause_reason(TimeManager.REASON_REWARD_PICK), "Pause released upon exiting REWARD_PICK")
	assert_true(wm.current_wave == 2, "Wave advanced to 2")

	wm.free()


func test_no_unit_collision_and_fortress_slots() -> void:
	print("\n[GROUP 14] 20 Grunts Pass Through Same Point Without Avoidance Pushing")
	# 1. Verify Fortress slot cap remains 12
	var fstats: FortressStats = preload("res://data/config/fortress_stats.tres")
	assert_true(fstats != null and fstats.melee_slots == 12, "Fortress max attackers remains exactly 12")

	# Instantiate corridor level containing Fortress and navigation mesh
	var level: Node = LEVEL_SCENE.instantiate()
	add_child(level)
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	for _i in range(3):
		await get_tree().physics_frame

	# 2. Instantiate 20 Grunts at the exact same location walking to the Fortress
	var grunts: Array[Enemy] = []
	var spawn_pos := Vector3(-6.0, 0.1, 0.0)
	for i in range(20):
		var g := GRUNT_SCENE.instantiate() as Enemy
		g.data = g.data.duplicate()
		g.data.target_rules = [&"FORTRESS"] as Array[StringName]
		g.position = spawn_pos
		level.add_child(g)
		g.spawn_grace = false
		g.is_in_spawn_zone = false
		g.change_state(Enums.EnemyState.ADVANCE)
		grunts.append(g)

	# 3. Check all grunts have avoidance enabled with layer separation (agents on layer 2, mask excludes layer 2)
	var all_layer_separated := true
	for g in grunts:
		if not g.nav.avoidance_enabled or g.nav.avoidance_layers != 2 or (g.nav.avoidance_mask & 2) != 0:
			all_layer_separated = false
			break
	assert_true(all_layer_separated, "All 20 Grunts have unit-to-unit avoidance disabled via layer separation")

	# 4. Await physics frames while walking to Fortress and assert no separation push
	var no_separation_push := true
	var max_attacking := 0
	for frame in range(250):
		await get_tree().physics_frame
		if frame < 30:
			for g in grunts:
				if not g.position.is_equal_approx(grunts[0].position):
					no_separation_push = false
					break
		var attacking_count := 0
		for g in grunts:
			if g.current_target == fortress and g.current_state == Enums.EnemyState.ATTACK:
				attacking_count += 1
		max_attacking = maxi(max_attacking, attacking_count)
		if max_attacking == 12:
			break

	assert_true(no_separation_push, "All 20 Grunts share the exact same position without pushing each other apart")
	assert_true(max_attacking > 0 and max_attacking <= 12, "At most 12 Grunts attack the Fortress (got %d attacking)" % max_attacking)

	for g in grunts:
		g.free()
	level.free()


class MockCommander extends Node3D:
	var is_dodging: bool = false
	var is_deploying: bool = false
	var damage_taken: int = 0
	var knockback_taken: float = 0.0
	var stun_duration: float = 0.0

	func _init() -> void:
		add_to_group(&"commander")
		# The hurt box the boss's hit queries find, same shape and layer as the real commander's.
		var hurt := Area3D.new()
		hurt.name = &"HurtBox"
		hurt.collision_layer = HitboxQuery.COMMANDER_HURT_LAYER
		hurt.collision_mask = 0
		hurt.monitoring = false
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		var col := CollisionShape3D.new()
		col.shape = capsule
		col.position = Vector3(0.0, 0.9, 0.0)
		hurt.add_child(col)
		add_child(hurt)

	func take_damage(info: DamageInfo) -> void:
		damage_taken += info.amount
		knockback_taken = info.knockback_force

	func apply_stun(duration: float) -> void:
		stun_duration = duration
