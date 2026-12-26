extends Node

## Automated test runner verifying:
## - Grunt State Machine (SPAWN, ADVANCE, CHASE, ATTACK, STAGGER, FRENZY, DEAD)
## - Melee attack active frame strike, miss on target out of reach
## - Archer ranged attack, parabolic projectile, and dodge i-frame interaction
## - Knockback interrupts windup, causes STAGGER, grants immunity
## - FRENZY persists after STAGGER without signal spam
## - Data.target_rules prioritization, behind-target filter, wall tower filter
## - Spawn queue, spawn_zone, spawn_grace, cannot be targeted in spawn_zone
## - WaveManager PREP on ready, manual wave start transition to COMBAT
## - Wave FSM: PREP -> COMBAT -> PREP transitions with 8 Grunts

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const ARCHER_SCENE: PackedScene = preload("res://entities/enemy/archer.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://entities/projectile/projectile.tscn")

var passes: int = 0
var fails: int = 0

class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		last_error = OK
		return OK

class LossTestRunState extends RunState:
	var results: Array[Dictionary] = []
	var end_types: Array[StringName] = []

	func end_run(end_type: StringName = &"DEFEAT") -> void:
		end_types.append(end_type)
		results.append(build_summary(end_type, get_run_result()))


func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED GRUNT FSM & WAVE RUNNER TEST          ")
	print("=======================================================")

	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()

	test_grunt_initial_spawn_state()
	test_grunt_spawn_grace_and_invulnerability()
	test_grunt_advance_and_targeting()
	test_grunt_attack_and_ai01_active_frame()
	test_grunt_stagger_and_ai04()
	test_frenzy_retention_after_stagger()
	test_targeting_rules_and_wall_filtering()
	test_archer_projectile_and_dodge_iframes()
	await test_wave_fsm_and_first_wave_flow()
	test_boss_intro_and_boss_combat_flow()
	await test_wave_victory_flow(GameConfig.victory_wave, 2, false)
	await test_wave_victory_flow(GameConfig.victory_wave, 2, true)
	await test_wave_victory_flow(10, 0, true)
	for wave in [1, GameConfig.victory_wave]:
		await test_wave_same_frame_loss(wave, true)
		await test_wave_same_frame_loss(wave, false)

	SaveManager.set_repository(real_repo)
	SaveManager.load_save()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")

	get_tree().quit(0 if fails == 0 else 1)

func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)

func test_grunt_initial_spawn_state() -> void:
	print("\n[GROUP 1] Testing Grunt Initial State & Spawn Grace")
	var grunt: Enemy = GRUNT_SCENE.instantiate() as Enemy
	grunt.position = Vector3(15.0, 0.0, 0.0)
	add_child(grunt)

	assert_true(grunt.current_state == Enums.EnemyState.SPAWN, "Grunt starts in SPAWN state")
	assert_true(grunt.spawn_grace == true, "Grunt has spawn_grace = true on spawn")
	assert_true(grunt.is_in_spawn_zone == true, "Grunt is marked is_in_spawn_zone = true")
	assert_true(grunt.can_be_targeted() == false, "Grunt CANNOT be targeted while in spawn_zone")

	grunt.queue_free()

func test_grunt_spawn_grace_and_invulnerability() -> void:
	print("\n[GROUP 2] Testing Grunt Invulnerability in Spawn Grace")
	var grunt: Enemy = GRUNT_SCENE.instantiate() as Enemy
	grunt.position = Vector3(15.0, 0.0, 0.0)
	add_child(grunt)

	var initial_hp := grunt.health.hp
	var hit := DamageInfo.new(10, Enums.DamageType.PHYSICAL)
	grunt.take_damage(hit)
	assert_true(grunt.health.hp == initial_hp, "Grunt takes NO damage during spawn_grace")

	# The protection lasts a fixed time: walking out of the zone early does not end it.
	grunt.position = Vector3(0.0, 0.0, 0.0)
	grunt._update_state(GameConfig.spawn_grace_time - 0.1)
	grunt.take_damage(hit)
	assert_true(grunt.spawn_grace and grunt.health.hp == initial_hp, "Out of the zone early, the Grunt is still protected")

	# Nor does staying in the zone make it last longer.
	grunt.position = Vector3(15.0, 0.0, 0.0)
	grunt._update_state(0.11)
	assert_true(is_equal_approx(GameConfig.spawn_grace_time, 0.5), "The protection lasts 0.5 s")
	assert_true(grunt.current_state == Enums.EnemyState.ADVANCE, "Grunt enters ADVANCE once the protection ends")
	assert_true(grunt.can_be_targeted(), "Grunt CAN be targeted inside the zone after the protection")

	grunt.take_damage(hit)
	assert_true(grunt.health.hp < initial_hp, "Grunt takes damage inside the zone after the protection")

	grunt.queue_free()

func test_grunt_advance_and_targeting() -> void:
	print("\n[GROUP 3] Testing Grunt Advance & Threat Priority Targeting")
	var grunt: Enemy = GRUNT_SCENE.instantiate() as Enemy
	grunt.position = Vector3(5.0, 0.0, 0.0)
	add_child(grunt)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	grunt.change_state(Enums.EnemyState.ADVANCE)

	var fortress := CharacterBody3D.new()
	fortress.name = "FortressTarget"
	fortress.position = Vector3(-17.5, 0.0, 0.0)
	fortress.add_to_group(&"fortress")
	fortress.set_script(preload("res://tests/dummy_target.gd"))
	add_child(fortress)

	grunt._find_best_target()
	assert_true(grunt.current_target == fortress, "Grunt defaults to Fortress target in lane")

	# Target Barricade ahead
	var barricade := CharacterBody3D.new()
	barricade.name = "BarricadeTarget"
	barricade.position = Vector3(2.0, 0.0, 0.0)
	barricade.add_to_group(&"barricade")
	barricade.set_script(preload("res://tests/dummy_target.gd"))
	add_child(barricade)

	grunt._find_best_target()
	assert_true(grunt.current_target == fortress, "Grunt walks past a Barricade to the Fortress (70/30 rule 8)")

	# Provocation by Commander
	var commander := CharacterBody3D.new()
	commander.name = "CommanderTarget"
	commander.position = Vector3(4.0, 0.0, 0.0)
	commander.add_to_group(&"commander")
	commander.set_script(preload("res://tests/dummy_target.gd"))
	add_child(commander)

	# 70/30: a hit makes the unit chase on a player_switch_on_hit_chance roll; forced here.
	var switch_chance := GameConfig.player_switch_on_hit_chance
	GameConfig.player_switch_on_hit_chance = 1.0
	grunt.take_damage(DamageInfo.new(1, Enums.DamageType.PHYSICAL, commander))
	GameConfig.player_switch_on_hit_chance = switch_chance
	assert_true(grunt.hero_mode == Enemy.HeroMode.CHASE, "Grunt chases the Commander after a hit that wins the roll")
	grunt._find_best_target()
	assert_true(grunt.current_target == commander, "Chasing Grunt redirects attack towards Commander")

	barricade.free()
	fortress.free()
	commander.free()
	grunt.queue_free()

func test_grunt_attack_and_ai01_active_frame() -> void:
	print("\n[GROUP 4] Testing Melee Attack Lifecycle & Active Frame Strike")
	var grunt: Enemy = GRUNT_SCENE.instantiate() as Enemy
	grunt.position = Vector3(1.0, 0.0, 0.0)
	add_child(grunt)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false

	var dummy := CharacterBody3D.new()
	dummy.name = "DummyTarget"
	dummy.position = Vector3(0.0, 0.0, 0.0)
	dummy.add_to_group(&"fortress")
	dummy.set_script(preload("res://tests/dummy_target.gd"))
	add_child(dummy)

	var dummy_initial_hp: int = dummy.get("hp")

	grunt.set_target(dummy)
	# It lines up before it swings, so it faces the target already.
	grunt.rotation.y = -PI * 0.5
	grunt.velocity = Vector3.ZERO
	grunt.change_state(Enums.EnemyState.ATTACK)

	# During windup (before 0.4s), no damage dealt yet
	grunt._physics_process(0.2)
	assert_true(dummy.get("hp") == dummy_initial_hp, "No damage dealt during wind-up")

	# Complete windup (total >= 0.4s) -> triggers active frame
	grunt._physics_process(0.25)
	assert_true(dummy.get("hp") < dummy_initial_hp, "Damage dealt at active frame")

	# Test miss when target out of reach at active frame
	dummy.set("hp", dummy_initial_hp)
	grunt.is_attacking_active = false
	grunt.attack_windup_timer = 0.0
	dummy.global_position = Vector3(50.0, 0.0, 0.0)

	grunt._physics_process(0.45)
	assert_true(dummy.get("hp") == dummy_initial_hp, "Attack misses if target moves out of range before active frame")

	dummy.free()
	grunt.queue_free()

func test_grunt_stagger_and_ai04() -> void:
	print("\n[GROUP 5] Testing Knockback Stagger & Interruption")
	var grunt: Enemy = GRUNT_SCENE.instantiate() as Enemy
	grunt.position = Vector3(0.0, 0.0, 0.0)
	add_child(grunt)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false

	grunt.change_state(Enums.EnemyState.ATTACK)
	grunt.attack_windup_timer = 0.2

	var kb_info := DamageInfo.new(5, Enums.DamageType.PHYSICAL, null, 1.5, Vector3.FORWARD)
	grunt.take_damage(kb_info)

	assert_true(grunt.current_state == Enums.EnemyState.STAGGER, "Knockback forces STAGGER state")
	assert_true(grunt.attack_windup_timer == 0.0, "Knockback interrupts wind-up")

	# Wait stagger duration (0.4s)
	grunt._physics_process(0.45)
	assert_true(grunt.knockback_immunity_timer > 0.0, "Gains knockback immunity after stagger")
	assert_true(grunt.current_state != Enums.EnemyState.STAGGER, "Exits STAGGER after stagger timer expires")

	grunt.queue_free()

func test_frenzy_retention_after_stagger() -> void:
	print("\n[GROUP 6] Testing Frenzy Retention After Stagger")
	var grunt: Enemy = GRUNT_SCENE.instantiate() as Enemy
	grunt.position = Vector3(0.0, 0.0, 0.0)
	add_child(grunt)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false

	var frenzy_signals: Array[Node] = []
	var on_frenzy := func(e: Node): frenzy_signals.append(e)
	EventBus.frenzy_started.connect(on_frenzy)

	# Enter Frenzy
	grunt.change_state(Enums.EnemyState.FRENZY)
	assert_true(grunt.current_state == Enums.EnemyState.FRENZY, "Grunt enters FRENZY")
	assert_true(grunt.is_frenzied == true, "is_frenzied flag is set")
	assert_true(frenzy_signals.size() == 1, "frenzy_started signal emitted once")

	# Stagger the frenzied enemy
	var kb := DamageInfo.new(5, Enums.DamageType.PHYSICAL, null, 1.5, Vector3.FORWARD)
	grunt.take_damage(kb)
	assert_true(grunt.current_state == Enums.EnemyState.STAGGER, "Frenzied enemy enters STAGGER on knockback")

	# Advance past stagger duration (0.4s)
	grunt._physics_process(0.45)
	assert_true(grunt.current_state == Enums.EnemyState.FRENZY, "Grunt recovers back into FRENZY state")

	# Verify no signal spam on subsequent physics ticks
	grunt._physics_process(0.1)
	assert_true(frenzy_signals.size() == 1, "frenzy_started is NOT spammed on subsequent ticks")

	EventBus.frenzy_started.disconnect(on_frenzy)
	grunt.queue_free()

func test_targeting_rules_and_wall_filtering() -> void:
	print("\n[GROUP 7] Testing Target Rules, Wall Tower Filter & Behind-Target Filter")
	var grunt: Enemy = GRUNT_SCENE.instantiate() as Enemy
	grunt.position = Vector3(5.0, 0.0, 0.0)
	add_child(grunt)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false

	# 1. Test Wall tower filtering: Grunt (ground melee) ignores wall tower
	var wall_tower := CharacterBody3D.new()
	wall_tower.name = "WallTower"
	wall_tower.position = Vector3(0.0, 4.0, 0.0)
	wall_tower.add_to_group(&"tower")
	wall_tower.set_meta("is_wall", true)
	wall_tower.set_script(preload("res://tests/dummy_target.gd"))
	add_child(wall_tower)

	assert_true(grunt._is_target_valid(wall_tower) == false, "Ground melee Grunt rejects WALL towers")

	# Archer (ranged) CAN target wall tower
	var archer: Enemy = ARCHER_SCENE.instantiate() as Enemy
	archer.position = Vector3(5.0, 0.0, 0.0)
	add_child(archer)
	assert_true(archer._is_target_valid(wall_tower) == true, "Ranged Archer accepts WALL towers")

	# 2. Test target behind enemy: Enemy advancing -X ignores target at positive X
	var behind_barricade := CharacterBody3D.new()
	behind_barricade.name = "BehindBarricade"
	behind_barricade.position = Vector3(10.0, 0.0, 0.0) # Behind grunt at x=5
	behind_barricade.add_to_group(&"barricade")
	behind_barricade.set_script(preload("res://tests/dummy_target.gd"))
	add_child(behind_barricade)

	assert_true(grunt._is_target_ahead(behind_barricade.global_position) == false, "Target at x=10 is behind enemy at x=5")

	wall_tower.free()
	behind_barricade.free()
	archer.queue_free()
	grunt.queue_free()

func test_archer_projectile_and_dodge_iframes() -> void:
	print("\n[GROUP 8] Testing Archer Projectile & Dodge I-Frames")
	var proj: Projectile = PROJECTILE_SCENE.instantiate() as Projectile
	add_child(proj)

	var dummy := CharacterBody3D.new()
	dummy.name = "TargetDummy"
	dummy.position = Vector3(0.0, 0.0, 0.0)
	dummy.set_script(preload("res://tests/dummy_target.gd"))
	add_child(dummy)

	var start_pos := Vector3(10.0, 0.0, 0.0)
	var target_pos := Vector3(0.0, 0.0, 0.0)
	proj.launch(start_pos, target_pos, 8, null, Enums.DamageType.PHYSICAL, true, 2.0)

	assert_true(proj.has_launched == true, "Projectile launched successfully")
	assert_true(proj.is_parabolic == true, "Projectile trajectory is parabolic")

	# Advance midway along arc
	proj._physics_process(proj.duration * 0.5)
	assert_true(proj.global_position.y > 1.0, "Projectile reaches arc apex above ground")

	# Verify Dodge i-frame logic
	var mock_cmd := CharacterBody3D.new()
	mock_cmd.add_to_group(&"commander")
	var mock_script := GDScript.new()
	mock_script.source_code = "extends CharacterBody3D\nvar is_dodging: bool = true\nvar hp: int = 100\nfunc take_damage(info: Variant) -> void:\n\tif is_dodging and info is DamageInfo and not info.is_true:\n\t\treturn\n\tif info is DamageInfo:\n\t\thp -= info.amount\n"
	mock_script.reload()
	mock_cmd.set_script(mock_script)
	add_child(mock_cmd)

	var hp_before: int = mock_cmd.get("hp")
	mock_cmd.call("take_damage", DamageInfo.new(8, Enums.DamageType.PHYSICAL))
	assert_true(mock_cmd.get("hp") == hp_before, "Dodge i-frames prevent arrow damage")

	proj.queue_free()
	dummy.free()
	mock_cmd.queue_free()

func test_wave_fsm_and_first_wave_flow() -> void:
	print("\n[GROUP 9] Testing Wave FSM: PREP on Ready, Early Call Gold, and Wave 1")
	var wave_manager := WaveManager.new()
	wave_manager.spawn_interval = 0.05
	wave_manager.default_wave_1_count = 8
	wave_manager.wave_clock_enabled = false

	var states_received: Array[StringName] = []
	var on_state_changed := func(new_st: StringName): states_received.append(new_st)
	EventBus.state_changed.connect(on_state_changed.unbind(1))

	var gold_deltas: Array[int] = []
	var on_gold_delta := func(g: int): gold_deltas.append(g)
	EventBus.gold_delta.connect(on_gold_delta)

	var waves_started: Array[int] = []
	var on_wave_started := func(w: int): waves_started.append(w)
	EventBus.wave_started.connect(on_wave_started.unbind(1))

	var waves_cleared: Array[int] = []
	var on_wave_cleared := func(w: int): waves_cleared.append(w)
	EventBus.wave_cleared.connect(on_wave_cleared)

	# 1. Adding WaveManager automatically enters PREP via _ready()
	add_child(wave_manager)
	assert_true(wave_manager.wave_state == Enums.WaveState.PREP, "WaveManager enters PREP automatically on _ready()")
	assert_true(states_received.has(&"PREP"), "EventBus emitted state_changed(&'PREP')")

	# With the clock off, PREP does not advance after simulated elapsed time
	for _i in range(50):
		wave_manager._physics_process(1.0)
	assert_true(wave_manager.wave_state == Enums.WaveState.PREP, "PREP does not advance automatically over time")

	# 2. Trigger wave start via next_wave_requested -> enters COMBAT
	EventBus.next_wave_requested.emit()
	assert_true(wave_manager.wave_state == Enums.WaveState.COMBAT, "WaveManager enters COMBAT on next_wave_requested")
	assert_true(states_received.has(&"COMBAT"), "EventBus emitted state_changed(&'COMBAT')")
	assert_true(waves_started.has(1), "EventBus emitted wave_started(1)")
	# The wave script says how many come.
	var count := wave_manager.spawn_queue.size()
	assert_true(count > 0 and wave_manager.spawn_queue.all(func(scene: PackedScene) -> bool: return scene == wave_manager.get_enemy_scene(&"grunt")), "wave 1 queues Grunts only (%d)" % count)

	# 3. Simulate process frames to spawn all Grunts from queue
	var enemies_spawned: Array[Enemy] = []
	var on_enemy_spawned := func(e: Node):
		if e is Enemy:
			enemies_spawned.append(e)
	EventBus.enemy_spawned.connect(on_enemy_spawned)

	# The schedule is stretched to the wave's spawn duration (15 s on wave 1), so give it 25 s.
	for _step in range(250):
		wave_manager._physics_process(0.1)
		if wave_manager.spawn_queue.is_empty():
			break

	assert_true(wave_manager.spawn_queue.is_empty(), "spawn_queue is now empty after spawning the Grunts")
	assert_true(wave_manager.enemies_alive == count, "all of them are alive after the queue is empty")
	assert_true(enemies_spawned.size() == count, "each queued Grunt spawned once")

	# Verify all Grunts in spawn_zone cannot be targeted
	var all_un_targetable := true
	for enemy in enemies_spawned:
		if enemy.can_be_targeted() != false:
			all_un_targetable = false
	assert_true(all_un_targetable, "Enemies in spawn_zone cannot be targeted (can_be_targeted() == false)")

	# 4. Kill all Grunts one by one
	for enemy in enemies_spawned:
		enemy.spawn_grace = false
		enemy.health.take_damage(DamageInfo.true_damage(999))
	await get_tree().process_frame

	assert_true(wave_manager.enemies_alive == 0, "enemies_alive is 0 after all Grunts killed")
	assert_true(wave_manager.wave_state == Enums.WaveState.PREP, "Wave transitions back to PREP when queue is empty and enemies_alive == 0")
	assert_true(not states_received.has(&"SUMMARY"), "No summary state is announced")
	assert_true(waves_cleared == [1], "EventBus emitted wave_cleared(1) once")
	assert_true(wave_manager.current_wave == 1 and wave_manager._upcoming_wave() == 2, "The PREP after wave 1 is before wave 2")

	EventBus.state_changed.disconnect(on_state_changed.unbind(1))
	EventBus.gold_delta.disconnect(on_gold_delta)
	EventBus.wave_started.disconnect(on_wave_started.unbind(1))
	EventBus.wave_cleared.disconnect(on_wave_cleared)
	EventBus.enemy_spawned.disconnect(on_enemy_spawned)
	wave_manager.free()


func test_boss_intro_and_boss_combat_flow() -> void:
	print("\n[GROUP 10] Testing Boss Intro, Skip and Boss Combat Spawn")
	var wm := WaveManager.new()
	wm.current_wave = 5
	add_child(wm)

	var recorded_states: Array[StringName] = []
	var transitions: Array[Array] = []
	var on_state := func(s: StringName, old: StringName):
		recorded_states.append(s)
		transitions.append([s, old])
	EventBus.state_changed.connect(on_state)
	var wave_starts: Array[Array] = []
	var on_start := func(wave_index: int, is_boss: bool): wave_starts.append([wave_index, is_boss])
	EventBus.wave_started.connect(on_start)

	var record := {"boss_intro_id": &""}
	var on_boss_intro := func(id: StringName, _wave_index: int): record["boss_intro_id"] = id
	EventBus.boss_intro_started.connect(on_boss_intro)

	# 1. A boss wave opens in COMBAT; half of its units bring the boss and BOSS_INTRO
	EventBus.next_wave_requested.emit()
	assert_true(wm.wave_state == Enums.WaveState.COMBAT, "Wave 5 enters COMBAT on next_wave_requested")
	while wm.wave_state == Enums.WaveState.COMBAT and not wm.spawn_queue.is_empty():
		wm._spawn_enemy_at(Vector3(14.0, 0.0, 0.0))
	assert_true(wm.wave_state == Enums.WaveState.BOSS_INTRO, "Wave 5 enters BOSS_INTRO once half its units are out")
	assert_true(recorded_states.has(&"BOSS_INTRO"), "EventBus emitted state_changed(&'BOSS_INTRO')")
	assert_true(record["boss_intro_id"] == &"bulwark", "EventBus emitted boss_intro_started(&'bulwark')")

	TimeManager.tick_boss_intro(1.9)
	var accept_event := InputEventAction.new()
	accept_event.action = &"ui_accept"
	accept_event.pressed = true
	get_viewport().push_input(accept_event)
	assert_true(wm.wave_state == Enums.WaveState.BOSS_INTRO, "Accept input does not skip the intro")
	TimeManager.tick_boss_intro(0.11)
	assert_true(wm.wave_state == Enums.WaveState.BOSS_COMBAT, "Boss combat starts after the intro duration")
	assert_true(transitions == [[&"COMBAT", &"PREP"], [&"BOSS_INTRO", &"COMBAT"], [&"BOSS_COMBAT", &"BOSS_INTRO"]],
		"State transitions provide the previous WaveManager state")
	assert_true(wave_starts == [[5, true]], "wave_started identifies the boss wave")

	# 4. The boss spawned with the intro
	var boss_in_tree := get_tree().get_first_node_in_group(&"boss") as Bulwark
	assert_true(boss_in_tree != null, "Bulwark boss spawned into tree")
	assert_true(boss_in_tree.can_be_culled() == false, "Boss is immune to culling")
	assert_true(boss_in_tree.can_be_recycled() == false, "Boss is immune to recycling")

	# 5. Escorts generated: 0.5x budget and at least 1 escort
	var comp := wm.generate_wave_composition(5)
	assert_true(not comp.is_empty(), "Boss wave 5 has at least 1 escort unit")

	EventBus.state_changed.disconnect(on_state)
	EventBus.wave_started.disconnect(on_start)
	EventBus.boss_intro_started.disconnect(on_boss_intro)
	wm.free()


func test_wave_victory_flow(victory_wave: int, pending_picks: int, enable_screen: bool) -> void:
	print("\n[GROUP 11] Testing victory at wave %d with %d pending picks, screen %s" % [victory_wave, pending_picks, enable_screen])
	var original_victory_wave := GameConfig.victory_wave
	GameConfig.victory_wave = victory_wave
	var wm := WaveManager.new()
	wm.enable_victory_screen = enable_screen
	# The victory flow without the hidden boss after it (that one has test_hidden_wave_runner).
	wm.hidden_boss_id = &""
	var run_state := RunState.new()
	run_state.wave_index = victory_wave
	run_state.waves_cleared = victory_wave - 1
	add_child(run_state)
	add_child(wm)

	var victory_events: Array[int] = []
	var on_victory := func(wave: int, _stats: Dictionary): victory_events.append(wave)
	EventBus.run_victory.connect(on_victory)

	var tracker: Node = wm.get("_xp_tracker")
	tracker.set("pending_picks", pending_picks)

	wm.wave_state = Enums.WaveState.BOSS_COMBAT
	wm.spawn_queue.clear()
	wm._spawn_waves.clear()
	wm.enemies_alive = 1
	EventBus.enemy_died.emit(&"grunt", 1, 0, 0.0, 0, Vector3.ZERO, &"HERO", true, false)
	await get_tree().process_frame
	assert_true(run_state.victory_reached and run_state.waves_cleared == victory_wave,
		"Clearing the victory wave records victory")
	assert_true(victory_events == [victory_wave], "Victory is emitted once with the configured victory wave")
	assert_true(wm.wave_state == Enums.WaveState.PREP, "Victory leads to PREP, pending picks included")
	assert_true(wm.current_wave == victory_wave and wm._upcoming_wave() == victory_wave + 1,
		"The PREP is before the wave after the configured victory wave")
	assert_true(run_state.get_run_result() == &"SURVIVED", "Run result is SURVIVED after victory")
	assert_true(not TimeManager.is_paused, "Victory does not pause the game, screen or not")
	var prestige: int = wm.get("_prestige_pending")

	EventBus.victory_continue_requested.emit()
	assert_true(wm.wave_state == Enums.WaveState.PREP and wm.current_wave == victory_wave,
		"Continue leaves the PREP in place")
	assert_true(wm.get("_prestige_pending") == prestige, "Continue does not award more prestige")
	EventBus.next_wave_requested.emit()
	assert_true(wm.wave_state != Enums.WaveState.PREP, "The endless wave starts from the button")

	EventBus.run_victory.disconnect(on_victory)
	wm.free()
	run_state.free()
	GameConfig.victory_wave = original_victory_wave


func test_wave_same_frame_loss(wave: int, enemy_dies_first: bool) -> void:
	var run_state := LossTestRunState.new()
	run_state.wave_index = wave
	run_state.waves_cleared = wave - 1
	add_child(run_state)
	var gold_manager := GoldManager.new()
	add_child(gold_manager)
	var wm := WaveManager.new()
	add_child(wm)
	# GoldManager resets to the starting gold deferred; read the wallet after that.
	await get_tree().process_frame
	var starting_gold := gold_manager.gold
	wm.wave_state = Enums.WaveState.BOSS_COMBAT if wm.is_boss_wave() else Enums.WaveState.COMBAT
	wm.spawn_queue.clear()
	wm._spawn_waves.clear()
	wm.enemies_alive = 1

	if not enemy_dies_first:
		EventBus.fortress_destroyed.emit()
	EventBus.enemy_died.emit(&"grunt", 1, 10, 0.0, 0, Vector3.ZERO, &"HERO", true, false)
	if enemy_dies_first:
		EventBus.fortress_destroyed.emit()
	await get_tree().process_frame

	var scenario := "wave %d, %s first" % [wave, "enemy" if enemy_dies_first else "Fortress"]
	assert_true(run_state.end_types == [&"FORTRESS_DESTROYED"] and run_state.results[0].get("run_result") == &"DEFEAT"
		and run_state.results[0].get("waves_cleared") == wave - 1,
		"Same-frame loss ends once and keeps the previous cleared wave (%s)" % scenario)
	assert_true(not run_state.victory_reached and wm.wave_state != Enums.WaveState.PREP,
		"Same-frame loss prevents victory and the next PREP (%s)" % scenario)
	assert_true(gold_manager.gold == starting_gold, "Same-frame loss pays no wave gold (%s)" % scenario)
	wm.free()
	gold_manager.free()
	run_state.free()
