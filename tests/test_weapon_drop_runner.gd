extends Node

## Automated test runner for the boss weapon drop:
## - WeaponDrop picks an unowned weapon, evenly, by its own seed
## - from its second boss on, every boss of a run but the last leaves one sword on the ground, whatever the wave, until
##   the run has them all; in the campaign it is the last boss on waves 6 to 10 and the final one
## - nothing drops on a lost wave, from a Hazard Trial boss or with a full set
## - RunState.grant_weapon sends weapon_gained only when a weapon is added

const FORTRESS_GROUP: StringName = &"fortress"
const SEED_A: int = 12345
const DROP_WAVES: Array[int] = [5, 8, 10, 12, 15]
## A boss on each of them, one more than a run draws, to see the whole set of weapons drop.
const BOSSES: Dictionary[int, StringName] = {5: &"gatebreaker", 8: &"white_bone", 10: &"iron_wall", 12: &"stinger", 15: &"butcher", 18: &"night_blade"}
const ALL_FIVE: Array[StringName] = [&"burn", &"chain_lightning", &"frost", &"rampage", &"swift"]

var passes: int = 0
var fails: int = 0

# Listener logs, cleared by _reset_logs() at the start of every case.
var _gained: Array[StringName] = []
var _equipped: Array[StringName] = []
var _deltas: Array[int] = []
var _order: Array[String] = []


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


## Stands in for a destroyed Fortress: the wave manager only reads its health.
class FakeFortress extends Node:
	var health: HealthComponent


func _ready() -> void:
	print("\n=======================================================")
	print("            AUTOMATED WEAPON DROP TEST                 ")
	print("=======================================================")

	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()

	EventBus.weapon_gained.connect(_on_gained)
	EventBus.weapon_equipped.connect(_on_equipped)
	EventBus.sword_dropped.connect(_on_dropped)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.gold_delta.connect(_on_delta)

	test_pool_matches_weapon_files()
	test_pick_from_unowned_only()
	test_pick_full_set_returns_empty()
	test_pick_ignores_pool_order()
	test_pick_ignores_bad_pool_entries()
	test_pick_matches_hash_seed()
	test_pick_uniform()
	test_same_seed_same_order()
	test_other_seed_other_order()

	await test_wave5_drop()
	await test_full_set_by_the_last_boss()
	await test_full_set_no_more_drop()
	await test_last_boss_drop()
	await test_same_seed_same_order_in_run()
	await test_lost_same_frame_no_drop()
	await test_lost_by_signal_no_drop()
	await test_enraged_boss_still_drops()
	test_boss_not_defeated_no_drop()
	await test_two_boss_signals_one_drop()
	await test_late_start_no_compensation()
	await test_no_run_state_no_drop()
	await test_drop_before_wave_cleared()
	test_rule_by_mode()
	await test_one_from_every_boss()
	test_a_sword_in_every_run()
	await test_swords_of_the_campaign()
	await test_lessons_drop_nothing()

	await test_hazard_boss_gives_no_drop()
	await test_hazard_boss_then_real_boss_drops()

	test_grant_sends_signal_once()
	test_grant_owned_or_empty_no_signal()
	test_grant_does_not_equip()

	EventBus.weapon_gained.disconnect(_on_gained)
	EventBus.weapon_equipped.disconnect(_on_equipped)
	EventBus.sword_dropped.disconnect(_on_dropped)
	EventBus.wave_cleared.disconnect(_on_wave_cleared)
	EventBus.state_changed.disconnect(_on_state_changed.unbind(1))
	EventBus.gold_delta.disconnect(_on_delta)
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


func _on_gained(id: StringName) -> void:
	_gained.append(id)
	_order.append("weapon_gained")


func _on_dropped(_id: StringName) -> void:
	_order.append("sword_dropped")


func _on_equipped(id: StringName) -> void:
	_equipped.append(id)


func _on_wave_cleared(_wave_index: int) -> void:
	_order.append("wave_cleared")


func _on_state_changed(state: StringName) -> void:
	_order.append(String(state))


func _on_delta(delta: int) -> void:
	_deltas.append(delta)


func _reset_logs() -> void:
	_gained.clear()
	_equipped.clear()
	_deltas.clear()
	_order.clear()


func _new_run(run_seed: int) -> RunState:
	var rs := RunState.new()
	add_child(rs)
	rs.run_seed = run_seed
	rs.owned_weapons.clear()
	rs.owned_weapons.append(RunState.BASE_WEAPON)
	rs.equipped_weapon = RunState.BASE_WEAPON
	rs.start_wave = 1
	rs.waves_cleared = 0
	# The first boss leaves a sword already, for the cases that are not about which boss does.
	rs.mode = rs.mode.duplicate()
	rs.mode.sure_boss_sword = false
	rs.mode.first_sword_boss = 1
	return rs


## The commander pulls every sword out of the ground.
func _take_swords() -> void:
	var rs := get_tree().get_first_node_in_group(&"run_state") as RunState
	if rs != null:
		for id: StringName in rs.dropped_weapons.duplicate():
			rs.take_dropped_weapon(id)


## current_wave is set after add_child: with a RunState in the tree it writes to the run.
func _new_wave_manager(wave: int) -> WaveManager:
	var wm := WaveManager.new()
	wm.fixed_bosses = BOSSES
	wm.enable_victory_screen = false
	add_child(wm)
	wm.current_wave = wave
	return wm


func _clear_boss_wave(wm: WaveManager, wave: int) -> void:
	wm.current_wave = wave
	wm.start_prep()
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	_end_wave(wm)


## Clears the wave the manager stands on, as if its last unit had just died, with its sword pulled out before.
func _end_wave(wm: WaveManager) -> void:
	_take_swords()
	wm.wave_state = Enums.WaveState.BOSS_COMBAT if wm.is_boss_wave() else Enums.WaveState.COMBAT
	wm.waves_cleared = wm.current_wave - 1
	wm.spawn_queue.clear()
	wm._spawn_waves.clear()
	wm._finish_wave_clear()


func _new_fake_fortress(hp: int) -> FakeFortress:
	var fortress := FakeFortress.new()
	fortress.add_to_group(FORTRESS_GROUP)
	fortress.health = HealthComponent.new()
	fortress.add_child(fortress.health)
	add_child(fortress)
	fortress.health.hp = hp
	return fortress


func _owned_with(extra: Array[StringName]) -> Array[StringName]:
	var owned: Array[StringName] = [RunState.BASE_WEAPON]
	owned.append_array(extra)
	return owned


func _sorted_ids(ids: Array[StringName]) -> Array[StringName]:
	var sorted_ids: Array[StringName] = ids.duplicate()
	sorted_ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return sorted_ids


## Drops of the boss waves in a pure run, one pick per boss wave.
func _simulate_drops(run_seed: int) -> Array[StringName]:
	var owned: Array[StringName] = [RunState.BASE_WEAPON]
	var order: Array[StringName] = []
	for wave in DROP_WAVES:
		var id := WeaponDrop.pick(run_seed, wave, owned, GameConfig.boss_drop_weapons)
		order.append(id)
		owned.append(id)
	return order


## Drops of a real run: one RunState and one wave manager through the five boss waves.
func _run_five_boss_waves(run_seed: int) -> Array[StringName]:
	_reset_logs()
	var rs := _new_run(run_seed)
	var wm := _new_wave_manager(5)
	for wave in DROP_WAVES:
		await _clear_boss_wave(wm, wave)
	var order: Array[StringName] = _gained.duplicate()
	wm.free()
	rs.free()
	return order


# --- pick ---

func test_pool_matches_weapon_files() -> void:
	print("\n[CASE] test_pool_matches_weapon_files")
	var pool: Array[StringName] = GameConfig.boss_drop_weapons
	assert_true(pool.size() == 5, "Pool holds five weapons")
	assert_true(not pool.has(RunState.BASE_WEAPON), "Pool does not hold the base sword")
	var all_files := true
	for id in pool:
		var path := "res://data/weapons/%s.tres" % id
		if not ResourceLoader.exists(path) or (load(path) as WeaponData).id != id:
			all_files = false
	assert_true(all_files, "Every pool id has a weapon file with the same id")


func test_pick_from_unowned_only() -> void:
	print("\n[CASE] test_pick_from_unowned_only")
	var owned := _owned_with([&"frost", &"burn"])
	var allowed: Array[StringName] = [&"chain_lightning", &"rampage", &"swift"]
	var ok := true
	for s in 50:
		if not allowed.has(WeaponDrop.pick(s, 5, owned, GameConfig.boss_drop_weapons)):
			ok = false
	assert_true(ok, "Only unowned weapons are picked")


func test_pick_full_set_returns_empty() -> void:
	print("\n[CASE] test_pick_full_set_returns_empty")
	var owned := _owned_with(ALL_FIVE)
	assert_true(WeaponDrop.pick(SEED_A, 25, owned, GameConfig.boss_drop_weapons) == &"", "A full set picks nothing")
	var empty_pool: Array[StringName] = []
	var base_only: Array[StringName] = [RunState.BASE_WEAPON]
	assert_true(WeaponDrop.pick(SEED_A, 5, base_only, empty_pool) == &"", "An empty pool picks nothing")


func test_pick_ignores_pool_order() -> void:
	print("\n[CASE] test_pick_ignores_pool_order")
	var pool: Array[StringName] = GameConfig.boss_drop_weapons.duplicate()
	var reversed_pool: Array[StringName] = pool.duplicate()
	reversed_pool.reverse()
	var owned: Array[StringName] = [RunState.BASE_WEAPON]
	var same := true
	for s in 50:
		if WeaponDrop.pick(s, 5, owned, pool) != WeaponDrop.pick(s, 5, owned, reversed_pool):
			same = false
	assert_true(same, "The pool order does not change the pick")


func test_pick_ignores_bad_pool_entries() -> void:
	print("\n[CASE] test_pick_ignores_bad_pool_entries")
	var pool: Array[StringName] = [&"", &"frost", &"frost"]
	var owned: Array[StringName] = [RunState.BASE_WEAPON]
	var ok := true
	for s in 10:
		if WeaponDrop.pick(s, 5, owned, pool) != &"frost":
			ok = false
	assert_true(ok, "Empty and duplicate pool ids are dropped before the draw")


func test_pick_matches_hash_seed() -> void:
	print("\n[CASE] test_pick_matches_hash_seed")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED_A, "weapon", 5])
	var expected: StringName = ALL_FIVE[rng.randi_range(0, 4)]
	var owned: Array[StringName] = [RunState.BASE_WEAPON]
	assert_true(WeaponDrop.pick(SEED_A, 5, owned, GameConfig.boss_drop_weapons) == expected, "The pick follows the hashed seed over the sorted candidates")


func test_pick_uniform() -> void:
	print("\n[CASE] test_pick_uniform")
	var owned: Array[StringName] = [RunState.BASE_WEAPON]
	var counts: Dictionary = {}
	for s in 1000:
		var id := WeaponDrop.pick(s, 5, owned, GameConfig.boss_drop_weapons)
		counts[id] = int(counts.get(id, 0)) + 1
	var even := counts.size() == 5
	for id in counts:
		var n: int = counts[id]
		if n < 150 or n > 250:
			even = false
	print("  [INFO] counts: %s" % str(counts))
	assert_true(even, "Each weapon is picked about 20 percent of the time")


func test_same_seed_same_order() -> void:
	print("\n[CASE] test_same_seed_same_order")
	var first := _simulate_drops(SEED_A)
	var second := _simulate_drops(SEED_A)
	assert_true(first == second, "The same seed gives the same drop order")
	assert_true(_sorted_ids(first) == ALL_FIVE, "The five drops are the five weapons, none twice")


func test_other_seed_other_order() -> void:
	print("\n[CASE] test_other_seed_other_order")
	var orders: Dictionary = {}
	for s in range(1, 21):
		orders[str(_simulate_drops(s))] = true
	assert_true(orders.size() >= 2, "Different seeds give different orders")


# --- wave clear ---

func test_wave5_drop() -> void:
	print("\n[CASE] test_wave5_drop")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(5)
	wm.start_prep()
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	var base_only: Array[StringName] = [RunState.BASE_WEAPON]
	var expected := WeaponDrop.pick(SEED_A, 5, base_only, GameConfig.boss_drop_weapons)
	# With no commander to pull it out of the ground the run has it at once (test_sword_scene_runner has one).
	assert_true(rs.dropped_weapons.is_empty() and _order.has("sword_dropped"), "The boss leaves a sword")
	_end_wave(wm)
	assert_true(rs.owned_weapons.size() == 2, "The run owns two weapons")
	assert_true(GameConfig.boss_drop_weapons.has(rs.owned_weapons.back()), "The new weapon is from the boss pool")
	assert_true(rs.owned_weapons.back() == expected, "The new weapon is the seeded pick")
	assert_true(rs.equipped_weapon == expected and _equipped == [expected], "The new weapon is in hand at once")
	assert_true(rs.weapon_swap_cd == 0.0, "Taking the boss weapon starts no swap cooldown")
	assert_true(rs.get_durability(expected) == 20, "The new weapon is at full durability")
	assert_true(_gained.size() == 1 and _gained[0] == expected, "weapon_gained is sent once with that id")
	wm.free()
	rs.free()


func test_full_set_by_the_last_boss() -> void:
	print("\n[CASE] test_full_set_by_the_last_boss")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(5)
	for wave in DROP_WAVES:
		await _clear_boss_wave(wm, wave)
	assert_true(rs.owned_weapons.size() == 6, "The run owns all six weapons after the fifth boss")
	assert_true(_sorted_ids(_gained) == ALL_FIVE, "The five drops are all different")
	assert_true(_gained == _simulate_drops(SEED_A), "The drop order matches the seeded order")
	assert_true(_gained.size() == 5, "weapon_gained is sent five times")
	wm.free()
	rs.free()


func test_full_set_no_more_drop() -> void:
	print("\n[CASE] test_full_set_no_more_drop")
	_reset_logs()
	var rs := _new_run(SEED_A)
	rs.owned_weapons.append_array(ALL_FIVE)
	var wm := _new_wave_manager(5)
	await _clear_boss_wave(wm, 15)
	assert_true(_gained.is_empty(), "A full set sends no weapon_gained")
	assert_true(rs.owned_weapons.size() == 6, "A full set stays at six weapons")
	wm.free()
	rs.free()


## Neither the last boss nor the hidden one of the same wave leaves a sword, even with some still to find.
func test_last_boss_drop() -> void:
	print("\n[CASE] test_last_boss_drop")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(GameConfig.victory_wave)
	await _clear_boss_wave(wm, GameConfig.victory_wave)
	assert_true(_gained.is_empty() and rs.dropped_weapons.is_empty(), "The last boss leaves no sword")
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	assert_true(_gained.is_empty() and rs.dropped_weapons.is_empty() and rs.owned_weapons.size() == 1, "Nor does the hidden boss behind it")
	wm.free()
	rs.free()


func test_same_seed_same_order_in_run() -> void:
	print("\n[CASE] test_same_seed_same_order_in_run")
	var first := await _run_five_boss_waves(SEED_A)
	var second := await _run_five_boss_waves(SEED_A)
	assert_true(first.size() == 5 and first == second, "Two runs with the same seed drop in the same order")


func test_lost_same_frame_no_drop() -> void:
	print("\n[CASE] test_lost_same_frame_no_drop")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var fortress := _new_fake_fortress(0)
	var wm := _new_wave_manager(5)
	wm.start_prep()
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	_end_wave(wm)
	assert_true(rs.owned_weapons.size() == 1, "A lost wave adds no weapon")
	assert_true(_gained.is_empty(), "A lost wave sends no weapon_gained")
	assert_true(not _order.has("wave_cleared"), "A lost wave is not cleared")
	wm.free()
	fortress.free()
	rs.free()


func test_lost_by_signal_no_drop() -> void:
	print("\n[CASE] test_lost_by_signal_no_drop")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(5)
	wm.start_prep()
	EventBus.boss_defeated.emit()
	EventBus.fortress_destroyed.emit()
	await get_tree().process_frame
	_end_wave(wm)
	assert_true(rs.owned_weapons.size() == 1, "A run lost by signal adds no weapon")
	assert_true(_gained.is_empty(), "A run lost by signal sends no weapon_gained")
	wm.free()
	rs.free()


func test_enraged_boss_still_drops() -> void:
	print("\n[CASE] test_enraged_boss_still_drops")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(5)
	wm.start_prep()
	EventBus.boss_enraged.emit()
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	_end_wave(wm)
	assert_true(rs.owned_weapons.size() == 2, "A boss killed after Enrage still drops a weapon")
	assert_true(_gained.size() == 1, "weapon_gained names the drop once")
	wm.free()
	rs.free()


func test_boss_not_defeated_no_drop() -> void:
	print("\n[CASE] test_boss_not_defeated_no_drop")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(5)
	wm.start_prep()
	EventBus.boss_enraged.emit()
	_end_wave(wm)
	assert_true(rs.owned_weapons.size() == 1, "A boss that is not defeated drops nothing")
	assert_true(_order.has("wave_cleared"), "The wave is cleared")
	assert_true(_gained.is_empty(), "No weapon_gained without a defeated boss")
	wm.free()
	rs.free()


func test_two_boss_signals_one_drop() -> void:
	print("\n[CASE] test_two_boss_signals_one_drop")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(5)
	wm.start_prep()
	EventBus.boss_defeated.emit()
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	_end_wave(wm)
	assert_true(rs.owned_weapons.size() == 2, "Two boss deaths in one wave give one weapon")
	assert_true(_gained.size() == 1, "weapon_gained is sent once")
	wm.free()
	rs.free()


func test_late_start_no_compensation() -> void:
	print("\n[CASE] test_late_start_no_compensation")
	_reset_logs()
	var rs := _new_run(SEED_A)
	rs.start_wave = 11
	rs.waves_cleared = 10
	var wm := _new_wave_manager(15)
	await _clear_boss_wave(wm, 15)
	var base_only: Array[StringName] = [RunState.BASE_WEAPON]
	var expected := WeaponDrop.pick(SEED_A, 15, base_only, GameConfig.boss_drop_weapons)
	assert_true(rs.owned_weapons.size() == 2, "A late start gets one weapon, no catch-up for the bosses before it")
	assert_true(rs.owned_weapons.back() == expected, "The weapon is the seeded pick of wave 15")
	wm.free()
	rs.free()


func test_no_run_state_no_drop() -> void:
	print("\n[CASE] test_no_run_state_no_drop")
	_reset_logs()
	var wm := _new_wave_manager(5)
	wm.start_prep()
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	_end_wave(wm)
	assert_true(_order.has("wave_cleared"), "The wave is cleared without a RunState")
	assert_true(_gained.is_empty(), "Without a RunState no weapon_gained is sent")
	wm.free()


func test_drop_before_wave_cleared() -> void:
	print("\n[CASE] test_drop_before_wave_cleared")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(5)
	await _clear_boss_wave(wm, 5)
	var dropped_at := _order.find("sword_dropped")
	var cleared_at := _order.find("wave_cleared")
	var prep_at := _order.rfind("PREP")
	assert_true(dropped_at >= 0 and dropped_at < cleared_at and cleared_at < prep_at, "Order is sword_dropped, wave_cleared, then the PREP state")
	wm.free()
	rs.free()


# --- which bosses ---

const MODES: Array[StringName] = [GameModeData.CAMPAIGN, GameModeData.ENDLESS, GameModeData.NIGHTMARE, GameModeData.CAVE, GameModeData.DARK_POINT]


func test_rule_by_mode() -> void:
	print("\n[CASE] test_rule_by_mode")
	for id in MODES:
		var mode := GameModeData.load_mode(id)
		var campaign := id == GameModeData.CAMPAIGN
		var schedule: Dictionary[int, StringName] = {3: &"butcher", 7: &"iron_wall", 10: &"stinger", 14: &"gatebreaker", GameConfig.victory_wave: &"night_blade"}
		var leaves := [[1, 3], [2, 7], [3, 10], [4, 14]].map(func(boss: Array) -> bool: return mode.leaves_sword(boss[0], boss[1], schedule))
		assert_true(leaves == ([false, false, true, false] if campaign else [false, true, true, true]),
				"%s: %s (%s)" % [id, "only the last boss of waves 6 to 10" if campaign else "every boss from the second on", leaves])
		assert_true(mode.leaves_sword(5, GameConfig.victory_wave, schedule) == campaign, "%s: the final one %s" % [id, "too" if campaign else "does not"])
		assert_true(campaign or mode.leaves_sword(5, GameConfig.victory_wave + 3, schedule), "%s: those of the endless waves do" % id)
		assert_true(mode.swords_never_wear == (id == GameModeData.CAMPAIGN), "%s: swords %s" % [id, "last for ever" if mode.swords_never_wear else "wear"])


func test_one_from_every_boss() -> void:
	print("\n[CASE] test_one_from_every_boss")
	var last := GameConfig.victory_wave
	# The waves of the bosses are another draw in every run; none of them has to be a multiple of five.
	var draws: Array[Array] = [[4, 9, 13, last], [3, 7, 11, 14, 16, last, last + 3], [11, 14, last]]
	for id in MODES.slice(1):
		for waves: Array in draws:
			_reset_logs()
			var rs := _new_run(SEED_A)
			rs.mode = GameModeData.load_mode(id)
			var wm := _new_wave_manager(waves[0])
			var had: Array[int] = []
			for wave: int in waves:
				await _clear_boss_wave(wm, wave)
				had.append(_gained.size())
			var wanted: Array[int] = []
			for i in waves.size():
				var up_to := waves.slice(rs.mode.first_sword_boss - 1, i + 1).filter(func(wave: int) -> bool: return wave != last)
				wanted.append(mini(up_to.size(), 5))
			assert_true(had == wanted, "%s, bosses on %s: swords after each %s" % [id, waves, had])
			var seen: Dictionary = {}
			for weapon in _gained:
				seen[weapon] = true
			assert_true(seen.size() == _gained.size() and rs.equipped_weapon == _gained[0], "None twice, and the first stays in hand")
			_check_wear(rs, id)
			wm.free()
			rs.free()


func _check_wear(rs: RunState, mode: StringName) -> void:
	var weapon: StringName = rs.equipped_weapon
	if mode != GameModeData.CAMPAIGN:
		assert_true(rs.get_max_durability(weapon) == 20 and rs.get_durability(weapon) == 20, "It comes with 20 durability, full")
		return
	for i in 100:
		rs.wear_equipped_weapon()
	assert_true(rs.get_max_durability(weapon) == 0 and not rs.is_weapon_broken(weapon) and rs.equipped_weapon == weapon, "A hundred kills do not wear it")
	assert_true(rs.repair_block_reason(weapon) == RunState.BLOCK_NO_DURABILITY, "So there is nothing to mend")


## Every run has the first boss that leaves a sword before the last one, so it always has one by then; which one is an
## even draw.
func test_a_sword_in_every_run() -> void:
	print("\n[CASE] test_a_sword_in_every_run")
	var base_only: Array[StringName] = [RunState.BASE_WEAPON]
	var pool: Array[StringName] = GameConfig.boss_drop_weapons
	for id in MODES:
		var mode := GameModeData.load_mode(id)
		var sure := true
		var counts: Dictionary[StringName, int] = {}
		for run_seed in 1000:
			var schedule := BossSchedule.build(run_seed, mode)
			var waves := schedule.keys()
			waves.sort()
			var from: int = BossSchedule.last_sure_wave(schedule, mode) if mode.sure_boss_sword else int(waves[mode.first_sword_boss - 1])
			sure = sure and from > 0 and from < GameConfig.victory_wave
			var weapon := WeaponDrop.pick(run_seed, from, base_only, pool)
			counts[weapon] = counts.get(weapon, 0) + 1
		assert_true(sure, "%s: in 1000 runs the first boss with a sword always comes before the last" % id)
		assert_true(counts.size() == pool.size() and counts.values().all(func(n: int) -> bool: return n > 150 and n < 250), "Each sword comes about as often (%s)" % [counts])


## The campaign gives two swords a run: one from the last boss on waves 6 to 10, one from the boss of the last wave. The
## hidden boss that follows on the same wave leaves none.
func test_swords_of_the_campaign() -> void:
	print("\n[CASE] test_swords_of_the_campaign")
	var last := GameConfig.victory_wave
	for draw: Array in [[[3, 6, 9, 12, last], 9], [[7, 10, last], 10], [[5, 8, 15, last], 8]]:
		var waves: Array = draw[0]
		_reset_logs()
		var rs := _new_run(SEED_A)
		rs.mode = GameModeData.load_mode(GameModeData.CAMPAIGN)
		var wm := _new_wave_manager(waves[0])
		var bosses: Dictionary[int, StringName] = {}
		for wave: int in waves:
			bosses[wave] = &"gatebreaker"
		wm.fixed_bosses = bosses
		for wave: int in waves.slice(0, -1):
			await _clear_boss_wave(wm, wave)
		assert_true(_gained.size() == 1 and rs.boss_weapon_by_wave.keys() == [draw[1]], "Bosses on %s: only the one of wave %d leaves a sword" % [waves, draw[1]])
		wm.current_wave = last
		for i in 2:
			EventBus.boss_defeated.emit()
			await get_tree().process_frame
			_take_swords()
		assert_true(_gained.size() == 2 and _gained[0] != _gained[1] and rs.boss_weapon_by_wave.has(last), "The final boss leaves another, the hidden one none (%d)" % _gained.size())
		_check_wear(rs, GameModeData.CAMPAIGN)
		wm.free()
		rs.free()


func test_lessons_drop_nothing() -> void:
	print("\n[CASE] test_lessons_drop_nothing")
	for flag: StringName in [&"is_tutorial", &"is_training"]:
		_reset_logs()
		var rs := _new_run(SEED_A)
		rs.set(flag, true)
		var wm := _new_wave_manager(5)
		await _clear_boss_wave(wm, 5)
		assert_true(_gained.is_empty() and rs.dropped_weapons.is_empty(), "%s: no sword falls" % flag)
		wm.free()
		rs.free()


# --- Hazard Trial ---

## The boss of the Hazard room falls: its death never says a wave boss was beaten.
func _room_boss_dies() -> void:
	var boss := (load("res://entities/enemy/bulwark.tscn") as PackedScene).instantiate() as BossEnemy
	boss.in_hazard_room = true
	boss.in_hazard_trial = true
	add_child(boss)
	boss.set_physics_process(false)
	boss._on_died()
	boss.queue_free()


func test_hazard_boss_gives_no_drop() -> void:
	print("\n[CASE] test_hazard_boss_gives_no_drop")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(5)
	wm.wave_state = Enums.WaveState.HAZARD_TRIAL
	EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state)
	_room_boss_dies()
	await get_tree().process_frame
	assert_true(not wm._boss_defeated_this_wave, "A boss dying in the room does not mark the wave boss")
	assert_true(_deltas.is_empty(), "A boss dying in the room shows no gold number")
	wm.wave_state = Enums.WaveState.BOSS_COMBAT
	EventBus.state_changed.emit(&"BOSS_COMBAT", GameState.wave_state)
	_end_wave(wm)
	assert_true(_order.has("wave_cleared"), "The wave is cleared")
	assert_true(_gained.is_empty(), "No weapon_gained after a room boss")
	assert_true(rs.owned_weapons.size() == 1, "No weapon is added after a room boss")
	wm.free()
	rs.free()


func test_hazard_boss_then_real_boss_drops() -> void:
	print("\n[CASE] test_hazard_boss_then_real_boss_drops")
	_reset_logs()
	var rs := _new_run(SEED_A)
	var wm := _new_wave_manager(5)
	wm.wave_state = Enums.WaveState.HAZARD_TRIAL
	EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state)
	_room_boss_dies()
	await get_tree().process_frame
	wm.wave_state = Enums.WaveState.BOSS_COMBAT
	EventBus.state_changed.emit(&"BOSS_COMBAT", GameState.wave_state)
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	_end_wave(wm)
	assert_true(rs.owned_weapons.size() == 2, "The wave boss still drops after a room boss")
	assert_true(_gained.size() == 1, "weapon_gained is sent once")
	wm.free()
	rs.free()


# --- grant_weapon ---

func test_grant_sends_signal_once() -> void:
	print("\n[CASE] test_grant_sends_signal_once")
	_reset_logs()
	var rs := _new_run(SEED_A)
	assert_true(rs.grant_weapon(&"frost"), "A new weapon is granted")
	assert_true(_gained.size() == 1 and _gained[0] == &"frost", "weapon_gained is sent once with the id")
	rs.free()


func test_grant_owned_or_empty_no_signal() -> void:
	print("\n[CASE] test_grant_owned_or_empty_no_signal")
	_reset_logs()
	var rs := _new_run(SEED_A)
	rs.grant_weapon(&"frost")
	_gained.clear()
	var owned_again := rs.grant_weapon(&"frost")
	var empty_id := rs.grant_weapon(&"")
	var base_again := rs.grant_weapon(RunState.BASE_WEAPON)
	assert_true(not owned_again and not empty_id and not base_again, "Owned and empty ids are refused")
	assert_true(_gained.is_empty(), "A refused grant sends no weapon_gained")
	assert_true(rs.owned_weapons.size() == 2, "The weapon count is unchanged")
	rs.free()


func test_grant_does_not_equip() -> void:
	print("\n[CASE] test_grant_does_not_equip")
	_reset_logs()
	var rs := _new_run(SEED_A)
	rs.grant_weapon(&"swift")
	assert_true(rs.equipped_weapon == RunState.BASE_WEAPON, "A granted weapon is not equipped")
	assert_true(_equipped.is_empty(), "A grant sends no weapon_equipped")
	rs.free()
