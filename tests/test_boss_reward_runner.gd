extends Node

## Automated test runner for the boss reward:
## - boss gold from the reward table, shown and paid the frame the boss dies
## - boss prestige paid when the boss dies, both times enrage_reward_mult when the boss died after Enrage
## - boss killed as the last unit of the wave still counts (Emergency repair charge, gold)

const BossWaves := preload("res://tests/boss_waves.gd")

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const GRUNT_DATA: EnemyData = preload("res://data/enemies/grunt.tres")
const FORTRESS_GROUP: StringName = &"fortress"
const BOSS_WAVE: int = 5

var passes: int = 0
var fails: int = 0

# Listener logs, cleared by _reset_logs() at the start of every case.
var _deltas: Array[int] = []
var _pending: Array[int] = []
var _died: Array = []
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
	print("             AUTOMATED BOSS REWARD TEST                ")
	print("=======================================================")

	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()

	EventBus.gold_delta.connect(_on_delta)
	EventBus.prestige_pending_changed.connect(_on_pending)
	EventBus.enemy_died.connect(_on_died)
	EventBus.boss_defeated.connect(_on_boss_defeated_logged)
	EventBus.wave_cleared.connect(_on_wave_cleared_logged)

	await test_boss_gold_from_table_at_clear()
	await test_boss_popup_without_wallet_change()
	await test_boss_gold_ignores_commander_flag()
	await test_enraged_boss_gold_and_prestige()
	await test_boss_prestige_at_clear()
	await test_escort_reward_normal_after_enrage()
	await test_enrage_flag_resets_next_boss_wave()
	await test_enrage_after_boss_death_ignored()
	await test_boss_killed_last_pays_reward()
	await test_emergency_charge_cap_and_normal_wave()
	await test_enraged_boss_still_gives_charge()
	await test_bosses_defeated_counted()
	await test_no_boss_reward_when_run_lost()
	await test_same_frame_loss_cancels_boss_reward(true)
	await test_same_frame_loss_cancels_boss_reward(false)
	await test_boss_reward_paid_at_end_of_frame()
	await test_boss_reward_past_table()
	await test_no_popup_without_boss()

	EventBus.gold_delta.disconnect(_on_delta)
	EventBus.prestige_pending_changed.disconnect(_on_pending)
	EventBus.enemy_died.disconnect(_on_died)
	EventBus.boss_defeated.disconnect(_on_boss_defeated_logged)
	EventBus.wave_cleared.disconnect(_on_wave_cleared_logged)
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


func _on_delta(delta: int) -> void:
	_deltas.append(delta)


func _on_pending(value: int) -> void:
	_pending.append(value)


func _on_died(enemy_type: StringName, _wave: int, gold: int, _xp: float, mithril: int, _pos: Vector3, _killer: StringName, _cmd: bool, _hazard: bool) -> void:
	_died.append([enemy_type, gold, mithril])
	_order.append("enemy_died")


func _on_boss_defeated_logged() -> void:
	_order.append("boss_defeated")


func _on_wave_cleared_logged(_wave_index: int) -> void:
	_order.append("wave_cleared")


func _reset_logs() -> void:
	_deltas.clear()
	_pending.clear()
	_died.clear()
	_order.clear()


func _new_wave_manager(wave: int) -> WaveManager:
	var wm := WaveManager.new()
	BossWaves.fix(wm)
	wm.current_wave = wave
	add_child(wm)
	return wm


## Clears the wave the manager stands on, as if its last unit had just died.
func _end_wave(wm: WaveManager) -> void:
	wm.wave_state = Enums.WaveState.BOSS_COMBAT if wm.is_boss_wave() else Enums.WaveState.COMBAT
	wm.waves_cleared = wm.current_wave - 1
	wm.spawn_queue.clear()
	wm._spawn_waves.clear()
	wm._finish_wave_clear()


## Waits one frame so the reset GoldManager sends deferred from _ready has run.
func _new_gold_manager() -> GoldManager:
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	await get_tree().process_frame
	gold_mgr.reset()
	return gold_mgr


func _spawn_bulwark() -> Bulwark:
	var bulwark: Bulwark = BULWARK_SCENE.instantiate() as Bulwark
	bulwark.data = preload("res://data/bosses/bulwark_boss.tres")
	bulwark.spawn_grace = false
	bulwark.is_in_spawn_zone = false
	add_child(bulwark)
	return bulwark


## Kills a fresh boss while the wave manager is not fighting, so the wave cannot end on it.
func _kill_boss_in_prep() -> void:
	var bulwark := _spawn_bulwark()
	bulwark._on_died()
	await _free_after_nav_setup([bulwark])


## Puts the manager in the boss fight with the boss as the only unit left.
func _enter_boss_combat_with_last_boss(wm: WaveManager) -> void:
	wm.wave_state = Enums.WaveState.BOSS_COMBAT
	wm.spawn_queue.clear()
	wm._spawn_waves.clear()
	wm.enemies_alive = 1


func _free_after_nav_setup(nodes: Array) -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	for n in nodes:
		if is_instance_valid(n):
			n.free()


func _boss_gold(wave: int) -> int:
	if wave > GameConfig.victory_wave:
		return WaveRewardTable.floor_gold(GameConfig.wave_rewards.get_boss_gold(wave))
	return WaveRewardTable.floor_gold(BossWaves.boss_gold(wave))


func _enraged_boss_gold(wave: int) -> int:
	return WaveRewardTable.floor_gold((GameConfig.wave_rewards.get_boss_gold(wave) if wave > GameConfig.victory_wave else BossWaves.boss_gold(wave)) * GameConfig.enrage_reward_mult)


func _enraged_boss_prestige() -> int:
	return WaveRewardTable.floor_gold(float(GameConfig.boss_prestige) * GameConfig.enrage_reward_mult)


## Gold the clear pays for the wave kills: none since kills pay when they die.
func _escort_gold(_wm: WaveManager) -> int:
	return 0


## Kills one Grunt scaled to `wave`; free it only after navigation setup ran.
func _kill_grunt(wave: int) -> Enemy:
	var e: Enemy = GRUNT_SCENE.instantiate() as Enemy
	e.apply_wave_scale(1.0, 1.0, 1.0, wave)
	add_child(e)
	e.spawn_grace = false
	e.hit_by_commander = false
	e._on_died()
	return e


func test_boss_gold_from_table_at_clear() -> void:
	print("\n[CASE] test_boss_gold_from_table_at_clear")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var wm := _new_wave_manager(BOSS_WAVE)
	var start := gold_mgr.gold
	EventBus.boss_defeated.emit()
	var expected: int = _escort_gold(wm) + _boss_gold(BOSS_WAVE)
	_end_wave(wm)
	assert_true(_order.count("wave_cleared") == 1, "The wave is cleared")
	assert_true(gold_mgr.gold - start == expected, "Wallet gains the wave gold plus the table boss gold")
	print("  [INFO] boss gold at wave %d: %d" % [BOSS_WAVE, _boss_gold(BOSS_WAVE)])
	wm.free()
	gold_mgr.free()


func test_boss_popup_without_wallet_change() -> void:
	print("\n[CASE] test_boss_popup_without_wallet_change")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var wm := _new_wave_manager(BOSS_WAVE)
	var start := gold_mgr.gold
	await _kill_boss_in_prep()
	assert_true(_deltas.size() == 1 and _deltas[0] == _boss_gold(BOSS_WAVE), "Boss death shows exactly one number equal to the table boss gold")
	assert_true(gold_mgr.gold - start == _boss_gold(BOSS_WAVE), "The wallet gains the shown boss gold the frame the boss dies")
	_end_wave(wm)
	assert_true(gold_mgr.gold - start == _boss_gold(BOSS_WAVE), "The clear pays nothing more")
	assert_true(_deltas.size() == 1, "The clear shows no second number")
	wm.free()
	gold_mgr.free()


func test_boss_gold_ignores_commander_flag() -> void:
	print("\n[CASE] test_boss_gold_ignores_commander_flag")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var wm := _new_wave_manager(BOSS_WAVE)
	var start := gold_mgr.gold
	var bulwark := _spawn_bulwark()
	bulwark.hit_by_commander = true
	bulwark._on_died()
	var escort := _escort_gold(wm)
	_end_wave(wm)
	assert_true(_order.count("wave_cleared") == 1, "The wave is cleared")
	assert_true(gold_mgr.gold - start - escort == _boss_gold(BOSS_WAVE), "Boss part of the paid gold ignores the commander bonus")
	wm.free()
	gold_mgr.free()
	await _free_after_nav_setup([bulwark])


func test_enraged_boss_gold_and_prestige() -> void:
	print("\n[CASE] test_enraged_boss_gold_and_prestige")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var wm := _new_wave_manager(BOSS_WAVE)
	var start := gold_mgr.gold
	EventBus.boss_enraged.emit()
	await _kill_boss_in_prep()
	var escort := _escort_gold(wm)
	_end_wave(wm)
	assert_true(_deltas.size() == 1 and _deltas[0] == _enraged_boss_gold(BOSS_WAVE), "Shown boss gold follows the Enrage multiplier")
	assert_true(gold_mgr.gold - start == _enraged_boss_gold(BOSS_WAVE) + escort, "Wallet gains that boss gold")
	assert_true(wm._prestige_pending == _enraged_boss_prestige() + PrestigeCalc.wave_clear_prestige(BOSS_WAVE), "Boss prestige follows the Enrage multiplier, rounded down")
	print("  [INFO] enraged boss gold %d, prestige %d" % [_enraged_boss_gold(BOSS_WAVE), _enraged_boss_prestige()])
	wm.free()
	gold_mgr.free()


func test_boss_prestige_at_clear() -> void:
	print("\n[CASE] test_boss_prestige_at_clear")
	_reset_logs()
	var wm := _new_wave_manager(BOSS_WAVE)
	await _kill_boss_in_prep()
	assert_true(_died.size() == 1 and _died[0][2] == 0, "Boss enemy_died carries 0 prestige")
	assert_true(wm._wave_prestige == 0, "Wave prestige is unchanged before the clear")
	_end_wave(wm)
	assert_true(wm._prestige_pending == GameConfig.boss_prestige + PrestigeCalc.wave_clear_prestige(BOSS_WAVE), "The clear adds the full boss prestige")
	assert_true(not _pending.is_empty() and _pending.back() == GameConfig.boss_prestige + PrestigeCalc.wave_clear_prestige(BOSS_WAVE), "Pending prestige includes the boss prestige")
	wm.free()


func test_escort_reward_normal_after_enrage() -> void:
	print("\n[CASE] test_escort_reward_normal_after_enrage")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var wm := _new_wave_manager(BOSS_WAVE)
	EventBus.boss_enraged.emit()
	var start := gold_mgr.gold
	var grunt := _kill_grunt(BOSS_WAVE)
	var expected: float = GameConfig.wave_rewards.get_kill_gold(GRUNT_DATA.gold_reward, BOSS_WAVE, false)
	assert_true(is_equal_approx(float(gold_mgr.gold - start) + gold_mgr.gold_carry, expected), "Escort kill gold is not cut after Enrage")
	assert_true(grunt._get_kill_prestige() == GRUNT_DATA.prestige_reward, "Escort prestige is not cut after Enrage")
	gold_mgr.free()
	wm.free()
	await _free_after_nav_setup([grunt])


func test_enrage_flag_resets_next_boss_wave() -> void:
	print("\n[CASE] test_enrage_flag_resets_next_boss_wave")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var wm := _new_wave_manager(BOSS_WAVE)
	EventBus.boss_enraged.emit()
	EventBus.boss_defeated.emit()
	assert_true(wm._boss_enraged_this_wave, "Flag is set while the wave 5 boss dies enraged")
	_end_wave(wm)
	_reset_logs()
	wm.current_wave = BOSS_WAVE * 2
	wm.start_prep()
	assert_true(not wm._boss_enraged_this_wave, "start_prep clears the Enrage flag")
	var start := gold_mgr.gold
	var pending: int = wm._prestige_pending
	EventBus.boss_defeated.emit()
	var escort := _escort_gold(wm)
	_end_wave(wm)
	assert_true(gold_mgr.gold - start - escort == _boss_gold(BOSS_WAVE * 2), "Next boss wave pays the full boss gold")
	assert_true(wm._prestige_pending - pending == GameConfig.boss_prestige + PrestigeCalc.wave_clear_prestige(BOSS_WAVE * 2), "Next boss wave pays the full boss prestige")
	wm.free()
	gold_mgr.free()


func test_enrage_after_boss_death_ignored() -> void:
	print("\n[CASE] test_enrage_after_boss_death_ignored")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var wm := _new_wave_manager(BOSS_WAVE)
	var start := gold_mgr.gold
	EventBus.boss_defeated.emit()
	EventBus.boss_enraged.emit()
	var escort := _escort_gold(wm)
	_end_wave(wm)
	assert_true(gold_mgr.gold - start - escort == _boss_gold(BOSS_WAVE), "Enrage after the boss died leaves the boss gold whole")
	assert_true(wm._prestige_pending == GameConfig.boss_prestige + PrestigeCalc.wave_clear_prestige(BOSS_WAVE), "Enrage after the boss died leaves the boss prestige whole")
	wm.free()
	gold_mgr.free()


## Builds a boss fight where the boss is the last unit, with a real Emergency repair holding `charges`.
func _setup_last_boss_fight(charges: int, enraged: bool) -> Dictionary:
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var repair := EmergencyRepair.new()
	add_child(repair)
	# reset() is deferred from _ready; let it run before choosing the charges.
	await get_tree().process_frame
	repair.charges = charges
	var wm := _new_wave_manager(BOSS_WAVE)
	_enter_boss_combat_with_last_boss(wm)
	if enraged:
		EventBus.boss_enraged.emit()
	_order.clear()
	return {"gold_mgr": gold_mgr, "repair": repair, "wm": wm}


func _free_fight(fight: Dictionary) -> void:
	fight.wm.free()
	fight.repair.free()
	fight.gold_mgr.free()


func test_boss_killed_last_pays_reward() -> void:
	print("\n[CASE] test_boss_killed_last_pays_reward")
	var fight := await _setup_last_boss_fight(2, false)
	var start: int = fight.gold_mgr.gold
	var bulwark := _spawn_bulwark()
	var escort := _escort_gold(fight.wm)
	bulwark._on_died()
	await get_tree().process_frame
	assert_true(_order.count("wave_cleared") == 1, "The wave is cleared exactly once")
	assert_true(fight.gold_mgr.gold - start == escort + _boss_gold(BOSS_WAVE), "Wallet includes the boss gold")
	var defeated_at: int = _order.find("boss_defeated")
	assert_true(defeated_at != -1 and defeated_at < _order.find("wave_cleared"), "boss_defeated arrives before wave_cleared")
	assert_true(fight.repair.charges == 3, "Emergency repair gained one charge")
	_free_fight(fight)
	await _free_after_nav_setup([bulwark])


func test_emergency_charge_cap_and_normal_wave() -> void:
	print("\n[CASE] test_emergency_charge_cap_and_normal_wave")
	var fight := await _setup_last_boss_fight(GameConfig.emg_repair_charges_max, false)
	var bulwark := _spawn_bulwark()
	bulwark._on_died()
	await get_tree().process_frame
	assert_true(fight.repair.charges == GameConfig.emg_repair_charges_max, "Charges stay at the maximum")
	_free_fight(fight)
	await _free_after_nav_setup([bulwark])

	var normal := await _setup_last_boss_fight(2, false)
	normal.wm.current_wave = BOSS_WAVE - 1
	normal.wm.waves_cleared = BOSS_WAVE - 2
	normal.wm.wave_state = Enums.WaveState.COMBAT
	normal.wm.spawn_queue.clear()
	normal.wm._spawn_waves.clear()
	_order.clear()
	var grunt := _kill_grunt(BOSS_WAVE - 1)
	await get_tree().process_frame
	assert_true(_order.count("wave_cleared") == 1, "The normal wave is cleared")
	assert_true(normal.repair.charges == 2, "Normal wave leaves the charges alone")
	_free_fight(normal)
	await _free_after_nav_setup([grunt])


func test_enraged_boss_still_gives_charge() -> void:
	print("\n[CASE] test_enraged_boss_still_gives_charge")
	var fight := await _setup_last_boss_fight(2, true)
	var bulwark := _spawn_bulwark()
	bulwark._on_died()
	await get_tree().process_frame
	assert_true(fight.repair.charges == 3, "Enraged boss death still refunds a charge")
	_free_fight(fight)
	await _free_after_nav_setup([bulwark])


func test_bosses_defeated_counted() -> void:
	print("\n[CASE] test_bosses_defeated_counted")
	_reset_logs()
	var rs := RunState.new()
	add_child(rs)
	var wm := _new_wave_manager(BOSS_WAVE)
	var before := rs.run_bosses_defeated
	await _kill_boss_in_prep()
	assert_true(rs.run_bosses_defeated == before + 1, "Boss death counts once in the run statistics")
	wm.free()
	rs.free()


func test_no_boss_reward_when_run_lost() -> void:
	print("\n[CASE] test_no_boss_reward_when_run_lost")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var fortress := FakeFortress.new()
	fortress.add_to_group(FORTRESS_GROUP)
	fortress.health = HealthComponent.new()
	fortress.add_child(fortress.health)
	add_child(fortress)
	fortress.health.hp = 0
	var wm := _new_wave_manager(BOSS_WAVE)
	var start := gold_mgr.gold
	await _kill_boss_in_prep()
	_end_wave(wm)
	assert_true(gold_mgr.gold == start, "Wallet is unchanged when the run is lost")
	assert_true(_order.count("wave_cleared") == 0, "No wave is cleared when the run is lost")
	assert_true(_pending.is_empty(), "No pending prestige is announced when the run is lost")
	wm.free()
	fortress.free()
	gold_mgr.free()


## Boss and Fortress die in the same frame: no reward, whichever signal arrives first.
func test_same_frame_loss_cancels_boss_reward(boss_first: bool) -> void:
	print("
[CASE] test_same_frame_loss_cancels_boss_reward (%s first)" % ("boss" if boss_first else "Fortress"))
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var rs := RunState.new()
	add_child(rs)
	var fortress := FakeFortress.new()
	fortress.add_to_group(FORTRESS_GROUP)
	fortress.health = HealthComponent.new()
	fortress.add_child(fortress.health)
	add_child(fortress)
	var wm := _new_wave_manager(BOSS_WAVE)
	_enter_boss_combat_with_last_boss(wm)
	await get_tree().process_frame
	_pending.clear()
	var start_gold := gold_mgr.gold
	var start_mithril := rs.mithril
	var start_prestige := wm._prestige_pending
	if boss_first:
		EventBus.boss_defeated.emit()
		fortress.health.hp = 0
		EventBus.fortress_destroyed.emit()
	else:
		fortress.health.hp = 0
		EventBus.fortress_destroyed.emit()
		EventBus.boss_defeated.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(gold_mgr.gold == start_gold, "No boss gold when the Fortress falls in the same frame")
	assert_true(_deltas.is_empty(), "No boss gold number when the Fortress falls in the same frame")
	assert_true(wm._prestige_pending == start_prestige and _pending.is_empty(), "No boss prestige when the Fortress falls in the same frame")
	assert_true(rs.mithril == start_mithril, "No boss Mithril when the Fortress falls in the same frame")
	wm.free()
	fortress.free()
	rs.free()
	gold_mgr.free()


## Without a loss the deferred payout still lands within the frame the boss died.
func test_boss_reward_paid_at_end_of_frame() -> void:
	print("
[CASE] test_boss_reward_paid_at_end_of_frame")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var rs := RunState.new()
	add_child(rs)
	var wm := _new_wave_manager(BOSS_WAVE)
	_enter_boss_combat_with_last_boss(wm)
	await get_tree().process_frame
	var start_gold := gold_mgr.gold
	var start_mithril := rs.mithril
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	assert_true(gold_mgr.gold - start_gold == wm._boss_gold_amount(), "Boss gold is paid by the end of the frame")
	assert_true(rs.mithril - start_mithril == GameConfig.boss_mithril_drop, "Boss Mithril is paid by the end of the frame")
	assert_true(_deltas.size() == 1, "Boss gold is shown once")
	wm.free()
	rs.free()
	gold_mgr.free()


func test_boss_reward_past_table() -> void:
	print("\n[CASE] test_boss_reward_past_table")
	_reset_logs()
	var wave: int = GameConfig.victory_wave + 5
	var gold_mgr: GoldManager = await _new_gold_manager()
	var wm := _new_wave_manager(wave)
	var start := gold_mgr.gold
	EventBus.boss_enraged.emit()
	await _kill_boss_in_prep()
	var escort := _escort_gold(wm)
	_end_wave(wm)
	var mult := snappedf(1.0 + GameConfig.gold_reward_growth_per_wave * float(wave - 1), WaveRewardTable.SNAP_STEP)
	if not GameConfig.gold_wave_points.is_empty():
		mult = snappedf(WaveRewardTable.gold_mult_at_points(wave, GameConfig.gold_wave_points, GameConfig.gold_mult_points), WaveRewardTable.SNAP_STEP)
	var formula: float = float(GameConfig.boss_gold_base) * mult
	assert_true(is_equal_approx(GameConfig.wave_rewards.get_boss_gold(wave), formula), "Past the last row the boss gold follows the gold points or the growth formula")
	assert_true(gold_mgr.gold - start - escort == _enraged_boss_gold(wave), "Boss gold past the table follows the Enrage multiplier")
	assert_true(wm._prestige_pending == _enraged_boss_prestige() + PrestigeCalc.wave_clear_prestige(wave), "Boss prestige past the table follows it too")
	wm.free()
	gold_mgr.free()


func test_no_popup_without_boss() -> void:
	print("\n[CASE] test_no_popup_without_boss")
	_reset_logs()
	var gold_mgr: GoldManager = await _new_gold_manager()
	var wm := _new_wave_manager(BOSS_WAVE)
	var start := gold_mgr.gold
	var escort := _escort_gold(wm)
	_end_wave(wm)
	assert_true(_order.count("wave_cleared") == 1, "The wave is cleared")
	assert_true(_deltas.is_empty(), "No boss number without a boss death")
	assert_true(gold_mgr.gold - start == escort, "No boss gold without a boss death")
	assert_true(wm._prestige_pending == PrestigeCalc.wave_clear_prestige(BOSS_WAVE), "No boss prestige without a boss death")
	wm.free()
	gold_mgr.free()
