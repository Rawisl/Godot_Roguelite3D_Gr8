extends Node

## Automated runner for the hidden boss after the last wave victory (WAVE ???), driven by hand:
## - the boss's summons spawn as real units of the wave, only during its fight
## - clearing the last wave shows the fake victory: no win recorded, no run_victory, no PREP
## - closing it starts the glitch once; the Necromancer comes after the glitch time, behind its intro
## - no Enrage countdown and no Hazard Trial during the fight
## - its death removes its summons without reward and is the real win: run_victory, PREP, then the first endless wave
## - a Fortress falling with it loses; an empty hidden_boss_id keeps the old flow; no weapon drop
## - the boss bar reads stage II, the intro knows the Necromancer
## - it drops the chests its mode sets for it, not those of the last wave's boss
## - on an endless boss wave that rolls it: escorts, no countdown, no Hazard Trial, summons, boss reward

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

class QuietRunState extends RunState:
	var ended: Array[StringName] = []
	func end_run(end_type: StringName = &"DEFEAT") -> void:
		ended.append(end_type)

## A Fortress with health, so the same-frame loss check can read it.
class FortressStub extends Node3D:
	var health: HealthComponent
	func _init() -> void:
		add_to_group(&"fortress")
		health = HealthComponent.new()
		health.max_hp = 1000
		add_child(health)

var passes: int = 0
var fails: int = 0

var _rs: QuietRunState
var _gold: GoldManager
var _wm: WaveManager
var _fortress: FortressStub
var _fake_shown: int = 0
var _victories: int = 0
var _hidden_started: int = 0


func _ready() -> void:
	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	var cycle_was := GameConfig.wave_cycle_enabled
	GameConfig.wave_cycle_enabled = false
	EventBus.hidden_victory_shown.connect(func(_s: Dictionary): _fake_shown += 1)
	EventBus.run_victory.connect(func(_w: int, _s: Dictionary): _victories += 1)
	EventBus.hidden_wave_started.connect(func(_t: float): _hidden_started += 1)

	await test_h1_h2_summons()
	await test_h3_fake_victory()
	await test_h4_glitch_then_boss_once()
	await test_h5_no_timer_no_hazard()
	await test_h6_real_win()
	await test_h7_fortress_loss_wins_over()
	await test_h8_empty_id_keeps_old_flow()
	await test_h9_no_weapon_drop()
	await test_h10_boss_bar_stage_two()
	test_h11_entrance_names_necromancer()
	await test_h12_boss_bar_calm_after_hiding()
	await test_h13_glitch_waits_for_a_pause()
	await test_h14_endless_boss_wave()
	await test_h15_chests_of_its_own()

	GameConfig.wave_cycle_enabled = cycle_was
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Cases
func test_h1_h2_summons() -> void:
	await _setup()
	var before := _wm.enemies_alive
	EventBus.boss_summon_requested.emit([&"grunt"] as Array[StringName], [Vector3(10, 0, 0)] as Array[Vector3])
	assert_true(_wm.enemies_alive == before and _summons().is_empty(), "H2 a summon outside the hidden fight spawns nothing")
	await _to_hidden_fight()
	before = _wm.enemies_alive
	EventBus.boss_summon_requested.emit([&"grunt", &"knight"] as Array[StringName], [Vector3(10, 0, 0), Vector3(12, 0, 0)] as Array[Vector3])
	assert_true(_summons().size() == 2 and _wm.enemies_alive == before + 2, "H1 the summons spawn as units of the fight")
	assert_true(_summons().all(func(s): return not s.spawn_grace and not s.is_in_spawn_zone and s.current_state != Enums.EnemyState.SPAWN and s.can_be_targeted()),
			"H1 fighting at once, with no spawn grace")
	await _teardown()


func test_h3_fake_victory() -> void:
	await _setup()
	var victories := _victories
	var fakes := _fake_shown
	await _clear_last_wave()
	assert_true(_fake_shown == fakes + 1, "H3 clearing the last wave shows the fake victory")
	assert_true(_victories == victories, "H3 no run_victory yet")
	assert_true(not _rs.victory_reached, "H3 the win is not recorded yet")
	assert_true(_wm.wave_state != Enums.WaveState.PREP, "H3 no PREP after the fake victory")
	assert_true(not _wm._can_call_next_wave(), "H3 no next wave button")
	await _teardown()


func test_h4_glitch_then_boss_once() -> void:
	await _setup()
	var sfx := preload("res://audio/necromancer_sfx.gd").new()
	add_child(sfx)
	assert_true(sfx._streams.is_empty(), "H4 no Necromancer clips loaded before the glitch")
	await _clear_last_wave()
	var started := _hidden_started
	EventBus.hidden_victory_closed.emit()
	EventBus.hidden_victory_closed.emit()
	assert_true(_hidden_started == started + 1, "H4 closing the fake victory starts the glitch once")
	assert_true(sfx.get_child_count() == 1 and sfx.get_child(0).stream.resource_path == sfx.CUES[&"glitch"].path, "H4 plays the glitch once")
	_wm._physics_process(_wm.hidden_glitch_time * 0.5)
	assert_true(_necromancers().is_empty(), "H4 the boss waits for the glitch to end")
	_wm._physics_process(_wm.hidden_glitch_time)
	_wm._physics_process(0.1)
	assert_true(_necromancers().size() == 1, "H4 exactly one Necromancer comes after the glitch")
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO, "H4 behind its intro")
	if _necromancers().size() == 1:
		var boss := _necromancers()[0] as Necromancer
		boss.cancel_all_moves()
		boss.start_action(NecromancerBrain.STAFF_LASER)
		assert_true(sfx.get_child_count() > 0 and sfx.get_child(0).stream.resource_path == sfx.CUES[&"charge"].path, "H4 the spawned boss plays its laser charge")
	for i in sfx.MAX_VOICES:
		sfx.play_cue(&"laser")
	sfx.play_cue(&"big_laser")
	assert_true(sfx.get_child_count() == sfx.MAX_VOICES and sfx._voices.back().stream.resource_path == sfx.CUES[&"big_laser"].path, "H4 a full pool still plays the big laser")
	sfx.stop_all()
	sfx.queue_free()
	await _teardown()


func test_h5_no_timer_no_hazard() -> void:
	await _setup()
	await _to_hidden_fight()
	var timer: Node = _wm.get("_boss_timer")
	assert_true(timer != null and not bool(timer.get("running")), "H5 no Enrage countdown in the hidden fight")
	var hazard := _wm.find_children("*", "HazardTrial", true, false)
	var watched: Variant = hazard[0].get("_watched_boss") if not hazard.is_empty() else null
	assert_true(watched == null, "H5 the Hazard Trial does not watch the Necromancer")
	await _teardown()


func test_h6_real_win() -> void:
	await _setup()
	await _to_hidden_fight()
	EventBus.boss_summon_requested.emit([&"grunt"] as Array[StringName], [Vector3(10, 0, 0)] as Array[Vector3])
	var gold_mid := _gold.gold
	var victories := _victories
	var boss := _necromancers()[0] as Necromancer
	await _kill_necromancer(boss)
	var summon_gold := _gold.gold - gold_mid - _wm._boss_gold_amount()
	assert_true(_summons().filter(func(s): return is_instance_valid(s) and not s.is_dead).is_empty(), "H6 its summons fall with it")
	assert_true(summon_gold <= 0, "H6 without kill reward")
	assert_true(_victories == victories + 1, "H6 its death sends run_victory")
	assert_true(_rs.victory_reached, "H6 the win is recorded")
	assert_true(_wm.wave_state == Enums.WaveState.PREP and _wm._upcoming_wave() == GameConfig.victory_wave + 1,
			"H6 then PREP before the first endless wave")
	assert_true(not _wm._waiting_victory_continue and _wm._can_call_next_wave(), "H6 with no second panel to wait for")
	await _teardown()


func test_h7_fortress_loss_wins_over() -> void:
	await _setup()
	await _to_hidden_fight()
	var victories := _victories
	var boss := _necromancers()[0] as Necromancer
	boss.stage = 2
	boss.revive_step = Necromancer.ReviveStep.NONE
	_fortress.health.hp = 0
	EventBus.fortress_destroyed.emit()
	boss._on_died()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_victories == victories and not _rs.victory_reached, "H7 a Fortress falling with the boss loses the run")
	await _teardown()


func test_h8_empty_id_keeps_old_flow() -> void:
	await _setup(false)
	var victories := _victories
	var fakes := _fake_shown
	await _clear_last_wave()
	assert_true(_fake_shown == fakes and _victories == victories + 1, "H8 without a hidden boss the last wave victory is the real one")
	assert_true(_rs.victory_reached and _wm.wave_state == Enums.WaveState.PREP, "H8 and PREP follows")
	await _teardown()


func test_h9_no_weapon_drop() -> void:
	await _setup()
	await _to_hidden_fight()
	var owned := _rs.owned_weapons.size()
	await _kill_necromancer(_necromancers()[0] as Necromancer)
	assert_true(_rs.owned_weapons.size() == owned, "H9 the Necromancer drops no weapon")
	await _teardown()


func test_h15_chests_of_its_own() -> void:
	await _setup()
	_rs.mode = GameModeData.load_mode(GameModeData.CAMPAIGN)
	var drops: Array[int] = []
	var on_drop := func(_at: Vector3, _id: StringName, count: int) -> void: drops.append(count)
	EventBus.boss_chests_dropped.connect(on_drop)
	await _to_hidden_fight()
	drops.clear()
	await _kill_necromancer(_necromancers()[0] as Necromancer)
	EventBus.boss_chests_dropped.disconnect(on_drop)
	assert_true(drops == [_rs.mode.hidden_boss_chests], "H15 the hidden boss drops its own number of chests, once")
	await _teardown()


func test_h10_boss_bar_stage_two() -> void:
	var bar_scene := load("res://ui/hud/parts/boss_bar.tscn") as PackedScene
	if bar_scene == null:
		assert_true(false, "H10 boss bar scene loads")
		return
	var bar := bar_scene.instantiate()
	add_child(bar)
	await get_tree().process_frame
	EventBus.boss_phase_changed.emit(Necromancer.STAGE_2_PHASE)
	EventBus.boss_hp_changed.emit(0, 900, Necromancer.STAGE_2_PHASE)
	assert_true(bar.has_method(&"get_stage_text") and bar.get_stage_text() == "II", "H10 the boss bar shows stage II")
	bar.queue_free()
	await get_tree().process_frame


func test_h11_entrance_names_necromancer() -> void:
	var entrance := preload("res://entities/enemy/cutscene/boss_entrance.gd")
	assert_true(ResourceLoader.exists(entrance.title_art(&"necromancer")), "H11 the Necromancer's entrance has his name lettered")


func test_h12_boss_bar_calm_after_hiding() -> void:
	var bar := (load("res://ui/hud/parts/boss_bar.tscn") as PackedScene).instantiate()
	add_child(bar)
	await get_tree().process_frame
	EventBus.boss_enraged.emit()
	var frame: Panel = bar._frame
	assert_true(frame.get_theme_stylebox(&"panel") == bar.enraged_style, "H12 an enraged boss has the red frame")
	EventBus.boss_defeated.emit()
	assert_true(not bar.visible and frame.get_theme_stylebox(&"panel") == bar.calm_style, "H12 the frame is calm again once the bar hides")
	bar.queue_free()
	await get_tree().process_frame


func test_h13_glitch_waits_for_a_pause() -> void:
	var glitch := GlitchOverlay.new()
	glitch.duration = 0.2
	add_child(glitch)
	get_tree().paused = true
	await get_tree().create_timer(0.5, true).timeout
	assert_true(is_instance_valid(glitch) and glitch._left > 0.0, "H13 a pause holds the glitch")
	get_tree().paused = false
	await get_tree().create_timer(0.4).timeout
	assert_true(not is_instance_valid(glitch), "H13 then it runs out")


func test_h14_endless_boss_wave() -> void:
	await _setup()
	_wm.hidden_wave = WaveManager.HiddenWave.DONE
	_rs.victory_reached = true
	_rs.waves_cleared = 32
	while not _wm.is_hidden_boss_wave(33):
		_wm.run_seed += 1
	_rs.wave_index = 33
	var hazard := _wm.find_children("*", "HazardTrial", true, false)[0] as HazardTrial
	_wm.start_prep()
	hazard.set_pity(Vector2(GameConfig.hazard_event_max_misses, 0.0))
	_wm.start_combat()
	hazard.roll_event(33)
	assert_true(hazard.event_wave != 33 and is_equal_approx(hazard.get_pity().x, GameConfig.hazard_event_max_misses),
			"H14 no Hazard event, and the wave does not count as missed")
	assert_true(_wm._boss_escorts_needed > 0, "H14 the wave keeps its escorts")
	_wm.spawn_queue.clear()
	_wm._spawn_waves.clear()
	_wm._release_pending_boss()
	_end_intro()
	await get_tree().process_frame
	assert_true(_necromancers().size() == 1, "H14 the Necromancer is the boss of wave 33")
	var boss := _necromancers()[0] as Necromancer
	var data := boss.data as BossData
	assert_true(boss.health.max_hp == data.get_scaled_core_hp(_wm.get_wave_mults(33).x * _wm.boss_hp_scale(33)),
			"H14 with the wave's health (%d)" % boss.health.max_hp)
	assert_true(hazard._watched_boss == null and hazard.forced_entry_refusal() == HazardTrial.REASON_NO_EVENT, "H14 the Hazard Trial leaves it alone")
	var timer: Node = _wm.get("_boss_timer")
	boss.health.hp -= 1
	EventBus.boss_hp_changed.emit(0, boss.health.hp, &"EXPOSED")
	assert_true(not bool(timer.get("running")), "H14 no Enrage countdown once it is hurt")
	EventBus.boss_summon_requested.emit([&"grunt"] as Array[StringName], [Vector3(10, 0, 0)] as Array[Vector3])
	assert_true(_summons().size() == 1, "H14 its summons come out")
	var victories := _victories
	var _cleared_33 := [false]
	EventBus.wave_cleared.connect(func(w: int) -> void: _cleared_33[0] = _cleared_33[0] or w == 33)
	await _kill_necromancer(boss)
	assert_true(_cleared_33[0] and _victories == victories, "H14 its death clears the wave, not another victory")
	var left := _summons().size()
	EventBus.boss_summon_requested.emit([&"grunt"] as Array[StringName], [Vector3(10, 0, 0)] as Array[Vector3])
	assert_true(_summons().size() == left, "H14 nothing is summoned once it fell")
	await _teardown()
#endregion


#region Helpers
func _setup(hidden := true) -> void:
	_rs = QuietRunState.new()
	_rs.wave_index = GameConfig.victory_wave
	_rs.waves_cleared = GameConfig.victory_wave - 1
	add_child(_rs)
	_gold = GoldManager.new()
	add_child(_gold)
	_fortress = FortressStub.new()
	add_child(_fortress)
	_wm = WaveManager.new()
	if not hidden:
		_wm.hidden_boss_id = &""
	add_child(_wm)
	_wm.set_physics_process(false)
	await get_tree().process_frame


func _teardown() -> void:
	_end_intro()
	for i in 3:
		await get_tree().physics_frame
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.free()
	for node in get_tree().get_nodes_in_group(&"necro_phantom") + get_tree().get_nodes_in_group(&"necro_projectile"):
		node.free()
	_wm.free()
	_gold.free()
	_fortress.free()
	_rs.free()
	await get_tree().process_frame


## The last wave's boss is down and its last unit dies: the wave clears.
func _clear_last_wave() -> void:
	_wm.wave_state = Enums.WaveState.BOSS_COMBAT
	_wm.spawn_queue.clear()
	_wm._spawn_waves.clear()
	_wm.enemies_alive = 1
	EventBus.enemy_died.emit(&"grunt", GameConfig.victory_wave, 0, 0.0, 0, Vector3.ZERO, &"HERO", true, false)
	await get_tree().process_frame


func _to_hidden_fight() -> void:
	await _clear_last_wave()
	EventBus.hidden_victory_closed.emit()
	_wm._physics_process(_wm.hidden_glitch_time + 0.1)
	_end_intro()
	await get_tree().process_frame


func _end_intro() -> void:
	TimeManager.tick_boss_intro(GameConfig.boss_intro_duration + 0.1)


func _kill_necromancer(boss: Necromancer) -> void:
	boss.spawn_grace = false
	boss.stage = 2
	boss.revive_step = Necromancer.ReviveStep.NONE
	boss._on_died()
	await get_tree().process_frame
	await get_tree().process_frame


func _necromancers() -> Array:
	return get_tree().get_nodes_in_group(&"boss").filter(func(b): return b is Necromancer and not b.is_dead)


func _summons() -> Array:
	return get_tree().get_nodes_in_group(&"necro_summon")
#endregion
