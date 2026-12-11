extends Node

## The boss wave: it opens like a normal wave, its few escorts all come out at once and the boss
## comes out behind the intro with the last of them, and it holds the next wave back until the map
## is clean. Spawns are driven by
## hand.

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")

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
	func end_run(_end_type: StringName = &"DEFEAT") -> void:
		pass

var passes: int = 0
var fails: int = 0

var _started: Array[int] = []
var _cleared: Array[int] = []
var _preps: Array = []
var _boss_events: Array = []
var _spawned: Array[Enemy] = []

var _rs: RunState
var _gold: GoldManager
var _wm: WaveManager


func _ready() -> void:
	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	_connect_log()
	# These cases drive the per-wave clock and the next wave button; the 5-minute cycle has its own
	# runner (test_wave_cycle_runner).
	var cycle_was := GameConfig.wave_cycle_enabled
	GameConfig.wave_cycle_enabled = false

	await test_boss_wave_opens_without_boss()
	await test_boss_comes_with_last_escort()
	test_boss_wave_escorts_spawn_together()
	await test_intro_cannot_be_skipped()
	await test_intro_restores_speed()
	await test_no_next_wave_while_boss_lives()
	await test_no_clear_while_boss_pending()
	await test_post_boss_prep_needs_clean_map()
	await test_boss_wave_over_live_wave()
	for wave in [5, 10, 15, 20]:
		await test_boss_damage_scaled(wave)
	for wave in [5, 10, 15, 20]:
		await test_armorless_waves(wave)

	GameConfig.wave_cycle_enabled = cycle_was
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _connect_log() -> void:
	EventBus.wave_started.connect(func(w: int, _boss: bool): _started.append(w))
	EventBus.wave_cleared.connect(func(w: int): _cleared.append(w))
	EventBus.prep_started.connect(func(w: int, _gain: int, left: float): _preps.append([w, left]))
	EventBus.boss_intro_started.connect(func(id: StringName, w: int): _boss_events.append(["intro", id, w]))
	EventBus.boss_spawned.connect(func(): _boss_events.append(["spawned"]))
	EventBus.enemy_spawned.connect(func(e: Node):
		if e is Enemy:
			_spawned.append(e))


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _setup(wave: int = 5) -> void:
	_started.clear()
	_cleared.clear()
	_preps.clear()
	_boss_events.clear()
	_spawned.clear()
	_rs = QuietRunState.new()
	_rs.wave_index = wave
	_rs.waves_cleared = wave - 1
	add_child(_rs)
	_gold = GoldManager.new()
	add_child(_gold)
	_wm = WaveManager.new()
	add_child(_wm)
	# Only the cases move the clock and the spawns.
	_wm.set_physics_process(false)
	await get_tree().process_frame


func _teardown() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.free()
	_wm.free()
	_gold.free()
	_rs.free()
	await get_tree().process_frame


func _spawn(count: int) -> void:
	for i in range(count):
		_wm._spawn_enemy_at(Vector3(14.0 + _spawned.size() * 1.5, 0.0, 0.0))


func _spawn_all() -> void:
	_spawn(_wm.spawn_queue.size())


## Units of the boss wave that must be out before the boss, for a queue holding only that wave: all of them.
func _escorts_needed() -> int:
	return _wm.spawn_queue.size()


func _boss() -> Enemy:
	for enemy in _spawned:
		if is_instance_valid(enemy) and enemy.is_boss():
			return enemy
	return null


func _escorts() -> Array:
	return _spawned.filter(func(e): return is_instance_valid(e) and not e.is_boss())


func _end_intro() -> void:
	TimeManager.tick_boss_intro(GameConfig.boss_intro_duration + 0.1)


func _kill(units: Array) -> void:
	for enemy in units:
		if is_instance_valid(enemy) and not enemy.is_dead:
			enemy.spawn_grace = false
			if enemy.is_boss():
				enemy._on_died()
			else:
				enemy.health.take_damage(DamageInfo.new(999999, Enums.DamageType.TRUE))


func test_boss_wave_opens_without_boss() -> void:
	print("\n[CASE] test_boss_wave_opens_without_boss")
	await _setup()
	var queued: Array[int] = []
	var on_count := func(_alive: int, count: int, _total: int) -> void: queued.append(count)
	EventBus.enemy_count_changed.connect(on_count)
	EventBus.next_wave_requested.emit()
	EventBus.enemy_count_changed.disconnect(on_count)
	assert_true(not queued.is_empty() and queued.back() == _wm.spawn_queue.size() + 1, "The waiting boss is reported as queued")
	assert_true(_wm.wave_state == Enums.WaveState.COMBAT and _started == [5], "Wave 5 starts once, in COMBAT")
	assert_true(_boss() == null and _boss_events.is_empty(), "No boss and no intro yet")
	assert_true(not _wm._next_wave_available and _wm._clock == WaveManager.Clock.NONE, "No button and no wave clock")
	await _teardown()


func test_boss_comes_with_last_escort() -> void:
	print("\n[CASE] test_boss_comes_with_last_escort")
	await _setup()
	EventBus.next_wave_requested.emit()
	var total: int = _wm.spawn_queue.size()
	var needed := _escorts_needed()
	assert_true(total >= 2 and _wm.total_wave_enemies == total + 1, "The waiting boss counts in the wave total")
	_spawn(needed - 1)
	assert_true(_boss() == null and _wm.wave_state == Enums.WaveState.COMBAT, "No boss one escort short")
	_spawn(1)
	var boss := _boss()
	assert_true(boss != null and boss.is_in_group(&"boss"), "The boss comes with the last escort")
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO and TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO), "Behind the frozen intro")
	assert_true(_boss_events == [["intro", _wm.get_boss_id(5), 5], ["spawned"]], "The intro is announced before the boss spawns")
	assert_true(_wm.spawn_queue.is_empty() and _wm.total_wave_enemies == total + 1, "No escort is left queued, the total unchanged")
	await _teardown()


## Every boss wave, scripted or drawn: at most boss_escort_count escorts, none waiting on a delay.
func test_boss_wave_escorts_spawn_together() -> void:
	print("\n[CASE] test_boss_wave_escorts_spawn_together")
	var wm := WaveManager.new()
	for wave in [5, 10, 15, 20, 25, 30, 35, 50]:
		var units := wm.generate_wave_composition(wave, 7)
		var delays_zero := units.all(func(u: Dictionary) -> bool: return is_zero_approx(float(u.delay)))
		assert_true(not units.is_empty() and units.size() <= GameConfig.boss_escort_count,
			"Wave %d sends %d escorts, at most %d" % [wave, units.size(), GameConfig.boss_escort_count])
		assert_true(delays_zero, "Wave %d escorts all spawn with no delay" % wave)
	var normal := wm.generate_wave_composition(4, 7)
	assert_true(normal.size() > GameConfig.boss_escort_count, "A normal wave keeps its full schedule")
	wm.free()


## The boss's hits take the wave dmg_mult times GameConfig.boss_dmg_scale, so its strongest hit drops.
func test_boss_damage_scaled(wave: int) -> void:
	print("
[CASE] test_boss_damage_scaled wave %d" % wave)
	await _setup(wave)
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed())
	var boss := _boss() as BossEnemy
	assert_true(boss != null, "Wave %d boss is out" % wave)
	if boss == null:
		await _teardown()
		return
	var wave_mult: float = _wm.get_wave_mults(wave).y
	var scale: float = _wm.boss_dmg_scale(wave)
	assert_true(scale < 1.0, "Wave %d boss has a damage factor under 1" % wave)
	assert_true(is_equal_approx(boss.wave_dmg_mult, wave_mult * scale), "Wave %d boss damage is the wave factor times the boss factor" % wave)
	var fields: Array[StringName] = [&"stomp_damage", &"normal_attack_damage", &"combo_slash_damage", &"combo_stab_damage"]
	if boss.data is CentipedeBossData:
		fields = [&"la_damage", &"la3_damage", &"combo_hit_damage", &"combo_finisher_damage", &"roll_damage", &"charge_roll_damage"]
	var strongest := 0
	for field in fields:
		strongest = maxi(strongest, int(boss.data.get(field)))
	var hit := boss._scale_attack_damage(strongest)
	assert_true(hit == roundi(strongest * wave_mult * scale) and hit < roundi(strongest * wave_mult),
		"Wave %d strongest hit %d is below the unscaled %d" % [wave, hit, roundi(strongest * wave_mult)])
	await _teardown()


func test_armorless_waves(wave: int) -> void:
	print("
[CASE] test_armorless_waves wave %d" % wave)
	await _setup(wave)
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed())
	var boss := _boss() as BossEnemy
	assert_true(boss != null, "Wave %d boss is out" % wave)
	if boss == null:
		await _teardown()
		return
	var data := boss.data as BossData
	var plain_core: int = data.get_scaled_core_hp(boss.wave_hp_mult)
	var plain_armor: int = data.get_scaled_armor_hp(boss.wave_hp_mult)
	if GameConfig.armorless_boss_waves.has(wave):
		var sword_resist: float = float(data.resist_table_phase1[Enums.DamageType.SLASH])
		assert_true(boss.armorless and boss.max_armor_hp == 0 and boss.current_phase == Enums.BossPhase.EXPOSED,
			"Wave %d boss has no armour phase" % wave)
		assert_true(boss.max_core_hp == plain_core + ceili(plain_armor / sword_resist) and boss.max_core_hp > plain_core + plain_armor,
			"Wave %d core health takes the armour's health with its sword resist (%d)" % [wave, boss.max_core_hp])
		assert_true(boss.get_resist(Enums.DamageType.PIERCE) == 1.0 and boss.get_resist(Enums.DamageType.SLASH) == 1.0
				and boss.get_skill_resist(Enums.DamageType.MAGIC) == 1.0, "Wave %d boss resists nothing" % wave)
		boss.spawn_grace = false
		var before := boss.current_core_hp
		boss.take_damage(DamageInfo.new(10, Enums.DamageType.PIERCE))
		assert_true(before - boss.current_core_hp == 10, "Wave %d boss takes a full pierce hit" % wave)
	else:
		assert_true(not boss.armorless and boss.max_armor_hp == plain_armor and boss.current_phase == Enums.BossPhase.ARMORED,
			"Wave %d boss keeps its armour phase" % wave)
	await _teardown()


func test_intro_cannot_be_skipped() -> void:
	print("\n[CASE] test_intro_cannot_be_skipped")
	await _setup()
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed())
	EventBus.next_wave_requested.emit()
	var accept_event := InputEventAction.new()
	accept_event.action = &"ui_accept"
	accept_event.pressed = true
	get_viewport().push_input(accept_event)
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO and _started == [5], "Neither input moves the intro on")
	TimeManager.tick_boss_intro(1.9)
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO, "Still in the intro before 2 s")
	TimeManager.request_pause(TimeManager.REASON_USER)
	_end_intro()
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO, "A user pause holds the intro")
	TimeManager.release_pause(TimeManager.REASON_USER)
	_end_intro()
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_COMBAT and _started == [5], "Then the boss fight, without a second wave_started")
	await _teardown()


func test_intro_restores_speed() -> void:
	print("\n[CASE] test_intro_restores_speed")
	await _setup()
	EventBus.next_wave_requested.emit()
	TimeManager.set_time_scale(3)
	assert_true(TimeManager.get_time_scale() == 3, "x3 before the boss")
	_spawn(_escorts_needed())
	assert_true(TimeManager.get_time_scale() == 1, "x1 in the intro")
	_end_intro()
	assert_true(TimeManager.get_time_scale() == 3, "x3 again after it")
	TimeManager.set_time_scale(1)
	await _teardown()


func test_no_next_wave_while_boss_lives() -> void:
	print("\n[CASE] test_no_next_wave_while_boss_lives")
	await _setup()
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed())
	_end_intro()
	_spawn_all()
	_kill(_escorts())
	await get_tree().process_frame
	_wm._tick_clock(1000.0)
	EventBus.next_wave_requested.emit()
	assert_true(_started == [5] and _wm.wave_state == Enums.WaveState.BOSS_COMBAT and not _wm._next_wave_available,
		"No wave 6 while the boss lives")
	await _teardown()


func test_no_clear_while_boss_pending() -> void:
	print("\n[CASE] test_no_clear_while_boss_pending")
	await _setup()
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed() - 1)
	_kill(_escorts())
	await get_tree().process_frame
	assert_true(not _wm.spawn_queue.is_empty() and _boss() == null, "Units queued, boss waiting")
	assert_true(_cleared.is_empty() and _preps.size() == 1 and _wm.wave_state == Enums.WaveState.COMBAT,
		"No clear and no PREP beyond the opening one")
	# Even with the queue gone, the waiting boss alone holds the wave.
	_wm.spawn_queue.clear()
	_wm._spawn_waves.clear()
	_wm._finish_wave_clear()
	assert_true(_cleared.is_empty() and _wm.wave_state == Enums.WaveState.COMBAT, "The waiting boss counts as a unit of its wave")
	await _teardown()


func test_post_boss_prep_needs_clean_map() -> void:
	print("\n[CASE] test_post_boss_prep_needs_clean_map")
	await _setup()
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed())
	_end_intro()
	_preps.clear()
	_kill([_boss()])
	await get_tree().process_frame
	assert_true(_preps.is_empty() and _wm.wave_state == Enums.WaveState.BOSS_COMBAT and not _wm._next_wave_available,
		"No PREP and no button while escorts are left")
	_spawn_all()
	_kill(_escorts())
	await get_tree().process_frame
	assert_true(_cleared == [5] and _preps == [[5, GameConfig.post_boss_prep]], "Post-boss PREP once the map is clean")
	_wm._tick_clock(GameConfig.post_boss_prep)
	assert_true(_started == [5, 6], "Wave 6 when it ends")
	await _teardown()


func test_boss_wave_over_live_wave() -> void:
	print("\n[CASE] test_boss_wave_over_live_wave")
	await _setup(4)
	_wm.spawn_queue.clear()
	_wm.spawn_queue.append(GRUNT_SCENE)
	_wm.spawn_queue.append(GRUNT_SCENE)
	EventBus.next_wave_requested.emit()
	# One unit of wave 4 is alive and one still queued when wave 5 is called.
	_spawn(1)
	_wm._tick_clock(GameConfig.next_wave_min_age)
	_preps.clear()
	EventBus.next_wave_requested.emit()
	var own: int = _wm._spawn_waves.count(5)
	# The second unit of wave 4 comes out first.
	_spawn(1)
	var older: Array = _spawned.duplicate()
	_spawn(own - 1)
	assert_true(_boss() == null, "Units of wave 4 do not count towards the boss")
	_kill(older)
	await get_tree().process_frame
	assert_true(_cleared == [4] and _preps.is_empty() and _wm.wave_state == Enums.WaveState.COMBAT, "Wave 4 clears without a PREP")
	_spawn(1)
	assert_true(_boss() != null and _wm.wave_state == Enums.WaveState.BOSS_INTRO, "The boss comes with the last escort of wave 5")
	_end_intro()
	await _teardown()
