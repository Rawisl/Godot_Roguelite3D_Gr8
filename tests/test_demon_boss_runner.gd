extends DemonBossTest
## What the dark point's bosses share, on the real level:
## - which boss a wave sends, the Demon Lord in WAVE ???, its lane
## - a plain move marks the ground, hits who stays, misses who leaves, and is cut short without a trace
## - moves are picked by range, stage and cooldown; the boss goes for the commander, or the barrier without one
## - pools, blades and props; the smear of a blinded commander; what a boss put down goes with it


func run() -> void:
	test_waves()
	test_who_shakes()
	await test_plain_move()
	await test_in_turn()
	await test_surge_and_props()
	test_leaves_no_nodes()
	await test_choice()
	test_parts()
	await test_targets()
	await test_ground()
	await test_props()
	await test_blind()
	await test_lock_and_dim()


func test_waves() -> void:
	var fair := true
	var orders := {}
	for run_seed in range(1, 40):
		waves.run_seed = run_seed
		var order: Array[StringName] = []
		for wave in range(1, GameConfig.victory_wave + 1):
			if waves.is_boss_wave(wave):
				order.append(waves.get_boss_id(wave))
		orders[str(order)] = true
		for id in GameModeData.of_run(get_tree()).boss_pool:
			fair = fair and order.count(id) <= 1
	assert_true(fair, "none of the six bosses comes twice in a run")
	assert_true(orders.size() > 4, "in another order with another seed")
	waves.run_seed = 5
	assert_true(not waves.is_boss_wave(GameConfig.victory_wave + 1) and waves.hidden_boss_id == &"demon_lord" and not waves.is_scripted_wave(GameConfig.victory_wave + 1), "the map ends on its victory wave, and the Demon Lord behind them")
	waves.hidden_wave = WaveManager.HiddenWave.FIGHT
	assert_true(waves.get_boss_id(GameConfig.victory_wave) == &"demon_lord" and waves.get_boss_scene(GameConfig.victory_wave) == DarkPointGame.BOSSES[&"demon_lord"], "WAVE ??? sends it with its own scene")
	assert_true(waves.get_boss_zone(GameConfig.victory_wave).name == &"Lane1", "through lane 1")
	waves.hidden_wave = WaveManager.HiddenWave.NONE
	assert_true(waves.get_boss_id(GameConfig.victory_wave) != &"demon_lord", "the victory wave itself has one of the six")
	var named: bool = DarkPointGame.boss_list().all(func(data: BossData) -> bool: return tr(StringName(data.display_name_key)) != data.display_name_key)
	assert_true(DarkPointGame.boss_list().size() == 7 and named, "every boss has a name")


## One or two moves of a boss move the camera; the rest of its fight only holds the game still.
func test_who_shakes() -> void:
	for data: DemonBossData in DarkPointGame.boss_list():
		var moves := data.moves.filter(func(m: DemonBossMove) -> bool: return data.feel.moves_camera(m.cue if m.cue != &"" else m.id))
		var known := data.feel.shaking.all(func(cue: StringName) -> bool: return data.feel.find_cue(cue) != null)
		assert_true(not data.feel.shaking.is_empty() and moves.size() in [1, 2] and known, "%s: %d of its moves shake the camera" % [data.id, moves.size()])


func _plain(id: StringName, ground: DemonBossMove.Ground) -> DemonBossMove:
	var m := DemonBossMove.new()
	m.id = id
	m.ground = ground
	m.windup = 0.5
	m.recover = 0.2
	return m


func test_plain_move() -> void:
	var marks := [0, 0]
	var on_mark := func(kind: StringName, _p: Vector3, _r: float, _t: float) -> void: marks[0] += 1 if DemonArea.is_mark(kind) else 0
	var on_clear := func(kind: StringName, _p: Vector3) -> void: marks[1] += 1 if DemonArea.is_mark(kind) else 0
	EventBus.telegraph_started.connect(on_mark)
	EventBus.telegraph_cancelled.connect(on_clear)
	await put_commander(at(30.0, 79.0))
	var boss := spawn_boss(&"black_dragon", at(33.0, 79.0))
	var m := _plain(&"test", DemonBossMove.Ground.SELF)
	m.hits = 2
	var hp: int = commander.health.hp
	boss.start_move(m, commander)
	assert_true(boss.is_in_attack_state() and marks[0] == 1 and commander.health.hp == hp, "a move marks its ground first")
	await until(func() -> bool: return boss.move == null, 5.0)
	assert_true(marks[0] == 2 and commander.health.hp < hp, "then hits, as often as it says")
	hp = commander.health.hp
	m.hits = 1
	boss.start_move(m, commander)
	commander.global_position = at(30.0, 60.0)
	await until(func() -> bool: return boss.move == null, 5.0)
	assert_true(commander.health.hp == hp, "who walks off is not hit")
	await put_commander(at(30.0, 79.0))
	hp = commander.health.hp
	boss.start_move(m, commander)
	boss.stop_attack_sequence()
	await frames(50)
	assert_true(boss.move == null and marks[1] == 1 and commander.health.hp == hp, "cut short it clears its mark and never lands")
	EventBus.telegraph_started.disconnect(on_mark)
	EventBus.telegraph_cancelled.disconnect(on_clear)
	await clean()


func test_in_turn() -> void:
	await put_commander(at(30.0, 79.0))
	var boss := spawn_boss(&"black_dragon", at(33.0, 79.0))
	var m := _plain(&"test", DemonBossMove.Ground.SELF)
	var done := [0]
	boss.start_move(m, commander)
	for i in 3:
		boss.in_turn(func() -> void: done[0] += 1)
	boss._tick_move(0.01)
	assert_true(done[0] == 1, "work laid out in turn is done one piece a tick")
	var layer := boss.collision_layer
	boss._pass_through()
	assert_true(layer != 0 and boss.collision_layer == 0, "a boss can pass through bodies")
	boss.stop_attack_sequence()
	await frames(3)
	assert_true(done[0] == 1, "what is left goes with a move cut short")
	assert_true(boss.collision_layer == layer, "and the boss is solid again")
	await clean()


func test_surge_and_props() -> void:
	await put_commander(at(30.0, 79.0))
	var boss := spawn_boss(&"black_dragon", at(33.0, 79.0))
	var hits := _prop(boss, 3)
	var egg := _prop(boss, 0)
	rules.surge(boss.spawn_wave)
	assert_true(egg.has_meta(&"surged") and not hits.has_meta(&"surged") and hits.health.max_hp == 3, "a surge leaves the hits a prop takes alone")
	await clean()


func _prop(boss: DemonBoss, hits: int) -> DemonProp:
	var prop := (load("res://entities/enemy/demon/boss/chained_dragon/dragon_chain.tscn") as PackedScene).instantiate() as DemonProp
	prop.hits_to_break = hits
	boss.place(prop, at(30.0, 84.0))
	prop.spawn_wave = boss.spawn_wave
	return prop


func test_leaves_no_nodes() -> void:
	for id in DarkPointGame.BOSSES:
		var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
		DarkPointGame.BOSSES[id].instantiate().free()
		assert_true(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == before, "%s freed before it came leaves nothing behind" % id)


func test_choice() -> void:
	await put_commander(at(30.0, 79.0))
	var boss := spawn_boss(&"black_dragon", at(33.0, 79.0))
	boss.data = boss.data.duplicate()
	var near := _plain(&"near", DemonBossMove.Ground.SELF)
	near.max_range = 5.0
	var far := _plain(&"far", DemonBossMove.Ground.SELF)
	far.min_range = 5.0
	far.max_range = 20.0
	# From where a large boss stands it still reaches the barrier.
	far.size = 8.0
	var late := _plain(&"late", DemonBossMove.Ground.SELF)
	late.first_stage = 2
	late.once = true
	boss.boss().moves.assign([near, far, late])
	boss._target = commander
	assert_true(boss._choose(3.0) == near and boss._choose(10.0) == far, "a move is picked by its range")
	boss._cooldowns[&"near"] = 5.0
	assert_true(boss._choose(3.0) == null, "not while it cools down")
	set_hp_share(boss, 0.55)
	await frames(2)
	assert_true(boss.stage == 2 and boss._choose(3.0) == late, "the second stage opens its own")
	boss._used[&"late"] = true
	assert_true(boss._choose(3.0) == null, "one that comes once comes once")
	set_hp_share(boss, 0.2)
	await frames(2)
	assert_true(boss.stage == 3, "the third stage follows")
	await clean()


## The parts the model scripts move, show and hide, by name: a new export of a model must keep them.
func test_parts() -> void:
	var limbs: Array[String] = ["Body", "Head", "ArmL", "ArmR", "LegL", "LegR"]
	var dragon: Array[String] = ["Jaw", "Tail", "WingL", "WingR", "WingLFold", "WingLOpen", "WingRFold", "WingROpen"]
	var wanted: Dictionary[StringName, Array] = {
		&"brood_queen": ["Skin", "BroodFull", "BroodOpen"] + BroodQueenModel.LIGHTS,
		&"chained_dragon": ["Skin", "IronCollar", "IronCuffL", "IronCuffR", "IronMace", "IronWingChain", "CracksFace", "CracksBody", "HornGlow"],
		&"shadow_dragon": ["Skin", "Eyes", "Gems", "Veins", "Ridge", "Claws", "Maw"],
		&"abyss_duelist": limbs + ["Weapon", "SecondSword", "BackSword1", "BackSword2", "BackSword3",
				"Scarf", "ScarfTailL", "ScarfEndL", "ScarfTailR", "ScarfEndR"],
		&"sacrifice_hierophant": ["Body", "Head", "Heap", "ArmL", "ArmR", "ForeL", "ForeR", "HandL", "HandR", "FingersL", "TipsL",
				"ThumbL", "Weapon", "PrayL", "PrayR", "PrayForeL", "PrayHandL", "PrayFingersL", "PrayThumbL", "HandEyeL", "RibsL", "RibsR", "Basin",
				"Spill", "Offering", "Face1", "Face5", "Reach1", "Reach8", "Hide1", "Hide5"],
		&"demon_lord": limbs + ["Weapon", "WingL", "WingR", "MawL", "MawR", "PlateChest", "PlateWholeMask", "CrackChest", "GrowthBack"],
	}
	for id in wanted:
		var model := (load("res://entities/enemy/demon/boss/models/%s_model.tscn" % id) as PackedScene).instantiate() as DemonBossModel
		var missing := wanted[id].filter(func(part: String) -> bool: return not model.find_child(part) is MeshInstance3D)
		assert_true(missing.is_empty(), "%s has every part that moves or changes %s" % [id, missing])
		model.free()
	var queen := (load("res://entities/enemy/demon/boss/models/brood_queen_model.tscn") as PackedScene).instantiate()
	var bones := queen.find_child("Skeleton3D", true, false) as Skeleton3D
	var moved: Array = ["Chest", "Hips"] + BroodQueenModel.MARKS.values().map(func(mark: Array) -> String: return mark[0]) + BroodRig.PLATES
	moved += BroodQueenModel.TURNED.filter(func(bone: String) -> bool: return bone != "Lean")
	var lost := moved.filter(func(bone: String) -> bool: return bones.find_bone(bone) < 0)
	assert_true(lost.is_empty(), "brood_queen has every bone that is moved %s" % [lost])
	queen.free()
	# The Black Dragon is one skin over bones.
	var dragon_model := (load("res://entities/enemy/demon/boss/models/black_dragon_model.tscn") as PackedScene).instantiate()
	var dragon_bones := dragon_model.find_child("Skeleton3D", true, false) as Skeleton3D
	var wanted_bones: Array[String] = ["Body", "Chest", "Hips", "Neck1", "Neck2", "Neck3", "Head", "Jaw", "Tail1", "Tail5"]
	for side: String in ["L", "R"]:
		for bone: String in ["Arm", "Fore", "Hand", "Leg", "Shin", "Hock", "Foot", "Wing", "WingFore", "WingHand", "Finger1", "Finger5", "Tip1", "Tip5"]:
			wanted_bones.append(bone + side)
	var dragon_lost := wanted_bones.filter(func(bone: String) -> bool: return dragon_bones == null or dragon_bones.find_bone(bone) < 0)
	assert_true(dragon_lost.is_empty(), "black_dragon has every bone that is moved %s" % [dragon_lost])
	dragon_model.free()


func test_targets() -> void:
	await put_commander(at(30.0, -94.0))
	var boss := spawn_boss(&"black_dragon", at(33.0, 79.0))
	await frames(3)
	assert_true(boss._target == commander, "the commander is its target from across the map")
	var far := flat(boss.global_position, commander.global_position)
	await until(func() -> bool: return flat(boss.global_position, commander.global_position) < far - 6.0, 12.0)
	assert_true(flat(boss.global_position, commander.global_position) < far - 6.0, "and it walks there")
	commander.health.hp = 0
	boss.global_position = at(16.0, 79.0)
	await frames(3)
	assert_true(boss._target == barrier, "without one it goes for the barrier")
	var hp := barrier.health.hp
	boss._rest = 0.0
	await until(func() -> bool: return barrier.health.hp < hp, 15.0)
	assert_true(barrier.health.hp < hp and flat(boss.global_position, Vector3.ZERO) > 7.0, "and strikes it from outside")
	await clean()


func test_ground() -> void:
	await put_commander(at(32.0, 79.0))
	var boss := spawn_boss(&"black_dragon", at(36.0, 79.0))
	var m := _plain(&"strip", DemonBossMove.Ground.LINE)
	m.size = 9.0
	m.pool_seconds = 1.0
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move == null, 4.0)
	var pools := left("DemonPool")
	assert_true(pools.size() == 1 and (pools[0] as DemonPool)._area.shape == DemonArea.Shape.LINE, "a strip leaves a strip of ground")
	var hp: int = commander.health.hp
	await frames(40)
	assert_true(commander.health.hp < hp, "which goes on hurting")
	await until(func() -> bool: return left("DemonPool").is_empty(), 4.0)
	assert_true(left("DemonPool").is_empty(), "for its time")
	var wave := (load("res://entities/enemy/demon/boss/demon_wave.tscn") as PackedScene).instantiate() as DemonWave
	level.add_child(wave)
	hp = commander.health.hp
	var blow := boss.strike_of(1.0)
	wave.send(at(36.0, 79.0), -at(1.0, 79.0), 14.0, 9.0, 1.2, blow, boss.boss().blow_material)
	await until(func() -> bool: return left("DemonWave").is_empty(), 4.0)
	assert_true(left("DemonWave").is_empty() and commander.health.hp == hp - blow.amount, "a blade hits once on its way past")
	assert_true(flat(boss.floor_spot(Vector3(1.0, 0.0, 0.5)), Vector3.ZERO) > 7.5, "nothing is put down inside the barrier")
	boss.global_position = at(20.0, 79.0)
	assert_true(boss.clear_way(-at(1.0, 79.0), 30.0) < 14.0, "a dash stops before the barrier")
	await clean()


func test_props() -> void:
	await put_commander(at(30.0, 79.0))
	var boss := spawn_boss(&"black_dragon", at(36.0, 79.0))
	var seen := {}
	for kind: StringName in [&"broken", &"expired"]:
		var prop := (load("res://entities/enemy/demon/living_altar.tscn") as PackedScene).instantiate()
		prop.set_script(load("res://entities/enemy/demon/boss/demon_prop.gd"))
		prop.data = DemonData.new()
		prop.hits_to_break = 3
		prop.life = 0.4 if kind == &"expired" else 0.0
		boss.place(prop, at(33.0, 90.0))
		prop.connect(kind, func() -> void: seen[kind] = true)
		if kind == &"broken":
			prop.take_damage(sword_hit(5000))
			prop.take_damage(sword_hit(1))
			assert_true(not prop.is_dead and prop.health.hp == 1, "a prop that counts hits loses one for each, however hard")
			prop.take_damage(sword_hit(1))
	await until(func() -> bool: return seen.size() == 2, 3.0)
	assert_true(seen.size() == 2, "it says when it breaks and when its time is up")
	var egg := (load("res://entities/enemy/demon/boss/brood_queen/dragon_egg.tscn") as PackedScene).instantiate() as DragonEgg
	egg.layer = boss
	egg.life = 0.3
	boss.place(egg, at(33.0, 100.0))
	var young: Array[Enemy] = []
	egg.hatched.connect(func(whelp: Enemy) -> void: young.append(whelp))
	await until(func() -> bool: return not young.is_empty(), 3.0)
	assert_true(young.size() == 1 and young[0].data.id == &"dragon_whelp" and flat(young[0].global_position, at(33.0, 100.0)) < 2.0, "an egg left alone hatches a whelp")
	var last := (load("res://entities/enemy/demon/living_altar.tscn") as PackedScene).instantiate() as Enemy
	boss.place(last, at(33.0, 90.0))
	assert_true(boss.placed().size() == 1, "the boss knows what is left")
	boss.kill_as_commander()
	await frames(3)
	assert_true(boss.is_dead and (not is_instance_valid(last) or last.is_dead), "and it goes when the boss dies")
	await until(func() -> bool: return get_tree().get_nodes_in_group(&"boss").is_empty(), 7.0)
	assert_true(get_tree().get_nodes_in_group(&"boss").is_empty(), "the body too")
	await clean()


func test_blind() -> void:
	var veil := BlindVeil.new()
	add_child(veil)
	EventBus.commander_blinded.emit(0.4)
	await frames(10)
	assert_true(veil.is_blind() and veil._screen.visible, "a blinded commander sees a smear")
	await until(func() -> bool: return not veil._screen.visible, 3.0)
	assert_true(not veil.is_blind() and not veil._screen.visible, "which clears")
	veil.queue_free()


func test_lock_and_dim() -> void:
	await put_commander(at(30.0, 79.0))
	var boss := spawn_boss(&"black_dragon", at(32.0, 79.0))
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	runner.state.active[0] = &"whirlwind"
	runner.reset_cooldowns()
	assert_true(runner.can_use(0), "a ready skill can be cast")
	var m := _plain(&"hush", DemonBossMove.Ground.SELF)
	m.lock = 1.0
	boss.start_move(m, commander)
	await until(func() -> bool: return runner.lock_left() > 0.0, 3.0)
	assert_true(runner.lock_left() > 0.0 and not runner.can_use(0), "a blow that locks skills keeps it from being cast")
	await until(func() -> bool: return runner.lock_left() <= 0.0, 3.0)
	assert_true(runner.can_use(0), "for its time only")
	runner.reset()
	await clean()
	var rule := DarknessRule.find(get_tree())
	var far := (DarkPointGame.DEMONS[&"blade_breaker"] as PackedScene).instantiate() as Enemy
	far.position = at(37.0, 79.0)
	level.add_child(far)
	far.set_physics_process(false)
	await frames(6)
	assert_true(not far.in_dark, "seven metres off a demon stands in the commander's light")
	rule.dim_commander(4.0, 1.0)
	await until(func() -> bool: return far.in_dark, 1.0)
	assert_true(far.in_dark, "held down to four metres it no longer does")
	await until(func() -> bool: return is_equal_approx((rule._hero_lights.values()[0] as LightZone).radius, rule.data.commander_light), 4.0)
	await frames(4)
	assert_true(not far.in_dark and is_equal_approx((rule._hero_lights.values()[0] as LightZone).radius, rule.data.commander_light), "then the light grows back")
	await clean()
