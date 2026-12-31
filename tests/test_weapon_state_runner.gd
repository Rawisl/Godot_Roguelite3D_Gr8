extends Node
## Runner for weapon data, equipment and combat modifiers.
## Prints PASS/FAIL then quits.

const WEAPON_IDS: Array[StringName] = [&"sword_base", &"frost", &"chain_lightning", &"burn", &"rampage", &"swift"]

var passes: int = 0
var fails: int = 0
var _equipped: Array[StringName] = []


func _ready() -> void:
	print("\n=======================================================")
	print("          WEAPON STATE VERIFICATION                     ")
	print("=======================================================")

	EventBus.weapon_equipped.connect(func(id: StringName) -> void: _equipped.append(id))

	test_weapon_data()
	test_start_of_run()
	await test_equip_in_prep()
	test_equip_refused()
	await test_late_commander()
	await test_demon_sword_damage()
	test_swords_balanced()
	await test_swords_strike_harder()
	test_weapon_lookup_outside_tree()
	test_weapon_model_swap()
	await test_chain_uses_hurt_box_radius()

	print("=======================================================")
	print("WEAPON STATE TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _new_run_state() -> RunState:
	var run_state := RunState.new()
	add_child(run_state)
	return run_state


func _new_commander() -> CharacterBody3D:
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.set_physics_process(false)
	return commander


## Seconds from a swing to the next and from the last blow to the next swing with the attack held, measured in the game,
## and the swings before the last blow. Ma Kiếm's comes once its rage is full.
const RHYTHM: Dictionary[StringName, Array] = {&"sword_base": [0.41, 1.12, 6], &"frost": [0.58, 1.62, 4],
		&"chain_lightning": [0.41, 1.12, 4], &"burn": [0.41, 1.12, 4], &"rampage": [0.41, 1.12, 50], &"swift": [0.33, 1.13, 4]}


## Damage a second of the blows alone on one enemy, in shares of the Attack.
func _blows_a_second(id: StringName) -> float:
	var stats := load("res://data/config/commander_stats.tres") as CharacterStats
	var beat: Array = RHYTHM[id]
	var swings := float(beat[2]) * stats.attack_pct_hit1 / 100.0 * _weapon(id).get_param(&"swing_mult", 1.0)
	return (swings + stats.attack_pct_hit3 / 100.0 * _weapon(id).get_param(&"last_blow_mult", 1.0)) / (float(beat[2]) * beat[0] + beat[1])


func test_swords_balanced() -> void:
	print("\n[GROUP 6b] The swords of the bosses against the plain one")
	for id in WEAPON_IDS.slice(1):
		var weapon := _weapon(id)
		var least := 1.0 if id == &"rampage" else 1.5
		assert_true(weapon.get_param(&"swing_mult") >= least and weapon.get_param(&"last_blow_mult") >= 2.5, "%s: swings at least %.1f times as hard, its last blow 2.5 times" % [id, least])
		var own := roundi(weapon.get_param(&"combo_swings", 6.0))
		assert_true(id == &"rampage" or own == RHYTHM[id][2], "%s: %d swings before the last blow" % [id, own])
	assert_true(_weapon(&"swift").get_param(&"swing_mult") < _weapon(&"frost").get_param(&"swing_mult"), "The twin blades swing faster than the ice sword and softer")
	assert_true(_weapon(&"burn").get_param(&"swing_mult") < _weapon(&"frost").get_param(&"swing_mult"), "The slowest sword hits hardest")
	var strong := _blows_a_second(&"chain_lightning")
	for id: StringName in RHYTHM:
		if id == &"sword_base":
			continue
		# The cold of the ice sword's last blow makes up for what its swings lack against the twin blades.
		var want: float = strong * {&"frost": 0.8, &"swift": 0.86, &"rampage": 0.545}.get(id, 1.0)
		assert_true(absf(_blows_a_second(id) / want - 1.0) < 0.02, "%s: %.2f times the Attack a second (want %.2f)" % [id, _blows_a_second(id), want])


func test_swords_strike_harder() -> void:
	print("\n[GROUP 6c] What a blow carries")
	var commander := _new_commander()
	await get_tree().process_frame
	var target := preload("res://entities/enemy/grunt.tscn").instantiate() as Enemy
	target.position = Vector3(1.2, 0, 0)
	add_child(target)
	target.set_physics_process(false)
	target.spawn_grace = false
	target.health.max_hp = 100000
	target.health.hp = 100000
	commander.aim_dir = Vector3.RIGHT
	await get_tree().physics_frame
	await get_tree().physics_frame
	var raws: Array[float] = []
	target.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void:
		if not info.is_weapon_effect:
			raws.append(info.raw))
	for id in WEAPON_IDS:
		commander._apply_weapon(id)
		var weapon := _weapon(id)
		# The first half of a blow of Ma Kiếm; the other one counts as an effect.
		var half := 1.0 - weapon.get_param(&"magic_share")
		for hit: int in [1, 7]:
			raws.clear()
			commander._attack_strike_dir = Vector3.RIGHT
			commander._execute_sword_strike(hit)
			var share: float = commander._attack_pct(hit) / 100.0 * weapon.get_param(&"last_blow_mult" if hit == 7 else &"swing_mult", 1.0)
			assert_true(raws.size() == 1 and is_equal_approx(raws[0], commander.get_attack() * share * half), "%s: %s does %d%% of the Attack" % [id, "the last blow" if hit == 7 else "a swing", roundi(share * 100.0)])
	target.free()
	commander.free()


func _weapon(id: StringName) -> WeaponData:
	return load("res://data/weapons/%s.tres" % id) as WeaponData


func test_weapon_data() -> void:
	print("\n[GROUP 1] WeaponData files")
	for id in WEAPON_IDS:
		var weapon := _weapon(id)
		assert_true(weapon != null and weapon.id == id, "%s loads with its id" % id)
		assert_true(weapon != null and weapon.name_key == StringName("weapon.%s.name" % id), "%s has a name key" % id)
		TranslationServer.set_locale("vi")
		assert_true(weapon != null and tr(weapon.name_key) != String(weapon.name_key), "%s name is translated" % id)
	assert_true(_weapon(&"sword_base").effect_id == &"none" and is_equal_approx(_weapon(&"sword_base").range_mult, 1.0), "sword_base: no effect, range x1.0")
	assert_true(is_equal_approx(_weapon(&"swift").range_mult, 0.7), "swift: range x0.7")
	for id in [&"chain_lightning", &"burn", &"rampage"]:
		assert_true(is_equal_approx(_weapon(id).range_mult, 1.0), "%s: range x1.0" % id)
	assert_true(is_equal_approx(_weapon(&"frost").range_mult, 1.35), "frost: a greatsword, range x1.35")
	var frost := _weapon(&"frost")
	assert_true(frost.effect_id == &"slow" and is_equal_approx(frost.get_param(&"frost_slow_pct"), 0.2) and is_equal_approx(frost.get_param(&"frost_duration"), 3.0), "frost: slow 20% for 3 s")
	var chain := _weapon(&"chain_lightning")
	assert_true(chain.effect_id == &"chain" and is_equal_approx(chain.get_param(&"chain_damage_pct"), 0.2) and chain.get_param(&"chain_max_targets") == 3.0
		and chain.get_param(&"chain_radius") == 2.0, "chain_lightning: 20%, 3 targets, 2 m")
	var burn := _weapon(&"burn")
	assert_true(burn.effect_id == &"burn" and is_equal_approx(burn.get_param(&"burn_total_pct"), 2.5) and burn.get_param(&"burn_duration") == 3.0, "burn: 250% over 3 s")
	var rampage := _weapon(&"rampage")
	assert_true(rampage.effect_id == &"rampage" and is_equal_approx(rampage.get_param(&"magic_share"), 0.5) and is_equal_approx(rampage.get_param(&"turn_chance"), 0.01)
		and rampage.get_param(&"rage_max") == 50.0 and rampage.get_param(&"ally_count") == 10.0 and rampage.get_param(&"ally_time") == 10.0 and rampage.get_param(&"boss_chance") == 0.5
		and rampage.get_param(&"ally_blast_radius") == 2.5 and rampage.get_param(&"ally_blast_mult") == 3.0
		and rampage.get_param(&"wear_mult") == 2.0, "rampage: half magic, 1% to turn, 10 allies for 10 s at 50 rage that end with a blast, wears twice as fast")
	assert_true(is_equal_approx(_weapon(&"swift").get_param(&"swift_attack_speed_mult"), 1.3), "swift: attack speed x1.3")
	assert_true(is_equal_approx(frost.get_param(&"missing", 7.0), 7.0) and frost.get_param(&"missing") == 0.0, "get_param falls back to the default")


func test_start_of_run() -> void:
	print("\n[GROUP 2] A run starts with the base sword only")
	var run_state := _new_run_state()
	assert_true(RunState.BASE_WEAPON == &"sword_base", "BASE_WEAPON is sword_base")
	assert_true(run_state.owned_weapons == [&"sword_base"], "owned_weapons = [sword_base]")
	assert_true(run_state.equipped_weapon == &"sword_base", "equipped_weapon = sword_base")
	assert_true(run_state.get_current_state() == &"PREP", "no state received yet counts as PREP")
	assert_true(not run_state.grant_weapon(&"sword_base") and not run_state.grant_weapon(&""), "an owned or empty id is not granted")
	assert_true(run_state.grant_weapon(&"swift") and run_state.owned_weapons == [&"sword_base", &"swift"], "swift is granted")
	assert_true(not run_state.grant_weapon(&"swift") and run_state.owned_weapons.size() == 2, "granting twice adds nothing")
	run_state.equipped_weapon = &"swift"
	var config := RunConfig.new()
	run_state.init_from_config(config)
	assert_true(run_state.owned_weapons == [&"sword_base"] and run_state.equipped_weapon == &"sword_base", "init_from_config puts the run back to the base sword only")
	run_state.free()


func test_weapon_lookup_outside_tree() -> void:
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	assert_true(commander._weapon_group_node(&"weapon_mount") == null, "weapon mount lookup outside SceneTree returns null")
	commander._swap_weapon_model(null)
	assert_true(commander._weapon_model == null, "model fallback outside SceneTree completes without a model")
	commander.free()


func test_weapon_model_swap() -> void:
	var commander := _new_commander()
	var mount: Node3D = commander._weapon_group_node(&"weapon_mount")
	var default_model: Node3D = commander._weapon_group_node(&"weapon_default_model")
	if mount == null or default_model == null:
		print("  [SKIP] Art model has no weapon mount groups; using an isolated mount fixture")
		mount = Node3D.new()
		mount.add_to_group(&"weapon_mount")
		commander.add_child(mount)
		default_model = Node3D.new()
		default_model.add_to_group(&"weapon_default_model")
		mount.add_child(default_model)
	var model := Node3D.new()
	model.name = "TestWeaponModel"
	var packed := PackedScene.new()
	assert_true(packed.pack(model) == OK, "test weapon model packs")
	model.free()
	var swift := _weapon(&"swift")
	var saved_model := swift.model
	swift.model = packed
	commander._apply_weapon(&"swift")
	var first: Node = commander._weapon_model
	assert_true(first != null and first.get_parent() == mount and not default_model.visible, "equipping a model mounts it and hides the default sword")
	commander._apply_weapon(&"swift")
	assert_true(not is_instance_valid(first) and commander._weapon_model != null, "equipping again frees the old instance")
	var second: Node = commander._weapon_model
	commander._apply_weapon(&"sword_base")
	assert_true(not is_instance_valid(second) and commander._weapon_model == null and default_model.visible, "an empty model restores the default sword")
	swift.model = saved_model
	commander.free()


func test_equip_in_prep() -> void:
	print("\n[GROUP 3] Equip in PREP changes the sword range")
	var run_state := _new_run_state()
	var commander := _new_commander()
	await get_tree().process_frame
	commander._query_sword_hits(commander.get_stat(&"sword_range", 2.2), 120.0, 0)
	var base_reach: float = commander._sword_prism_keys[0].x
	var animator := commander.get("_anim_player") as AnimationPlayer
	var input_buffer: float = commander._cmd_input.buffer_time
	commander._start_attack(1)
	var base_animation_speed := animator.get_playing_speed()
	var base_swing: Animation = animator.get_animation(animator.current_animation)
	var base_length := base_swing.length
	commander._end_attack()
	assert_true(is_equal_approx(commander.get_stat(&"sword_range", 2.2), 2.2), "base sword range 2.2 m")
	run_state.grant_weapon(&"swift")
	_equipped.clear()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(run_state.equip_weapon(&"swift"), "swift equips in PREP")
	assert_true(run_state.equipped_weapon == &"swift" and _equipped == [&"swift"], "equipped_weapon changed and weapon_equipped sent once")
	assert_true(is_equal_approx(commander.get_stat(&"sword_range", 2.2), 2.2 * 0.7), "sword range is 2.2 x 0.7")
	commander._query_sword_hits(commander.get_stat(&"sword_range", 2.2), 120.0, 0)
	assert_true(is_equal_approx(commander._sword_prism_keys[0].x, 2.2 * 0.7), "sword prism is rebuilt for the new range")
	assert_true(is_equal_approx((commander.get("stats") as CharacterStats).sword_range, 2.2), "CharacterStats is not written to")
	# The first swing is cut a little short so the second follows sooner.
	var first_hit_share: float = 1.0 - commander.stats.combo_hit1_time_cut / commander.stats.attack_interval
	commander._start_attack(1)
	assert_true(is_equal_approx(commander._attack_timer, first_hit_share / 1.3 * commander.stats.attack_interval), "Swift starts an attack with the base interval over 1.3")
	# The two blades have swings of their own, each with the moment its blade meets the enemy.
	var own := animator.get_animation(animator.current_animation)
	assert_true(own != base_swing and is_equal_approx(commander._strike_timer, float(own.get_meta(&"contact")) / animator.get_playing_speed()), "Swift strikes when its own swing meets the enemy")
	assert_true(base_animation_speed > 0.0 and is_equal_approx(animator.get_playing_speed() / own.length, base_animation_speed / base_length * 1.3), "Swift plays its swing in 1/1.3 of the time")
	commander._end_attack()
	assert_true(is_equal_approx(commander._combo_reset_timer, commander.stats.combo_window), "Swift keeps the combo window")
	assert_true(is_equal_approx(commander._cmd_input.buffer_time, input_buffer), "Swift keeps the input buffer")

	run_state.weapon_swap_cd = 0.0
	assert_true(run_state.equip_weapon(&"sword_base"), "the base sword can be picked again after the cooldown")
	assert_true(is_equal_approx(commander.get_stat(&"sword_range", 2.2), 2.2), "range is back to 2.2 m")
	commander._query_sword_hits(commander.get_stat(&"sword_range", 2.2), 120.0, 0)
	assert_true(is_equal_approx(commander._sword_prism_keys[0].x, base_reach), "sword prism is back to the base range")
	assert_true(_equipped == [&"swift", &"sword_base"], "each equip sent weapon_equipped")
	commander._start_attack(1)
	assert_true(is_equal_approx(commander._attack_timer, first_hit_share * commander.stats.attack_interval), "base sword restores the attack interval")
	assert_true(is_equal_approx(animator.get_playing_speed(), base_animation_speed), "base sword restores the sword animation speed")
	commander.free()
	run_state.free()


func test_equip_refused() -> void:
	print("\n[GROUP 4] Equip in any wave state; refused in the boss intro and for weapons not owned")
	var run_state := _new_run_state()
	run_state.grant_weapon(&"swift")
	for state in [&"COMBAT", &"HAZARD_TRIAL", &"BOSS_COMBAT", &"SUMMARY", &"REWARD_PICK"]:
		EventBus.state_changed.emit(state, GameState.wave_state)
		run_state.weapon_swap_cd = 0.0
		run_state.equipped_weapon = &"sword_base"
		_equipped.clear()
		assert_true(run_state.equip_weapon(&"swift") and _equipped == [&"swift"], "%s: equips" % state)
	run_state.weapon_swap_cd = 0.0
	run_state.equipped_weapon = &"sword_base"
	EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)
	_equipped.clear()
	assert_true(not run_state.equip_weapon(&"swift"), "BOSS_INTRO: refused")
	assert_true(_equipped.is_empty() and run_state.equipped_weapon == &"sword_base", "BOSS_INTRO: no signal, weapon unchanged")
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_equipped.clear()
	assert_true(not run_state.equip_weapon(&"frost"), "a weapon that is not owned is refused")
	assert_true(_equipped.is_empty() and run_state.equipped_weapon == &"sword_base", "no signal for it either")
	assert_true(run_state.equip_weapon(&"swift"), "out of the intro the equip works")
	assert_true(not run_state.equip_weapon(&"sword_base"), "a second change during the cooldown is refused")

	run_state.weapon_swap_cd = 0.0
	run_state.end_run(&"ABANDONED")
	_equipped.clear()
	assert_true(not run_state.equip_weapon(&"sword_base"), "after the run has ended the equip is refused")
	assert_true(_equipped.is_empty() and run_state.equipped_weapon == &"swift", "no signal, weapon unchanged")
	run_state.free()


func test_late_commander() -> void:
	print("\n[GROUP 5] A commander that appears later takes the equipped weapon")
	var run_state := _new_run_state()
	run_state.grant_weapon(&"swift")
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	run_state.equip_weapon(&"swift")
	var commander := _new_commander()
	await get_tree().process_frame
	assert_true(is_equal_approx(commander.get_stat(&"sword_range", 2.2), 2.2 * 0.7), "new commander starts with the swift range")
	assert_true(is_equal_approx(commander.get_stat(&"attack_interval", 0.45), commander.stats.attack_interval / 1.3), "new commander starts with the Swift attack interval")
	commander.free()
	run_state.free()


func test_demon_sword_damage() -> void:
	print("\n[GROUP 6] Ma Kiếm does the same damage at any HP; Sharpness and Mastery add up")
	var run_state := _new_run_state()
	var commander := _new_commander()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	run_state.grant_weapon(&"rampage")
	assert_true(run_state.equip_weapon(&"rampage"), "Ma Kiếm equips in PREP")
	EventBus.reward_picked.emit(&"sharpness", &"PASSIVE", 3)
	EventBus.reward_picked.emit(&"mastery", &"STAT", 1)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	var health: HealthComponent = commander.health
	for hp in [90, 50, 20]:
		health.hp = hp
		assert_true(is_equal_approx(commander.get_sword_dealt_mult(), 1.24), "at %d HP it is Sharpness alone" % hp)

	var target := preload("res://entities/enemy/grunt.tscn").instantiate() as Enemy
	target.position = Vector3(1.2, 0, 0)
	add_child(target)
	target.set_physics_process(false)
	target.spawn_grace = false
	target.health.max_hp = 500
	target.health.hp = 500
	commander.aim_dir = Vector3.RIGHT
	await get_tree().physics_frame
	await get_tree().physics_frame
	var before := target.health.hp
	commander._start_attack(1)
	commander._execute_sword_strike(1)
	commander._end_attack()
	var raw: float = commander.get_attack()
	var swing := 1.24 * _weapon(&"rampage").get_param(&"swing_mult")
	assert_true(absi(before - target.health.hp - roundi(raw * swing)) <= 1, "both halves of a swing together do the sword's damage with Sharpness (%d of %.1f)" % [before - target.health.hp, raw * swing])

	var runner: SkillRunner = commander.skill_runner
	var whirlwind := runner.set_skill_level(&"whirlwind", 1)
	var sword_wave := runner.set_skill_level(&"sword_wave", 1)
	var firebomb := runner.set_skill_level(&"firebomb", 1)
	before = target.health.hp
	runner.activate(whirlwind)
	# Percent of the base damage 20, with 24% of Sharpness and 12% of Mastery.
	var share := func(id: StringName, key: StringName) -> int:
		return roundi((load("res://data/skills/%s.tres" % id) as SkillData).values[key][0] / 100.0 * 20.0 * 1.36)
	assert_true(before - target.health.hp == share.call(&"whirlwind", &"damage"), "Whirlwind gets Sharpness and Mastery additively")
	before = target.health.hp
	runner.activate(sword_wave)
	_fly_waves(commander)
	assert_true(before - target.health.hp == share.call(&"sword_wave", &"damage"), "Sword Wave gets Sharpness and Mastery additively")

	commander.aim_point = target.global_position
	runner.activate(firebomb)
	var zone := get_node_or_null("FirebombZone") as FirebombZone
	assert_true(zone != null, "Firebomb creates a burning zone")
	if zone != null:
		var burn: float = (load("res://data/skills/firebomb.tres") as SkillData).values[&"dps"][0] / 100.0 * 20.0 * 1.36
		for tick in 2:
			before = target.health.hp
			zone.tick(1.0)
			assert_true(before - target.health.hp == floori(burn * (tick + 1)) - floori(burn * tick), "so does each tick of Firebomb, which carries what is left of a point")
		zone.free()

	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	run_state.weapon_swap_cd = 0.0
	assert_true(run_state.equip_weapon(&"sword_base"), "base sword can replace it")
	assert_true(is_equal_approx(commander.get_sword_dealt_mult(), 1.24), "and Sharpness stays")
	target.free()
	commander.free()
	run_state.free()


func test_chain_uses_hurt_box_radius() -> void:
	print("
[GROUP 7] Chain lightning jumps to enemies whose hurt box is inside the radius")
	var run_state := _new_run_state()
	var commander := _new_commander()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	run_state.grant_weapon(&"chain_lightning")
	assert_true(run_state.equip_weapon(&"chain_lightning"), "chain lightning equips in PREP")
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	var grunt_scene := preload("res://entities/enemy/grunt.tscn")
	var grunts: Array[Enemy] = []
	# First enemy is the struck one; the second is close enough; the third is just out of the radius.
	for x in [0.0, 1.5, 6.0]:
		var g := grunt_scene.instantiate() as Enemy
		g.position = Vector3(x, 0, 0)
		add_child(g)
		g.set_physics_process(false)
		g.spawn_grace = false
		g.is_in_spawn_zone = false
		g.health.max_hp = 500
		g.health.hp = 500
		grunts.append(g)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var info := DamageInfo.outgoing(10.0, 1.0, Enums.DamageType.PHYSICAL, commander)
	commander.on_weapon_hit(grunts[0], info)
	assert_true(grunts[0].health.hp < 500, "the struck enemy takes the bolt")
	assert_true(grunts[1].health.hp < 500, "an enemy 1.5 m away is chained")
	assert_true(grunts[2].health.hp == 500, "an enemy 6 m away is not chained")
	for g in grunts:
		g.free()
	commander.free()
	run_state.free()


## Flies every Sword Wave sweep beside caster on by seconds of game time.
func _fly_waves(caster: Node, seconds := 1.0) -> void:
	for node in caster.get_parent().get_children():
		if node is SwordWaveSkill.Sweep and not node.is_queued_for_deletion():
			node.tick(seconds)
