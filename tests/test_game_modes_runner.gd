extends Node

## The three game modes: which are open, what their rules do to a run, its rewards and its enemies,
## how a run of each one ends, what it leaves in the save, and the mode page of the menu.

const GRUNT_SPEED := 3.5
## The units of the first campaign map that hit the commander softer there.
const SOFTER_UNITS: Array[StringName] = [&"assassin", &"archer", &"sniper", &"rider", &"knight", &"brute", &"captain", &"undead"]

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

## Something the swings can hurt, as small as a point next to them.
class StandIn extends StaticBody3D:
	var health := HealthComponent.new()
	func _init() -> void:
		var node := CollisionShape3D.new()
		node.shape = SphereShape3D.new()
		node.shape.radius = 0.01
		add_child(node)
		add_child(health)
		add_to_group(&"tower")
		collision_layer = HitboxQuery.STRUCTURE_LAYER
	func take_damage(_info: DamageInfo) -> void:
		pass

var passes: int = 0
var fails: int = 0
var _rs: QuietRunState
var _gold: GoldManager
var _wm: WaveManager


func _ready() -> void:
	var real_repo := SaveManager.repository
	_fresh_save()
	test_locks()
	test_next_map()
	test_guided_waves()
	test_prestige_factor()
	test_records_stay_apart()
	test_recovered_run_keeps_its_mode()
	await test_campaign_enemies()
	await test_nightmare_enemies()
	await test_nightmare_bosses()
	await test_endless_is_unchanged()
	await test_rewards()
	await test_damage()
	await test_campaign_softer_hits()
	await test_commander_fall()
	await test_how_a_won_run_ends()
	await test_mode_page()
	RunLoader.mode_id = GameModeData.CAMPAIGN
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


func _fresh_save() -> void:
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()


func _config(id: StringName) -> RunConfig:
	RunLoader.mode_id = id
	return RunLoader.build_player_config()


func _setup(id: StringName) -> void:
	_rs = QuietRunState.new()
	_rs.mode = GameModeData.load_mode(id)
	add_child(_rs)
	_gold = GoldManager.new()
	add_child(_gold)
	_wm = WaveManager.new()
	_wm.run_seed = 77
	_wm.fixed_bosses = preload("res://tests/boss_waves.gd").FIVES
	add_child(_wm)
	_wm.set_physics_process(false)
	await get_tree().process_frame


func _teardown() -> void:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.free()
	_wm.free()
	_gold.free()
	_rs.free()
	await get_tree().process_frame


func _spawn(id: StringName, wave: int) -> Enemy:
	var enemy := _wm.get_enemy_scene(id).instantiate() as Enemy
	_wm._place_spawned_unit(enemy, Vector3(10, 0, 0), wave)
	enemy.set_physics_process(false)
	enemy.rush_active = false
	return enemy


#region Choosing a mode
func test_locks() -> void:
	print("\n[CASE] test_locks")
	assert_true(RunLoader.mode_unlocked(&"campaign"), "The campaign is open from the start")
	assert_true(not RunLoader.mode_unlocked(&"endless") and not RunLoader.mode_unlocked(&"nightmare"), "The other two are locked")
	SaveManager.get_section(SaveManager.PROFILE)["best_by_mode"] = {"campaign": 30}
	assert_true(not RunLoader.mode_unlocked(&"endless"), "Wave 30 cleared without beating the hidden boss is not a won campaign")
	SaveManager.mark_campaign_done()
	SaveManager.load_save()
	assert_true(RunLoader.mode_unlocked(&"endless") and RunLoader.mode_unlocked(&"nightmare"), "Winning the campaign opens both, and it is in the save")
	_fresh_save()
	SaveManager.get_section(SaveManager.PROFILE)["max_wave_cleared"] = GameConfig.victory_wave
	assert_true(RunLoader.mode_unlocked(&"endless") and RunLoader.mode_unlocked(&"nightmare"), "An older save with wave 30 cleared has both open")


## The order of the maps lives in one place, and each map but the endless ones opens behind its comic.
func test_next_map() -> void:
	print("\n[CASE] test_next_map")
	for row: Array in [[&"campaign", &"cave"], [&"cave", &"inferno"], [&"inferno", &"dark_point"], [&"dark_point", &""],
			[&"endless", &""], [&"nightmare", &""]]:
		assert_true(GameModeData.next_map(row[0]) == row[1], "After %s comes '%s'" % row)
	for id: StringName in [&"campaign", &"cave", &"inferno", &"dark_point", &"endless", &"nightmare"]:
		assert_true(GameModeData.load_mode(id).campaign_map == GameModeData.CAMPAIGN_MAPS.has(id),
				"%s is in CAMPAIGN_MAPS when its data says it is a map of the campaign" % id)
	var played := RunLoader.mode_id
	for row: Array in [[&"campaign", RunLoader.RUN_SCENE, "arena/comic/arena"], [&"cave", RunLoader.CAVE_SCENE, "cave/comic/cave"],
			[&"inferno", RunLoader.INFERNO_SCENE, "inferno/comic/inferno"],
			[&"dark_point", RunLoader.DARK_POINT_SCENE, "dark_point/comic/dark_point"]]:
		RunLoader.mode_id = row[0]
		assert_true(RunLoader.opening_path(row[1]) == "res://levels/%s_intro.tscn" % row[2], "%s opens behind its comic" % row[0])
	for id: StringName in [&"endless", &"nightmare"]:
		RunLoader.mode_id = id
		assert_true(RunLoader.opening_path(RunLoader.RUN_SCENE) == "", "%s has no comic" % id)
	RunLoader.mode_id = played


func test_guided_waves() -> void:
	print("\n[CASE] test_guided_waves")
	_fresh_save()
	var first := _config(&"campaign")
	assert_true(first.beginner and first.late_lessons, "A new account's campaign plays the guided waves")
	SaveManager.mark_beginner_done()
	var later := _config(&"campaign")
	assert_true(not later.beginner and later.late_lessons, "Once learned, the campaign runs without them and keeps the conditional lessons")
	_fresh_save()
	for id: StringName in [&"endless", &"nightmare"]:
		var other := _config(id)
		assert_true(not other.beginner and other.late_lessons, "%s has no guided waves but keeps the conditional lessons" % id)


func test_prestige_factor() -> void:
	print("\n[CASE] test_prestige_factor")
	_fresh_save()
	for row: Array in [[&"campaign", 0.7], [&"cave", 1.05], [&"inferno", 2.1], [&"dark_point", 1.65], [&"endless", 1.0], [&"nightmare", 1.4]]:
		assert_true(is_equal_approx(_config(row[0]).start_mult, row[1]), "%s turns prestige in at %s" % row)
	assert_true(RunLoader.build_config({}).mode.id == GameModeData.ENDLESS, "Tools and lessons play by the endless rules")


func test_records_stay_apart() -> void:
	print("\n[CASE] test_records_stay_apart")
	_fresh_save()
	for id: StringName in [&"campaign", &"nightmare", &"endless"]:
		SaveManager.record_run_start(1, 1.0, id)
		var waves := {&"campaign": 30, &"nightmare": 12, &"endless": 7}[id] as int
		SaveManager.record_run_end({"mode": id, "start_wave": 1, "waves_cleared": waves, "prestige_gain": 5, "run_elapsed": 60.0, "run_seed": 1})
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	assert_true(int(profile["max_wave_cleared"]) == 7 and int(profile["best_run"]["waves_cleared"]) == 7, "Only the endless run counts for the ranking")
	assert_true(SaveManager.best_wave(&"campaign", 1) == 30 and SaveManager.best_wave(&"nightmare", 1) == 12, "The others keep their own best wave")
	assert_true(int(profile["prestige_balance"]) == 15, "Every mode pays its prestige")


func test_recovered_run_keeps_its_mode() -> void:
	print("\n[CASE] test_recovered_run_keeps_its_mode")
	_fresh_save()
	SaveManager.record_run_start(1, 0.4, &"campaign")
	SaveManager.record_run_progress(9, 100, 1, 0.4, &"campaign")
	SaveManager._recovery_checked = false
	var gain := SaveManager.recover_interrupted_run()
	assert_true(gain == PrestigeCalc.prestige_gain(100, 0, 0.4), "A closed campaign is settled at its own factor")
	assert_true(SaveManager.best_wave(&"campaign", 1) == 9 and int(SaveManager.get_section(SaveManager.PROFILE)["max_wave_cleared"]) == 0, "And stays a campaign record")
#endregion


#region Rules in the run
func test_campaign_enemies() -> void:
	print("\n[CASE] test_campaign_enemies")
	await _setup(&"endless")
	var plain := _spawn(&"grunt", 3).health.max_hp
	await _teardown()
	await _setup(&"campaign")
	var grunt := _spawn(&"grunt", 3)
	assert_true(grunt.health.max_hp == plain, "A Grunt has its plain HP (%d of %d)" % [grunt.health.max_hp, plain])
	var wave := _wm.get_wave_mults(3).z
	for id: StringName in [&"grunt", &"rider", &"archer"]:
		var unit := _spawn(id, 3)
		assert_true(is_equal_approx(unit._move_speed(), unit.data.move_speed * wave), "%s walks at its own speed" % id)
	var slow := GameModeData.new()
	slow.grunt_speed_mult = 0.9
	slow.speed_cap_over_grunt = 1.1
	assert_true(slow.limits_speed() and is_equal_approx(slow.speed_limit(&"grunt", GRUNT_SPEED), GRUNT_SPEED * 0.9)
			and is_equal_approx(slow.speed_limit(&"rider", GRUNT_SPEED), GRUNT_SPEED * 0.9 * 1.1), "A mode can still slow the Grunt and hold the others to it")
	var cursed := 0
	for s in 50:
		_wm.run_seed = s
		for w in range(1, GameConfig.victory_wave + 1):
			cursed += int(_wm.get_wave_curse(w) != null)
	assert_true(cursed == 0, "No wave of the first map draws a curse card (%d did)" % cursed)
	await _teardown()


func test_nightmare_enemies() -> void:
	print("\n[CASE] test_nightmare_enemies")
	await _setup(&"nightmare")
	for id: StringName in [&"grunt", &"archer", &"rider"]:
		assert_true(_spawn(id, 1).is_elite, "%s of wave 1 is elite" % id)
	assert_true(is_equal_approx(_spawn(&"rider", 1)._move_speed(), 6.0 * _wm.get_wave_mults(1).z), "Speeds stay as they are")
	var drawn := 0
	var first := 0
	var flat := true
	for s in 1000:
		_wm.run_seed = s
		for w in [1, 2, 16, 17]:
			flat = flat and is_equal_approx(_wm.get_curse_chance(w), 0.3)
			if _wm.get_wave_curse(w) != null:
				drawn += 1
				first += int(w == 1)
	assert_true(flat and absf(drawn / 4000.0 - 0.3) < 0.03 and first > 0, "Each wave from 1 on draws a curse card at 30%% (%.3f)" % (drawn / 4000.0))
	await _teardown()


func test_nightmare_bosses() -> void:
	print("\n[CASE] test_nightmare_bosses")
	var plain := await _boss_stats(&"endless")
	var campaign := await _boss_stats(&"campaign")
	var nightmare := await _boss_stats(&"nightmare")
	for id: StringName in plain:
		assert_true(absi(nightmare[id][0] - plain[id][0] * 2) <= 2, "%s has twice the HP (%d of %d)" % [id, nightmare[id][0], plain[id][0]])
		assert_true(is_equal_approx(nightmare[id][1], plain[id][1] * 1.5), "And is as much bigger as an elite")
		assert_true(is_equal_approx(campaign[id][1], plain[id][1]), "The campaign keeps its size")
		assert_true(nightmare[id][3] and not plain[id][3] and not campaign[id][3], "It wears the purple column only there")
		for part: String in plain[id][2]:
			var grown: float = nightmare[id][2][part] / plain[id][2][part]
			assert_true(absf(grown - 1.5) < 0.02, "%s: its %s grows with it (x%.2f)" % [id, part, grown])


## [max HP, size] of each boss of a run in this mode, the hidden one included, by id.
func _boss_stats(mode: StringName) -> Dictionary:
	await _setup(mode)
	var stats := {}
	for wave: int in [5, 10, GameConfig.victory_wave]:
		if wave == GameConfig.victory_wave:
			_wm.hidden_wave = WaveManager.HiddenWave.FIGHT
		_wm._spawn_boss(wave)
		var boss := _wm._boss_instance as BossEnemy
		boss.set_physics_process(false)
		var body := boss.get_node(^"Model") as Node3D
		# The column is made at the end of the frame the boss came in.
		await get_tree().process_frame
		# The hurt boxes settle on their bones first.
		boss._update_hurt_parts()
		var parts := {"body box": _box_of(boss), "hurt box": _box_of(boss.get_node(^"HurtBox"))}
		parts.merge(await _attack_sizes(boss))
		stats[boss.data.id] = [boss.health.max_hp, body.global_basis.get_scale().x, parts, boss._markers.is_elite_aura_visible()]
	await _teardown()
	return stats


## Volume edge of the collision shapes right under a node, in the world.
func _box_of(owner: Node) -> float:
	var total := 0.0
	for child in owner.get_children():
		var node := child as CollisionShape3D
		if node != null and node.shape != null and not node.disabled:
			var size := node.shape.get_debug_mesh().get_aabb().size * node.global_basis.get_scale()
			total += size.x * size.y * size.z
	return pow(total, 1.0 / 3.0)


## The reach of a boss's attacks in the world. The Bulwark's and the centipede's are found by moving a
## body away until the swing no longer touches it.
func _attack_sizes(boss: BossEnemy) -> Dictionary:
	if boss is Necromancer:
		var sizes := {}
		for field: StringName in [&"staff_laser_width", &"meteor_radius", &"star_hit_radius", &"vortex_radius", &"slam_small_radius",
				&"slam_large_radius", &"cloud_pool_radius", &"last_stand_blast_radius", &"revive_beam_radius", &"revive_column_splash_radius"]:
			sizes[String(field)] = float(boss.data.get(field))
		return sizes
	var swings := {}
	if boss is Bulwark:
		swings = {"slash": func() -> Array: return boss._query_swing(Bulwark.ComboStep.SLASH),
			"stab": func() -> Array: return boss._query_swing(Bulwark.ComboStep.STAB),
			"stomp": func() -> Array: return boss._query_stomp(boss.get_stomp_center(), boss.stomp_radius)}
	else:
		swings = {"claws": func() -> Array: return boss._claw_hits(SkeletalCentipede.ARMS_BOTH, boss.global_transform)}
	boss.in_hazard_room = false
	var mark := StandIn.new()
	add_child(mark)
	var forward := boss.global_basis.z.normalized()
	var reach := {}
	for swing: String in swings:
		reach[swing] = 0.0
	for step in 400:
		mark.global_position = boss.global_position + forward * (0.05 * step) + Vector3.UP
		await get_tree().physics_frame
		for swing: String in swings:
			if mark in swings[swing].call():
				reach[swing] = 0.05 * step
	mark.free()
	if boss is SkeletalCentipede:
		reach["poison pool"] = (boss.data as CentipedeBossData).pool_radius
		reach["roll"] = boss._roll_shape.radius
	return reach


func test_endless_is_unchanged() -> void:
	print("\n[CASE] test_endless_is_unchanged")
	await _setup(&"endless")
	var rider := _spawn(&"rider", 3)
	assert_true(not rider.is_elite and is_zero_approx(rider.mode_speed_limit), "No forced elite and no speed limit")
	assert_true(rider.health.max_hp == rider.data.get_scaled_hp(_wm.get_wave_mults(3).x), "The wave's own HP")
	assert_true(_wm.get_wave_curse(GameConfig.curse_min_wave - 1) == null \
			and is_equal_approx(_wm.get_curse_chance(GameConfig.curse_min_wave), GameConfig.curse_chance), "The curse cards of GameConfig")
	await _teardown()


func test_rewards() -> void:
	print("\n[CASE] test_rewards")
	var gold := {}
	var boss_gold := {}
	var xp := {}
	var on_died := func(_t: StringName, _w: int, _g: int, amount: float, _m: int, _p: Vector3, _k: StringName, _c: bool, _h: bool) -> void:
		xp[_rs.mode.id] = amount
	EventBus.enemy_died.connect(on_died)
	for id: StringName in [&"campaign", &"endless", &"nightmare"]:
		await _setup(id)
		var enemy := _spawn(&"grunt", 3)
		enemy.killer_source = &"HERO"
		enemy.hit_by_commander = true
		gold[id] = enemy._get_kill_gold()
		boss_gold[id] = _wm._boss_gold_amount(5)
		enemy._grant_kill_rewards()
		await _teardown()
	EventBus.enemy_died.disconnect(on_died)
	assert_true(is_equal_approx(gold[&"campaign"], gold[&"endless"]) and gold[&"endless"] > 0.0, "The campaign pays plain kill gold")
	assert_true(is_equal_approx(boss_gold[&"campaign"], boss_gold[&"endless"]), "And boss gold")
	assert_true(is_equal_approx(gold[&"nightmare"], gold[&"endless"]), "The nightmare pays plain gold")
	assert_true(is_equal_approx(xp[&"nightmare"], xp[&"endless"] * 1.2) and xp[&"endless"] > 0.0, "And 20% more XP")
	assert_true(is_equal_approx(xp[&"campaign"], xp[&"endless"]), "The campaign pays plain XP")


func test_damage() -> void:
	print("\n[CASE] test_damage")
	var taken := {}
	for id: StringName in [&"campaign", &"endless"]:
		await _setup(id)
		var enemy := _spawn(&"grunt", 1)
		var row: Array[int] = []
		for path in ["res://entities/fortress/fortress.tscn", "res://entities/commander/commander.tscn"]:
			var target := (load(path) as PackedScene).instantiate() as Node3D
			add_child(target)
			target.process_mode = Node.PROCESS_MODE_DISABLED
			await get_tree().process_frame
			var health := target.get(&"health") as HealthComponent
			# The Fortress only takes hits during a fight.
			EventBus.state_changed.emit(&"COMBAT", &"PREP")
			health.max_hp = 100000
			health.hp = 100000
			target.take_damage(DamageInfo.new(1000, Enums.DamageType.PHYSICAL, enemy))
			row.append(100000 - health.hp)
			var after_hit := health.hp
			if target.is_in_group(&"commander"):
				target.take_damage(DamageInfo.true_damage(100))
				row.append(after_hit - health.hp)
			target.free()
		taken[id] = row
		await _teardown()
	var campaign: Array = taken[&"campaign"]
	var full: Array = taken[&"endless"]
	assert_true(full[0] > 0 and absi(campaign[0] - roundi(full[0] * 0.6)) <= 1, "The Fortress takes 60%% of a unit's hit in the campaign (%d of %d)" % [campaign[0], full[0]])
	assert_true(full[1] > 0 and campaign[1] == full[1], "The commander takes a Grunt's whole hit (%d of %d)" % [campaign[1], full[1]])
	assert_true(campaign[2] == full[2], "A fall hurts the same")
	var unit := Enemy.new()
	assert_true(GameModeData.scale_hit(DamageInfo.new(1000, Enums.DamageType.PHYSICAL, unit), 0.5) == 500
			and GameModeData.scale_hit(DamageInfo.true_damage(100), 0.5) == 100, "A mode can still soften attacks, and a fall is none")
	unit.free()


## What the first campaign map takes off the hits of its units and bosses, next to the endless mode.
func test_campaign_softer_hits() -> void:
	print("\n[CASE] test_campaign_softer_hits")
	var rates := {}
	for id: StringName in [&"campaign", &"endless"]:
		await _setup(id)
		var commander := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate() as Node3D
		add_child(commander)
		commander.process_mode = Node.PROCESS_MODE_DISABLED
		var fortress := (load("res://entities/fortress/fortress.tscn") as PackedScene).instantiate() as Node3D
		add_child(fortress)
		fortress.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().process_frame
		EventBus.state_changed.emit(&"COMBAT", &"PREP")
		var row := {}
		for unit_id: StringName in SOFTER_UNITS + [&"grunt", &"suicide_squad"]:
			row[unit_id] = _loss(commander, _spawn(unit_id, 1))
		var gone := DamageInfo.new(1000)
		gone.unit_id = &"archer"
		row["arrow of a dead archer"] = _loss_to(commander, gone)
		for wave: int in [5, 10, GameConfig.victory_wave]:
			if wave == GameConfig.victory_wave:
				_wm.hidden_wave = WaveManager.HiddenWave.FIGHT
			_wm._spawn_boss(wave)
			var boss := _wm._boss_instance as BossEnemy
			boss.set_physics_process(false)
			await get_tree().process_frame
			EventBus.state_changed.emit(&"BOSS_COMBAT", &"BOSS_INTRO")
			row[boss.data.id] = _loss(commander, boss)
			row["%s on the Fortress" % boss.data.id] = _loss(fortress, boss)
			boss.is_enraged = true
			row["enraged %s" % boss.data.id] = _loss(commander, boss)
		rates[id] = row
		commander.free()
		fortress.free()
		await _teardown()
	var soft: Dictionary = rates[&"campaign"]
	var plain: Dictionary = rates[&"endless"]
	assert_true(soft.has(&"necromancer") and soft.size() == plain.size() and soft.size() == 20, "Three bosses and ten units struck (%d hits)" % soft.size())
	for key: Variant in soft:
		var want := 1.0
		if key in SOFTER_UNITS or key is String and key == "arrow of a dead archer":
			want = 0.6
		elif key in [&"bulwark", &"skeletal_centipede"]:
			want = 0.7
		assert_true(plain[key] > 0 and absf(float(soft[key]) / plain[key] - want) < 0.01, "%s: x%.1f of its plain hit (%d of %d)" % [key, want, soft[key], plain[key]])


func _loss(target: Node3D, from: Enemy) -> int:
	return _loss_to(target, DamageInfo.new(1000, Enums.DamageType.PHYSICAL, from))


func _loss_to(target: Node3D, info: DamageInfo) -> int:
	var health := target.get(&"health") as HealthComponent
	health.max_hp = 100000
	health.hp = 100000
	target.call(&"take_damage", info)
	return 100000 - health.hp


func test_commander_fall() -> void:
	print("\n[CASE] test_commander_fall")
	for row: Array in [[&"campaign", 0.05], [&"endless", GameConfig.revive_fortress_cost_pct], [&"nightmare", GameConfig.revive_fortress_cost_pct]]:
		await _setup(row[0])
		var fortress := (load("res://entities/fortress/fortress.tscn") as PackedScene).instantiate() as Fortress
		add_child(fortress)
		var commander := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate() as Node3D
		add_child(commander)
		await get_tree().process_frame
		var before := fortress.health.hp
		commander.is_dead = true
		commander.revive_state._on_commander_died()
		assert_true(before - fortress.health.hp == roundi(fortress.health.max_hp * float(row[1])), "%s: a fall costs the Fortress %s of its max HP" % row)
		commander.free()
		fortress.free()
		await _teardown()


func test_how_a_won_run_ends() -> void:
	print("\n[CASE] test_how_a_won_run_ends")
	var won := [0]
	var on_victory := func(_w: int, _s: Dictionary) -> void: won[0] += 1
	EventBus.run_victory.connect(on_victory)
	for id: StringName in [&"campaign", &"nightmare", &"endless"]:
		_fresh_save()
		won[0] = 0
		await _setup(id)
		_rs.waves_cleared = GameConfig.victory_wave
		_wm.hidden_wave = WaveManager.HiddenWave.FIGHT
		_wm._finish_hidden_wave()
		await get_tree().process_frame
		if id == &"endless":
			assert_true(_rs.ended.is_empty() and won[0] == 1, "Endless goes on behind the victory panel")
		else:
			assert_true(_rs.ended == [GameState.VICTORY] and won[0] == 0 and not _wm._can_call_next_wave(), "%s is over once the hidden boss falls" % id)
		assert_true(bool(SaveManager.get_section(SaveManager.FLAGS)["campaign_done"]) == (id == &"campaign"), "%s: only the campaign opens the other modes" % id)
		await _teardown()
	EventBus.run_victory.disconnect(on_victory)
	var screen := (load("res://ui/screens/run_end.tscn") as PackedScene).instantiate()
	add_child(screen)
	screen.show_summary(GameState.VICTORY, {"run_result": &"SURVIVED", "wave_index": 30, "waves_cleared": 30, "run_elapsed": 60.0}, -1)
	assert_true(screen._result.text == tr("victory.title") and screen.get_rank() == RunRank.victory_rank(60.0), "RunEnd shows the win, ranked by its time")
	screen.free()
#endregion


## Closes the dialogs and the notices still waiting behind them, which open one after the other; the menu
## takes no press while one is up.
func _close_dialogs() -> void:
	var quiet_frames := 0
	for i in 120:
		if ScreenManager.has_dialog():
			ScreenManager.close_all_dialogs()
			quiet_frames = 0
		await get_tree().process_frame
		quiet_frames += 1
		if quiet_frames > 5 and not ScreenManager.has_dialog():
			return


func test_mode_page() -> void:
	print("\n[CASE] test_mode_page")
	# The settled run of an earlier case left its notice on screen.
	await _close_dialogs()
	_fresh_save()
	SaveManager.mark_beginner_done()
	var menu := (load("res://ui/screens/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	assert_true(menu._rows.slice(0, 2) == [menu._play, menu._coop] and menu._coop not in menu._mode_rows, "Playing with others stands right under playing alone")
	menu._play.pressed.emit()
	assert_true(menu._mode_page.visible and not menu._menu_page.visible and menu._campaign.has_focus(), "Play opens the mode page")
	assert_true(not menu._campaign._dimmed and menu._endless._dimmed and menu._nightmare._dimmed, "The locked modes are dim")
	menu._endless.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(ScreenManager.has_dialog() and not menu._leaving_menu, "A locked mode only says what opens it")
	await _close_dialogs()
	RunLoader.mode_id = GameModeData.ENDLESS
	menu._campaign.pressed.emit()
	assert_true(menu._map_page.visible and not menu._mode_page.visible and menu._citadel_map.has_focus(), "The campaign opens the list of its maps")
	assert_true(menu._map_rows == [menu._citadel_map, menu._cave, menu._inferno_map, menu._dark_point_map, menu._map_back], "The maps stand in story order")
	assert_true(not menu._citadel_map._dimmed and menu._cave._dimmed and menu._inferno_map._dimmed and menu._dark_point_map._dimmed, "The later maps are dim until the first one is won")
	menu._dark_point_map.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(ScreenManager.has_dialog() and RunLoader.mode_id == GameModeData.ENDLESS, "Pressed, it only says what opens it")
	await _close_dialogs()
	menu._citadel_map.pressed.emit()
	await get_tree().process_frame
	# The menu is not the running screen here, so no run starts.
	assert_true(not ScreenManager.has_dialog() and RunLoader.mode_id == GameModeData.CAMPAIGN, "The campaign starts with no question about the tutorial")
	SaveManager.mark_campaign_done()
	menu._refresh_mode_locks()
	menu._cave.pressed.emit()
	assert_true(not menu._cave._dimmed and RunLoader.mode_id == GameModeData.CAVE and RunLoader.scene_path() == RunLoader.CAVE_SCENE, "The first map won, the ice map starts on its own scene")
	menu._inferno_map.pressed.emit()
	assert_true(not menu._inferno_map._dimmed and RunLoader.mode_id == GameModeData.INFERNO and RunLoader.scene_path() == RunLoader.INFERNO_SCENE
			and RunLoader.is_run_scene(RunLoader.INFERNO_SCENE), "The first map won, the inferno starts on its own scene")
	assert_true(RunLoader.opening_path(RunLoader.scene_path()) == "res://levels/inferno/comic/inferno_intro.tscn", "behind its comic")
	menu._dark_point_map.pressed.emit()
	assert_true(not menu._dark_point_map._dimmed and RunLoader.mode_id == GameModeData.DARK_POINT, "The first map won, the dark point starts")
	assert_true(RunLoader.scene_path() == RunLoader.DARK_POINT_SCENE, "on its own scene, Play again too")
	RunLoader.mode_id = GameModeData.CAMPAIGN
	assert_true(RunLoader.scene_path() == RunLoader.RUN_SCENE, "The other modes stay on the citadel")
	menu.go_back()
	assert_true(menu._mode_page.visible and menu._campaign.has_focus(), "Back returns to the modes")
	menu.go_back()
	assert_true(menu._menu_page.visible and menu._play.has_focus(), "Back returns to the menu")
	menu.queue_free()
	await get_tree().process_frame
