extends Node

## The boss wave: it opens like a normal wave, the boss comes out behind the intro with its first group, small
## groups follow under a cap for as long as the boss lives, a kill may bring one of them out beside it, and what
## is left vanishes with the boss. Spawns are driven by hand.

const BossWaves := preload("res://tests/boss_waves.gd")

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
	await test_boss_comes_with_first_group()
	test_boss_wave_comes_in_small_groups()
	test_escorts_of_every_boss_wave()
	await test_escort_cap()
	await test_kill_calls_a_unit_to_the_boss()
	await test_call_keeps_the_pause_between_groups()
	await test_no_call_without_the_boss()
	await test_intro_cannot_be_skipped()
	await test_intro_restores_speed()
	await test_no_next_wave_while_boss_lives()
	await test_no_clear_while_boss_pending()
	await test_boss_takes_its_wave_along()
	await test_unborn_unit_goes_with_the_boss()
	await test_quick_kill_costs_little_xp()
	await test_boss_wave_over_live_wave()
	for wave in [5, 10, 15, 18]:
		await test_boss_damage_scaled(wave)
	for wave in [5, 10, 15, 18]:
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
	BossWaves.fix(_wm)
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


## Units of the boss wave that must be out before the boss, for a queue holding only that wave: its first group.
func _escorts_needed() -> int:
	return _wm._group_size_at(0)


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
				enemy.health.take_damage(DamageInfo.true_damage(999999))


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


func test_boss_comes_with_first_group() -> void:
	print("\n[CASE] test_boss_comes_with_first_group")
	await _setup()
	EventBus.next_wave_requested.emit()
	var total: int = _wm.spawn_queue.size()
	var needed := _escorts_needed()
	assert_true(needed == GameConfig.boss_group_size and _wm.total_wave_enemies == total + 1, "The waiting boss counts in the wave total")
	_spawn(needed - 1)
	assert_true(_boss() == null and _wm.wave_state == Enums.WaveState.COMBAT, "No boss one unit of the group short")
	_spawn(1)
	var boss := _boss()
	assert_true(boss != null and boss.is_in_group(&"boss"), "The boss comes with the first group")
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO and TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO), "Behind the frozen intro")
	assert_true(_boss_events == [["intro", _wm.get_boss_id(5), 5], ["spawned"]], "The intro is announced before the boss spawns")
	assert_true(_wm.spawn_queue.size() == total - needed and _wm.total_wave_enemies == total + 1, "The other groups stay queued, the total unchanged")
	await _teardown()


## Every boss wave, scripted or drawn: more units than a handful, in small groups further apart than a normal wave's.
func test_boss_wave_comes_in_small_groups() -> void:
	print("\n[CASE] test_boss_wave_comes_in_small_groups")
	var wm := WaveManager.new()
	BossWaves.fix(wm)
	for wave in [5, 10, 15, 18, 23, 33, 38]:
		var units := wm.generate_wave_composition(wave, 7)
		assert_true(units.size() > GameConfig.boss_escort_max_alive and units.size() <= GameConfig.boss_escort_count,
			"Wave %d sends %d units with its boss, at most %d" % [wave, units.size(), GameConfig.boss_escort_count])
		var sizes := {}
		var pauses_ok := true
		var kinds := {}
		for i in units.size():
			sizes[units[i].group_index] = int(sizes.get(units[i].group_index, 0)) + 1
			kinds[units[i].id] = true
			if i > 0 and units[i].group_index != units[i - 1].group_index:
				pauses_ok = pauses_ok and is_equal_approx(units[i].delay, GameConfig.boss_group_interval)
		assert_true(sizes.values().max() <= GameConfig.boss_group_size and pauses_ok,
			"Wave %d: groups of %d at most, %.0f s apart" % [wave, GameConfig.boss_group_size, GameConfig.boss_group_interval])
		assert_true(kinds.size() < GameConfig.wave_max_enemy_types, "Wave %d: the boss counts as one of the wave's types" % wave)
	var longest := 0.0
	for wave in range(3, GameConfig.victory_wave):
		if not wm.is_boss_wave(wave):
			for unit in wm.generate_wave_composition(wave, 7):
				longest = maxf(longest, unit.delay)
	assert_true(longest <= GameConfig.boss_group_interval, "No normal wave waits longer between two groups (%.1f s)" % longest)
	wm.free()


## A boss may come on any wave from 3 on. It keeps as many units as the wave has without it, up to
## boss_escort_count, in the wave's mix, with few of the ones that walk past the commander.
func test_escorts_of_every_boss_wave() -> void:
	print("\n[CASE] test_escorts_of_every_boss_wave")
	var wm := WaveManager.new()
	for wave in range(GameConfig.mid_boss_first_wave, GameConfig.victory_wave + 1):
		wm.fixed_bosses = {1: &"gatebreaker"}
		var plain := wm.generate_wave_composition(wave, 7)
		wm.fixed_bosses = {wave: &"gatebreaker"}
		var escorts := wm.generate_wave_composition(wave, 7)
		assert_true(escorts.size() == mini(plain.size(), GameConfig.boss_escort_count),
			"Wave %d: %d units beside the boss, %d without one" % [wave, escorts.size(), plain.size()])
		var counts := {}
		for unit in escorts:
			counts[unit.id] = int(counts.get(unit.id, 0)) + 1
		assert_true(counts.keys().all(func(id: StringName) -> bool:
			return not wm.get_enemy_data(id).ignores_hero or counts[id] <= GameConfig.boss_escort_ignore_max),
			"Wave %d: at most %d of each unit that walks past the commander" % [wave, GameConfig.boss_escort_ignore_max])
		var early := escorts.filter(func(unit: Dictionary) -> bool:
			return unit.group_index < GameConfig.boss_ignore_from_group and wm.get_enemy_data(unit.id).ignores_hero)
		assert_true(early.is_empty(), "Wave %d: none of them in the first groups" % wave)
		var last := escorts.filter(func(unit: Dictionary) -> bool: return unit.group_index == escorts.back().group_index)
		assert_true(last.size() >= 2, "Wave %d: the last group is no single unit" % wave)
	wm.free()


## Runs the spawner itself for some game seconds, a tenth at a time.
func _run_spawner(seconds: float) -> int:
	var most := 0
	for i in roundi(seconds * 10.0):
		_wm._physics_process(0.1)
		most = maxi(most, _wm._alive_of_wave(5) - (1 if is_instance_valid(_boss()) else 0))
	return most


func test_escort_cap() -> void:
	print("\n[CASE] test_escort_cap")
	await _setup()
	EventBus.next_wave_requested.emit()
	_run_spawner(2.0)
	_end_intro()
	var most := _run_spawner(120.0)
	assert_true(_boss() != null and most <= GameConfig.boss_escort_max_alive and most > GameConfig.boss_escort_max_alive - GameConfig.boss_group_size,
		"Nobody killed: %d units at most beside the boss" % most)
	assert_true(not _wm.spawn_queue.is_empty(), "The rest waits")
	_kill(_escorts())
	_run_spawner(0.7)
	assert_true(_wm._alive_of_wave(5) - 1 == GameConfig.boss_group_size, "A whole group comes as soon as it fits")
	await _teardown()


func test_kill_calls_a_unit_to_the_boss() -> void:
	print("\n[CASE] test_kill_calls_a_unit_to_the_boss")
	await _setup()
	var chance := GameConfig.boss_call_chance
	GameConfig.boss_call_chance = 1.0
	var floor_mesh := _lay_navmesh()
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed())
	_end_intro()
	for i in 6:
		await get_tree().physics_frame
	var queued := _wm.spawn_queue.size()
	var total := _wm.total_wave_enemies
	var seen := _spawned.size()
	_kill([_escorts()[0]])
	assert_true(_spawned.size() == seen, "Not in the middle of the hit")
	_wm._tick_boss_call(0.01)
	var called: Enemy = _spawned.back()
	var away := called.global_position.distance_to(_boss().global_position)
	assert_true(_spawned.size() == seen + 1 and _wm.spawn_queue.size() == queued - 1 and _wm.total_wave_enemies == total,
		"The next queued unit comes, not an extra one")
	assert_true(absf(away - GameConfig.boss_call_distance) <= WaveManager.BOSS_CALL_SLACK, "Beside the boss (%.1f m)" % away)
	assert_true(called.can_be_targeted() and called.lane_path == _boss().lane_path and called.current_state == Enums.EnemyState.ADVANCE, "It fights at once")
	assert_true(called.reward_scale == _wm.get_reward_scale(5), "It pays its own share")
	_kill([_escorts()[1]])
	_wm._tick_boss_call(GameConfig.boss_call_cooldown - 0.5)
	assert_true(_spawned.size() == seen + 1, "Not again before the cooldown")
	_wm._tick_boss_call(0.6)
	_kill([called])
	_wm._tick_boss_call(0.01)
	assert_true(_spawned.size() == seen + 2, "Again after it")
	GameConfig.boss_call_chance = chance
	await _teardown()
	floor_mesh.free()


## Calling the last unit of a group that is still coming out does not bring the next group at its heels.
func test_call_keeps_the_pause_between_groups() -> void:
	print("\n[CASE] test_call_keeps_the_pause_between_groups")
	await _setup()
	EventBus.next_wave_requested.emit()
	_run_spawner(2.0)
	_end_intro()
	for i in 200:
		if not _wm._spawn_group_starts[0] and _wm._spawn_group_starts[1]:
			break
		_wm._physics_process(0.1)
	assert_true(not _wm._spawn_group_starts[0] and _wm._spawn_group_starts[1], "One unit of the group is left in the queue")
	_wm.take_queued_units(5, [0])
	assert_true(is_equal_approx(_wm._next_spawn_delay, GameConfig.boss_group_interval),
			"It is called away: the next group still waits %.1f s" % _wm._next_spawn_delay)
	await _teardown()


func test_no_call_without_the_boss() -> void:
	print("\n[CASE] test_no_call_without_the_boss")
	await _setup()
	var chance := GameConfig.boss_call_chance
	GameConfig.boss_call_chance = 1.0
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed())
	_end_intro()
	(_boss() as BossEnemy).set_away_in_hazard(true)
	_kill([_escorts()[0]])
	assert_true(not _wm._boss_call_due, "Not while the boss is away in the Hazard room")
	(_boss() as BossEnemy).set_away_in_hazard(false)
	_escorts()[1].cull(&"STUCK")
	assert_true(not _wm._boss_call_due, "A removed unit is no kill")
	GameConfig.boss_call_chance = chance
	await _teardown()


func _lay_navmesh() -> NavigationRegion3D:
	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([Vector3(-60, 0, -60), Vector3(60, 0, -60), Vector3(60, 0, 60), Vector3(-60, 0, 60)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = mesh
	add_child(region)
	return region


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
	if wave <= GameConfig.armorless_boss_last_wave:
		assert_true(boss.armorless and boss.max_armor_hp == 0 and boss.current_phase == Enums.BossPhase.EXPOSED,
			"Wave %d boss has no armour phase" % wave)
		assert_true(boss.max_core_hp == plain_core + plain_armor,
			"Wave %d core health takes the armour's health as it is (%d)" % [wave, boss.max_core_hp])
		for type: int in Enums.DamageType.values():
			var want := 1.0 - data.resist_reduction if data.resists(type) else 1.0
			assert_true(is_equal_approx(boss.get_resist(type), want),
				"Wave %d boss: %s at the after-armour resist %.2f" % [wave, Enums.damage_type_key(type), want])
		boss.spawn_grace = false
		var before := boss.current_core_hp
		var shot := DamageInfo.new(10)
		shot.typeless = true
		boss.take_damage(shot)
		assert_true(before - boss.current_core_hp == 10, "Wave %d boss takes a full tower hit" % wave)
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
	_wm._clear_spawn_queue()
	_wm._finish_wave_clear()
	assert_true(_cleared.is_empty() and _wm.wave_state == Enums.WaveState.COMBAT, "The waiting boss counts as a unit of its wave")
	await _teardown()


func test_boss_takes_its_wave_along() -> void:
	print("\n[CASE] test_boss_takes_its_wave_along")
	await _setup()
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed())
	_end_intro()
	_spawn(2)
	_preps.clear()
	var left := _escorts()
	var gold := _gold.gold
	_kill([_boss()])
	assert_true(_wm.spawn_queue.is_empty() and left.all(func(e): return e.is_dead and not e.is_in_group(&"enemy")), "Nothing more comes and nobody fights on")
	assert_true(left.all(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion()), "Their bodies are still seen going")
	await get_tree().process_frame
	assert_true(_cleared == [5] and _preps == [[5, GameConfig.post_boss_prep]], "The post-boss PREP comes at once")
	assert_true(_gold.gold - gold == _wm._boss_gold_amount(5), "Only the boss paid")
	await get_tree().create_timer(UnitVanish.SECONDS + UnitVanish.SPREAD + 0.1).timeout
	assert_true(left.all(func(e): return not is_instance_valid(e)), "Then they are gone")
	_wm._tick_clock(GameConfig.post_boss_prep)
	assert_true(_started == [5, 6], "Wave 6 when it ends")
	await _teardown()


## A unit that split in the very hit that killed the boss is not in the tree yet; it goes all the same.
func test_unborn_unit_goes_with_the_boss() -> void:
	print("\n[CASE] test_unborn_unit_goes_with_the_boss")
	await _setup()
	EventBus.next_wave_requested.emit()
	_spawn(_escorts_needed())
	_end_intro()
	var child := (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate() as Enemy
	child.position = Vector3(3.0, 0.0, 4.0)
	child.spawn_wave = 5
	_wm.register_wave_unit(child)
	var places: Array[Vector3] = []
	var on_died := func(_id: StringName, _wave: int, _g: int, _x: float, _m: int, at: Vector3, _k: StringName, _c: bool, _h: bool) -> void: places.append(at)
	EventBus.enemy_died.connect(on_died)
	_kill([_boss()])
	EventBus.enemy_died.disconnect(on_died)
	assert_true(child.is_dead and places.has(Vector3(3.0, 0.0, 4.0)), "It counts as gone, where it would have stood")
	await get_tree().process_frame
	assert_true(_cleared == [5] and not is_instance_valid(child), "The wave clears and nothing is left of it")
	await _teardown()


## The boss pays boss_xp_share of the XP of its wave: put down at once, only the share of its escorts is lost.
func test_quick_kill_costs_little_xp() -> void:
	print("\n[CASE] test_quick_kill_costs_little_xp")
	var paid: Array[float] = []
	for quick in [true, false]:
		await _setup()
		var gained := [0.0]
		var on_xp := func(amount: float, _by: bool) -> void: gained[0] += amount
		EventBus.xp_gained.connect(on_xp)
		EventBus.next_wave_requested.emit()
		_spawn(_escorts_needed())
		_end_intro()
		if not quick:
			_spawn_all()
			for escort: Enemy in _escorts():
				escort.hit_by_commander = true
			_kill(_escorts())
		(_boss() as BossEnemy).hit_by_commander = true
		_kill([_boss()])
		EventBus.xp_gained.disconnect(on_xp)
		paid.append(gained[0])
		await _teardown()
	assert_true(absf(paid[0] / paid[1] - GameConfig.boss_xp_share) < 0.02,
			"%.1f XP at once, %.1f after everybody else: the boss pays %.0f%% of it" % [paid[0], paid[1], 100.0 * GameConfig.boss_xp_share])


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
	# The second unit of wave 4 comes out first.
	_spawn(1)
	var older: Array = _spawned.duplicate()
	assert_true(_wm._has_room_for_next(), "Units of wave 4 take no room from the boss wave")
	_spawn(GameConfig.boss_group_size - 1)
	assert_true(_boss() == null, "Units of wave 4 do not count towards the boss")
	_kill(older)
	await get_tree().process_frame
	assert_true(_cleared == [4] and _preps.is_empty() and _wm.wave_state == Enums.WaveState.COMBAT, "Wave 4 clears without a PREP")
	_spawn(1)
	assert_true(_boss() != null and _wm.wave_state == Enums.WaveState.BOSS_INTRO, "The boss comes with the first group of wave 5")
	_end_intro()
	await _teardown()
