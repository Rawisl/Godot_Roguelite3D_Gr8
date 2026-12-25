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
	await test_rampage_damage()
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
	for id in [&"frost", &"chain_lightning", &"burn", &"rampage"]:
		assert_true(is_equal_approx(_weapon(id).range_mult, 1.0), "%s: range x1.0" % id)
	var frost := _weapon(&"frost")
	assert_true(frost.effect_id == &"slow" and is_equal_approx(frost.get_param(&"frost_slow_pct"), 0.2) and is_equal_approx(frost.get_param(&"frost_duration"), 3.0), "frost: slow 20% for 3 s")
	var chain := _weapon(&"chain_lightning")
	assert_true(chain.effect_id == &"chain" and is_equal_approx(chain.get_param(&"chain_damage_pct"), 0.2) and chain.get_param(&"chain_max_targets") == 3.0
		and chain.get_param(&"chain_radius") == 2.0 and chain.get_param(&"chain_cooldown") == 5.0, "chain_lightning: 20%, 3 targets, 2 m, 5 s")
	var burn := _weapon(&"burn")
	assert_true(burn.effect_id == &"burn" and is_equal_approx(burn.get_param(&"burn_total_pct"), 0.5) and burn.get_param(&"burn_duration") == 5.0, "burn: 50% over 5 s")
	var rampage := _weapon(&"rampage")
	assert_true(rampage.effect_id == &"rampage" and is_equal_approx(rampage.get_param(&"rampage_hp_hi"), 0.8) and is_equal_approx(rampage.get_param(&"rampage_hp_mid"), 0.5)
		and is_equal_approx(rampage.get_param(&"rampage_hp_lo"), 0.3) and is_equal_approx(rampage.get_param(&"rampage_bonus_hi"), 0.1)
		and is_equal_approx(rampage.get_param(&"rampage_bonus_mid"), 0.25) and is_equal_approx(rampage.get_param(&"rampage_bonus_lo"), 0.5), "rampage: tiers 0.8 / 0.5 / 0.3, bonuses 0.10 / 0.25 / 0.50")
	assert_true(is_equal_approx(_weapon(&"swift").get_param(&"swift_attack_speed_mult"), 1.5), "swift: attack speed x1.5")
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
	var base_strike_delay: float = commander._strike_timer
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
	assert_true(is_equal_approx(commander._attack_timer, first_hit_share / 1.5 * commander.stats.attack_interval), "Swift starts an attack with the base interval over 1.5")
	assert_true(is_equal_approx(commander._strike_timer, base_strike_delay / 1.5), "Swift moves the strike earlier in proportion to the interval")
	assert_true(base_animation_speed > 0.0 and is_equal_approx(animator.get_playing_speed(), base_animation_speed * 1.5), "Swift plays the sword animation at 1.5x speed")
	commander._end_attack()
	assert_true(is_equal_approx(commander._combo_reset_timer, 0.75), "Swift keeps the 0.75 s combo window")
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
	assert_true(is_equal_approx(commander.get_stat(&"attack_interval", 0.45), commander.stats.attack_interval / 1.5), "new commander starts with the Swift attack interval")
	commander.free()
	run_state.free()


## A damage value of a skill in points, before Sharpness (0.24), Mastery (0.12) and Rampage.
func _skill_raw(skill_id: StringName, key: StringName, commander: Node) -> float:
	var data := load("res://data/skills/%s.tres" % skill_id) as SkillData
	return data.get_value(key, 1) * DamageInfo.skill_base_damage(commander) / 100.0


## What a hit of a skill takes off with Sharpness and Mastery (1 + 0.24 + 0.12); the weapon in hand adds its own on top.
func _skill_points(skill_id: StringName, commander: Node) -> int:
	var data := load("res://data/skills/%s.tres" % skill_id) as SkillData
	return DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.36, data.damage_type, commander, Vector3.RIGHT).amount


func test_rampage_damage() -> void:
	print("\n[GROUP 6] Rampage uses the commander's HP when damage lands")
	var run_state := _new_run_state()
	var commander := _new_commander()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	run_state.grant_weapon(&"rampage")
	assert_true(run_state.equip_weapon(&"rampage"), "Rampage equips in PREP")
	EventBus.reward_picked.emit(&"sharpness", &"PASSIVE", 3)
	EventBus.reward_picked.emit(&"mastery", &"STAT", 1)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	var health: HealthComponent = commander.health
	for tier in [[90, 0.0], [81, 0.0], [80, 0.10], [70, 0.10], [51, 0.10], [50, 0.25], [40, 0.25], [31, 0.25], [30, 0.50]]:
		health.hp = tier[0]
		assert_true(is_equal_approx(commander.get_sword_dealt_mult(), 1.24 + tier[1]),
			"at %d HP Rampage adds %.2f to Sharpness" % tier)
	health.heal_fractional(0.5)
	assert_true(is_equal_approx(commander.get_sword_dealt_mult(), 1.49), "fractional healing over 30% moves Rampage to the middle tier")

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
	health.hp = 80
	commander._start_attack(1)
	health.hp = 40
	commander._execute_sword_strike(1)
	commander._end_attack()
	assert_true(before - target.health.hp == 30, "sword strike uses HP at impact with additive Sharpness and Rampage")

	var runner: SkillRunner = commander.skill_runner
	var whirlwind := runner.set_skill_level(&"whirlwind", 1)
	var sword_wave := runner.set_skill_level(&"sword_wave", 1)
	var firebomb := runner.set_skill_level(&"firebomb", 1)
	before = target.health.hp
	runner.activate(whirlwind)
	assert_true(absi(before - target.health.hp - _skill_points(&"whirlwind", commander)) <= 1, "Whirlwind gets Sharpness, Mastery and Rampage additively")
	before = target.health.hp
	runner.activate(sword_wave)
	_fly_waves(commander)
	assert_true(absi(before - target.health.hp - _skill_points(&"sword_wave", commander)) <= 1, "Sword Wave gets Sharpness, Mastery and Rampage additively")

	health.hp = 90
	commander.aim_point = target.global_position
	runner.activate(firebomb)
	var zone := get_node_or_null("FirebombZone") as FirebombZone
	assert_true(zone != null, "Firebomb creates a burning zone")
	if zone != null:
		before = target.health.hp
		health.hp = 30
		zone.tick(1.0)
		var burn := _skill_raw(&"firebomb", &"dps", commander)
		assert_true(before - target.health.hp == floori(burn * 1.86), "first Firebomb tick uses HP after casting")
		before = target.health.hp
		health.hp = 90
		zone.tick(1.0)
		assert_true(before - target.health.hp == floori(burn * 1.86 + burn * 1.36) - floori(burn * 1.86), "second Firebomb tick reads the new HP and carries fractional damage")
		zone.free()

	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	health.hp = 30
	run_state.weapon_swap_cd = 0.0
	assert_true(run_state.equip_weapon(&"sword_base"), "base sword can replace Rampage")
	assert_true(is_equal_approx(commander.get_sword_dealt_mult(), 1.24), "unequipping Rampage clears its bonus and keeps Sharpness")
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
