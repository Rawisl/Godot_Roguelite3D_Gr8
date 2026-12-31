extends Node
## Run headless: godot --headless res://tests/test_demon_sword_runner.tscn
## Ma Kiếm (id rampage) and the units it brings to the commander's side. Every kind of unit and every boss fights a
## few seconds as an ally against wild ones, and wild against allies, each pair on ground of its own (test_every_kind).
## After that the rules: who an ally is a foe of, how it ends, the sword's two blows, what it drinks, its rage, whom it
## calls up and whom it turns.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const RAMPAGE := preload("res://data/weapons/rampage.tres")
const GRUNT := "res://entities/enemy/grunt.tscn"
const ARENA := "res://entities/enemy/"
const CAVE := "res://levels/cave/enemies/units/"
## Kinds that shoot or need room start this far from the other side; the rest at NEAR.
const KINDS: Array[String] = [
	ARENA + "grunt", ARENA + "archer", ARENA + "assassin", ARENA + "brute", ARENA + "captain", ARENA + "knight",
	ARENA + "rider", ARENA + "sniper", ARENA + "suicide_squad", ARENA + "undead",
	CAVE + "bat", CAVE + "bomber", CAVE + "fallen_barbarian", CAVE + "frost_archer", CAVE + "frost_mage",
	CAVE + "haunted_armour", CAVE + "ice_bones", CAVE + "ice_giant", CAVE + "jade_guard", CAVE + "miner",
	CAVE + "slime", CAVE + "slime_medium", CAVE + "slime_small", CAVE + "snow_troll", CAVE + "spider", CAVE + "spider_rider",
]
const BOSSES: Array[String] = [
	ARENA + "bulwark", ARENA + "skeletal_centipede", ARENA + "necromancer/necromancer",
	CAVE + "ice_golem", CAVE + "cave_crystal", CAVE + "cave_shield", CAVE + "cave_priest", CAVE + "cave_jailer", CAVE + "cave_abyss",
]
const NEAR := 3.0
## Metres between two pairs: farther than anything reaches.
const APART := 60.0
const SECONDS := 9.0

var _passed := 0
var _failed := 0
var _run_state: RunState


func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 12, 10), Vector3.ZERO)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)
	print("\n[every kind, on both sides]")
	await test_every_kind()
	print("\n[an ally]")
	await test_sides()
	await test_time_runs_out()
	await test_blows_up()
	await test_turn()
	print("\n[the sword]")
	_run_state = RunState.new()
	add_child(_run_state)
	_run_state.add_to_group(&"run_state")
	await test_two_blows()
	await test_no_lightning()
	await test_rage_and_call()
	await test_wear()
	print("\n[who comes]")
	await test_who_comes()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _unit(path: String, at: Vector3, ally: bool, hp := 100000) -> Enemy:
	var unit := (load(path if path.ends_with(".tscn") else path + ".tscn") as PackedScene).instantiate() as Enemy
	if ally:
		HeroAlly.call_up(unit, self, at, 0.0, SECONDS)
	else:
		unit.position = at
		add_child(unit)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		unit.change_state(Enums.EnemyState.ADVANCE)
	if unit is BossEnemy:
		(unit as BossEnemy).max_core_hp = hp
		(unit as BossEnemy).current_core_hp = hp
	unit.health.max_hp = hp
	unit.health.hp = hp
	return unit


## Every kind as an ally against a wild grunt that stands still, and as a wild one against an ally that does. All at once,
## each pair far from the next, for as long as an ally lasts and a little more.
func test_every_kind() -> void:
	var commander := COMMANDER.instantiate() as CharacterBody3D
	commander.position = Vector3(0.0, 0.0, -400.0)
	add_child(commander)
	var pairs: Array[Dictionary] = []
	var all := KINDS + BOSSES
	for i in all.size():
		for ally: bool in [true, false]:
			# A wild bat only goes for towers, a wild brute only for the Fortress.
			if not ally and (all[i].ends_with("bat") or all[i].ends_with("brute")):
				continue
			var at := Vector3((i % 8) * APART, 0.0, (i / 8) * APART * 2.0 + (0.0 if ally else APART))
			var unit := _unit(all[i], at, ally)
			var other := _unit(GRUNT, at + Vector3(0.0, 0.0, NEAR), not ally)
			other.set_physics_process(false)
			# Its brain picks a move by chance: this one is sure to be tried.
			if unit is Necromancer:
				(unit as Necromancer).start_action(NecromancerBrain.STAFF_LASER)
			var pair := {"name": all[i].get_file(), "ally": ally, "unit": unit, "other": other, "lost": 0, "aimed": false, "id": unit.get_instance_id()}
			other.health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: pair["lost"] += amount)
			pairs.append(pair)
	var hero_hp: int = commander.health.hp
	var left := SECONDS + 1.6
	var ticks := 0
	while left > 0.0:
		await get_tree().physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
		ticks += 1
		if ticks % 30 == 0:
			# A wild one goes after an ally as it does after the commander: by chance, so here it is made to.
			for pair in pairs:
				if not pair["ally"] and is_instance_valid(pair["unit"]) and is_instance_valid(pair["other"]):
					pair["unit"].take_damage(DamageInfo.new(1, Enums.DamageType.PHYSICAL, pair["other"]))
					if not pair["unit"].is_boss():
						pair["unit"]._start_hero_chase()
		for pair in pairs:
			var unit: Variant = pair["unit"]
			if is_instance_valid(unit) and is_instance_valid(pair["other"]) and unit.current_target == pair["other"]:
				pair["aimed"] = true
	for pair in pairs:
		var side := "as an ally" if pair["ally"] else "against an ally"
		assert_true(pair["lost"] > 0, "%s %s hurts the other side (%d, aimed %s)" % [pair["name"], side, pair["lost"], pair["aimed"]])
		if pair["ally"]:
			assert_true(not is_instance_valid(pair["unit"]) or pair["unit"].is_dead, "%s is gone when its time is up" % pair["name"])
	assert_true(commander.health.hp == hero_hp, "no ally hurts the commander")
	assert_true(Enemy.allies.is_empty(), "no ally is left on the list")
	for node in get_children():
		if node is Enemy or node.is_in_group(&"enemy_skill_object") or node.is_in_group(&"poison_pool"):
			node.queue_free()
	commander.queue_free()
	await _wait(0.2)


func test_sides() -> void:
	var ally := _unit(GRUNT, Vector3.ZERO, true)
	var friend := _unit(GRUNT, Vector3(1.5, 0, 0), true)
	var wild := _unit(GRUNT, Vector3(3, 0, 0), false)
	# A wild one only chases by chance; here it always does, so the check is about whom it picks.
	wild._start_hero_chase()
	await _wait(0.1)
	assert_true(not ally.is_in_group(&"enemy") and ally.is_in_group(BattleSide.ALLY_GROUP), "an ally is no enemy to towers and skills")
	assert_true(BattleSide.is_foe(ally, false) and not BattleSide.is_foe(ally, true), "it is a foe of the wild ones only")
	var foes := BattleSide.foes(get_tree(), true)
	assert_true(foes.size() == 1 and foes[0] == wild, "the wild ones are its foes")
	# Units look for a target every so often, not each frame.
	for i in 120:
		if ally.current_target == wild and wild.current_target == friend:
			break
		await get_tree().physics_frame
	assert_true(ally.current_target == wild and wild.current_target == friend, "each goes for the nearest of the other side")
	assert_true(ally.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL, friend)) == 0, "allies do not hurt each other")
	assert_true(ally.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL, wild)) > 0, "a wild one hurts it")
	var mesh: GeometryInstance3D = HitReactionManager.body_meshes(ally)[0]
	assert_true(mesh.material_overlay == null and ShaderParams.get_param(mesh, &"is_ally") == true, "it wears the black green of its side")
	for unit: Enemy in [ally, friend, wild]:
		unit.queue_free()
	await _wait(0.1)


func test_time_runs_out() -> void:
	var told := [0]
	var count := func(_a: Variant, _b: Variant, _c: Variant, _d: Variant, _e: Variant, _f: Variant, _g: Variant, _h: Variant, _i: Variant) -> void: told[0] += 1
	EventBus.enemy_died.connect(count)
	var unit := (load(GRUNT) as PackedScene).instantiate() as Enemy
	HeroAlly.call_up(unit, self, Vector3.ZERO, 0.0, 0.5)
	var wild := _unit(GRUNT, Vector3(6, 0, 0), false)
	wild._start_hero_chase()
	await _wait(0.4)
	assert_true(not unit.is_dead and wild.current_target == unit, "it stands while it has time, and is somebody to fight")
	var full := unit.health.hp
	await _wait(0.35)
	assert_true(unit.health.hp < full and not unit.is_dead, "then its HP runs out")
	await _wait(0.6)
	assert_true(unit.is_dead and told[0] == 0, "and it falls, which is nobody's kill")
	assert_true(wild.current_target != unit, "nobody goes on fighting it")
	EventBus.enemy_died.disconnect(count)
	wild.queue_free()
	await _wait(0.1)


## Two allies armed the same way: one runs out of time, the other is struck down before.
func test_blows_up() -> void:
	var commander := await _commander()
	var hero_hp: int = commander.health.hp
	commander.global_position = Vector3(0, 0, 1)
	var units: Array[Enemy] = []
	var near: Array[Enemy] = []
	for i in 2:
		var unit := (load(GRUNT) as PackedScene).instantiate() as Enemy
		var ally := HeroAlly.call_up(unit, self, Vector3(i * 40.0, 0, 0), 0.0, 0.4)
		ally.arm(2.5, 4.0)
		unit.set_ally_damage(5.0)
		unit.set_physics_process(false)
		units.append(unit)
		near.append(_dummy(Vector3(i * 40.0 + 2.0, 0, 0)))
	var far := _dummy(Vector3(-6, 0, 0))
	var friend := _unit(GRUNT, Vector3(0, 0, -1.5), true)
	friend.set_physics_process(false)
	var from_hero := []
	near[0].health.damaged.connect(func(_amount: int, info: DamageInfo) -> void: from_hero.append(info.is_from_commander()))
	await _wait(0.2)
	units[1].fall_as_ally()
	await _wait(0.5)
	assert_true(near[0].health.hp == near[0].health.max_hp and not units[0].is_dead, "it swells before it blows up")
	await _wait(0.4)
	var blow := roundi(units[0].scaled_damage * 4.0 * near[0].get_resist(units[0].data.damage_type))
	assert_true(units[0].is_dead and near[0].health.max_hp - near[0].health.hp == blow and blow > 0, "out of time it blows up: four of its blows (%d) to a foe near it" % blow)
	assert_true(from_hero == [true], "which count as the commander's, once")
	assert_true(near[1].health.hp == near[1].health.max_hp, "one struck down before its time does not")
	assert_true(far.health.hp == far.health.max_hp and friend.health.hp == friend.health.max_hp and commander.health.hp == hero_hp, "it spares who is far, its own side and the commander")
	var pools := get_tree().get_nodes_in_group(AllyPools.GROUP)
	assert_true(pools.size() == 1 and (pools[0] as AllyPools).blasts() == 1, "one mark is left on the ground")
	# What fell may be gone by now, so none of them has a type here.
	for unit: Variant in units + near + [far, friend]:
		if is_instance_valid(unit):
			(unit as Enemy).queue_free()
	commander.queue_free()
	await _wait(1.6)
	assert_true(get_tree().get_nodes_in_group(AllyPools.GROUP).is_empty(), "and it goes with the last of them")


func test_turn() -> void:
	var killers: Array = []
	var told := func(_a: Variant, _b: Variant, _c: Variant, _d: Variant, _e: Variant, _f: Variant, killer: StringName, _h: Variant, _i: Variant) -> void: killers.append(killer)
	EventBus.enemy_died.connect(told)
	var enemy := _unit(GRUNT, Vector3.ZERO, false)
	var wild := _unit(GRUNT, Vector3(3, 0, 0), false)
	await _wait(0.1)
	assert_true(HeroAlly.turn(enemy, 1.0, 2.0) != null and enemy.is_ally, "an enemy turns")
	assert_true(killers == [&"HERO"], "it counts as one kill of the commander's")
	assert_true(HeroAlly.turn(enemy, 1.0, 2.0) == null, "one that turned does not turn again")
	wild._start_hero_chase()
	await _wait(0.2)
	assert_true(enemy.current_target == wild and wild.current_target == enemy, "it and its old side fight each other")
	await _wait(1.8)
	assert_true(not is_instance_valid(enemy) or enemy.is_dead, "it dies when its time is up")
	assert_true(killers.size() == 1, "and is not counted twice")
	var boss := _unit(ARENA + "bulwark", Vector3(30, 0, 0), false)
	assert_true(HeroAlly.turn(boss, 1.0, 2.0) == null and not boss.is_ally, "a boss does not turn")
	EventBus.enemy_died.disconnect(told)
	boss.queue_free()
	wild.queue_free()
	await _wait(0.1)


func _commander() -> CharacterBody3D:
	var commander: CharacterBody3D = COMMANDER.instantiate()
	add_child(commander)
	await get_tree().process_frame
	commander._apply_weapon(&"rampage")
	await get_tree().process_frame
	return commander


## A grunt that stands still at a place.
func _dummy(at: Vector3) -> Enemy:
	var enemy := _unit(GRUNT, at, false)
	enemy.set_physics_process(false)
	enemy.set_process(false)
	return enemy


func _swing(commander: CharacterBody3D) -> int:
	commander.current_combo_hit = maxi(commander.current_combo_hit, 1)
	commander._try_attack()
	var hit: int = commander.current_combo_hit
	for i in 400:
		await get_tree().physics_frame
		if not commander.is_attacking:
			break
	for i in 200:
		if commander.attack_lock_left() <= 0.0:
			break
		await get_tree().physics_frame
	return hit


func test_two_blows() -> void:
	var commander := await _commander()
	var foe := _dummy(commander.global_position + commander.get_attack_forward() * 1.4 if commander.has_method(&"get_attack_forward") else Vector3(0, 0, -1.4))
	var types: Array = []
	foe.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void: types.append(info.damage_type))
	commander._attack_strike_dir = (foe.global_position - commander.global_position).normalized()
	commander.health.hp = commander.health.max_hp / 2
	var hp: float = commander.health.get_precise_hp()
	commander._turn_rng.seed = 1
	commander._execute_sword_strike(1)
	assert_true(types == [Enums.DamageType.PHYSICAL, Enums.DamageType.MAGIC], "a swing hurts with both damage types: %s" % [types])
	assert_true(commander.health.get_precise_hp() > hp, "and the commander drinks some of it")
	commander.queue_free()
	foe.queue_free()
	await _wait(0.1)


## The Magic blow is a weapon effect too, but not the chain of the lightning sword.
func test_no_lightning() -> void:
	var commander := await _commander()
	var foes: Array[Enemy] = [_dummy(Vector3(-0.7, 0, -1.3)), _dummy(Vector3(0, 0, -1.4)), _dummy(Vector3(0.7, 0, -1.3))]
	var fx := WeaponFxManager.new()
	add_child(fx)
	await _wait(0.1)
	var magic := {"hits": 0}
	for foe in foes:
		foe.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void:
			if info.damage_type == Enums.DamageType.MAGIC:
				magic.hits += 1)
	commander._attack_strike_dir = Vector3.FORWARD
	commander._execute_sword_strike(1)
	assert_true(magic.hits > 1 and fx.star_count() == 0 and fx.bolt_count() == 0 and fx.pending_jump_count() == 0,
		"a swing on several enemies draws no chain lightning (%d Magic blows, %d stars, %d jumps)" % [magic.hits, fx.star_count(), fx.pending_jump_count()])
	fx.queue_free()
	commander.queue_free()
	for foe in foes:
		foe.queue_free()
	await _wait(0.1)


func test_rage_and_call() -> void:
	var commander := await _commander()
	var told: Array = []
	var hear := func(value: int, most: int) -> void: told.append([value, most])
	EventBus.sword_rage_changed.connect(hear)
	var foe := _dummy(Vector3(0, 0, -1.4))
	commander._attack_strike_dir = Vector3.FORWARD
	commander._set_sword_rage(0)
	told.clear()
	commander._execute_sword_strike(1)
	assert_true(told == [[1, 50]] and _run_state.sword_rage == 1, "an enemy cut is one more rage: %s" % [told])
	foe.take_damage(DamageInfo.skill_hit(50.0, 1.0, Enums.DamageType.MAGIC, commander, Vector3.FORWARD))
	assert_true(_run_state.sword_rage == 1, "one an active skill hits is not")
	var card := DamageInfo.skill_hit(50.0, 1.0, Enums.DamageType.MAGIC, commander, Vector3.FORWARD)
	card.is_passive = true
	foe.take_damage(card)
	foe.apply_burn(100.0, 5.0, Enums.DamageType.MAGIC, commander, 1.0, true)
	foe._tick_status(1.0)
	foe.burn_timer = 0.0
	assert_true(_run_state.sword_rage == 1, "nor one a passive card hits, nor one that goes on burning")
	foe.health.hp = 1
	foe.take_damage(DamageInfo.skill_hit(50.0, 1.0, Enums.DamageType.MAGIC, commander, Vector3.FORWARD))
	assert_true(foe.is_dead and _run_state.sword_rage == 1, "nor one a skill kills")
	var weak := _dummy(Vector3(0, 0, -1.4))
	await get_tree().physics_frame
	await get_tree().physics_frame
	weak.health.hp = 1
	commander._execute_sword_strike(1)
	assert_true(weak.is_dead and _run_state.sword_rage == 3, "one the sword kills is two (%d)" % _run_state.sword_rage)
	var hits: Array = []
	for i in 8:
		hits.append(commander.current_combo_hit)
		commander.current_combo_hit = commander._hit_after(commander.current_combo_hit)
	assert_true(not hits.has(7) and hits.has(6), "the swings go round without a last blow: %s" % [hits])
	commander._set_sword_rage(50)
	commander.current_combo_hit = 3
	commander._try_attack()
	assert_true(commander.current_combo_hit == 7, "a full rage makes the next swing the last blow")
	for i in 240:
		await get_tree().physics_frame
		if _run_state.sword_rage == 0:
			break
	assert_true(_run_state.sword_rage == 0, "which spends it")
	await _wait(0.6)
	var up := Enemy.allies.duplicate()
	var elites := up.filter(func(unit: Enemy) -> bool: return unit.is_elite).size()
	assert_true(up.size() == 10 and elites >= 3 and elites <= 5, "ten come up, %d of them elites" % elites)
	commander._apply_weapon(&"sword_base")
	assert_true(told.back() == [0, 0], "another sword shows no rage")
	EventBus.sword_rage_changed.disconnect(hear)
	await _wait(RAMPAGE.get_param(&"ally_time") + 1.2)
	assert_true(Enemy.allies.is_empty(), "all of them are gone after their time")
	commander.queue_free()
	await _wait(0.1)


func test_wear() -> void:
	var commander := await _commander()
	_run_state.owned_weapons.append(&"rampage")
	_run_state.equipped_weapon = &"rampage"
	var before := _run_state.get_durability(&"rampage")
	commander._wear_weapon(1)
	assert_true(before - _run_state.get_durability(&"rampage") == 2, "it wears twice as fast")
	commander.queue_free()
	await _wait(0.1)


## With a wave manager: only kinds that were killed before, and in half of the calls a boss that fell with five of them.
func test_who_comes() -> void:
	var waves := WaveManager.new()
	waves.set_process(false)
	waves.set_physics_process(false)
	add_child(waves)
	waves.add_to_group(&"wave_manager")
	await get_tree().process_frame
	waves.current_wave = 12
	var commander := await _commander()
	var host: DemonHost = commander._host_of_demons()
	assert_true(not host.call_up(Vector3.ZERO, Vector3.FORWARD, RAMPAGE, commander) and host._waiting.is_empty(), "nobody comes before the first kill")
	commander._apply_weapon(&"rampage")
	commander._set_sword_rage(commander.rage_max())
	commander._slam_ground(10.0)
	assert_true(commander._sword_rage == commander.rage_max(), "and the rage is kept")
	waves._beaten_kinds.assign(waves.enemy_scenes.keys())
	for has_boss: bool in [true, false]:
		waves._beaten_bosses.clear()
		if has_boss:
			waves._beaten_bosses["bulwark"] = {"scene": load(ARENA + "bulwark.tscn"), "look": 5}
		var weapon := RAMPAGE.duplicate() as WeaponData
		weapon.params = RAMPAGE.params.duplicate()
		weapon.params[&"boss_chance"] = 1.0
		host.call_up(Vector3.ZERO, Vector3.FORWARD, weapon, commander)
		await _wait(0.6)
		var bosses := Enemy.allies.filter(func(unit: Enemy) -> bool: return unit.is_boss())
		var elites := Enemy.allies.filter(func(unit: Enemy) -> bool: return unit.is_elite)
		if has_boss:
			assert_true(bosses.size() == 1 and Enemy.allies.size() == 6 and elites.size() <= 1, "a boss beaten long ago comes with five units, at most one of them an elite")
			var boss := bosses[0] as BossEnemy
			assert_true(boss.max_armor_hp == 0 and not boss.is_in_group(&"boss"), "it has no armour and is not the wave's boss")
			assert_true(is_equal_approx(boss.wave_dmg_mult, waves.get_wave_mults(12).x * waves._mode().enemy_hp_mult * RAMPAGE.get_param(&"ally_damage_mult")), "its blows grow with the wave's HP")
		else:
			assert_true(bosses.is_empty() and Enemy.allies.size() == 10, "with no boss beaten yet ten units come")
			assert_true(elites.size() >= 3 and elites.size() <= 5, "then three to five elites are among them (%d)" % elites.size())
		for unit in Enemy.allies.duplicate():
			unit.queue_free()
		await _wait(0.1)
	# Two kinds beaten: how often a boss comes, and which.
	for boss: String in ["bulwark", "skeletal_centipede"]:
		waves._beaten_bosses[boss] = {"scene": load(ARENA + boss + ".tscn"), "look": 5}
	var came: Dictionary[String, int] = {}
	waves._beaten_kinds.clear()
	var kinds := waves.enemy_scenes.keys().slice(0, 2)
	for kind: StringName in kinds:
		EventBus.enemy_died.emit(kind, 12, 0, 0.0, 0, Vector3.ZERO, &"HERO", true, false)
	EventBus.enemy_died.emit(waves.enemy_scenes.keys()[2], 12, 0, 0.0, 0, Vector3.ZERO, &"OTHER", false, false)
	assert_true(waves._beaten_kinds == Array(kinds, TYPE_STRING_NAME, &"", null), "the kinds that were killed are remembered, not one that went by itself")
	var strangers := 0
	var elite_counts: Dictionary[String, Array] = {"boss": [], "none": []}
	for i in 200:
		host.call_up(Vector3.ZERO, Vector3.FORWARD, RAMPAGE, commander)
		var first := host._waiting[0]["unit"] as Enemy
		var units := host._waiting.map(func(one: Dictionary) -> Enemy: return one["unit"]).filter(func(unit: Enemy) -> bool: return not unit.is_boss())
		elite_counts["boss" if first.is_boss() else "none"].append(units.filter(func(unit: Enemy) -> bool: return unit.is_elite).size())
		strangers += units.filter(func(unit: Enemy) -> bool: return not kinds.has(unit.data.id)).size()
		if first.is_boss():
			came[first.scene_file_path.get_file()] = came.get(first.scene_file_path.get_file(), 0) + 1
		for one in host._waiting:
			(one["unit"] as Enemy).free()
		host._waiting.clear()
	var with_boss: int = came.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0)
	assert_true(with_boss > 70 and with_boss < 130, "about half of the calls bring a boss (%d of 200)" % with_boss)
	assert_true(came.size() == 2 and came.values().min() > with_boss * 0.3, "either kind that fell, as often as the other (%s)" % came)
	assert_true(strangers == 0, "nobody comes of a kind that was never killed (%d)" % strangers)
	assert_true(elite_counts["none"].min() == 3 and elite_counts["none"].max() == 5, "three to five elites without a boss")
	assert_true(elite_counts["boss"].min() == 0 and elite_counts["boss"].max() == 1, "none or one with a boss")
	commander.queue_free()
	waves.queue_free()
	await _wait(0.1)
