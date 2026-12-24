extends "res://tests/test_sacrifice_hierophant_runner.gd"
## The Sacrifice Hierophant cut short in each of its moves, killed in the middle of some: nothing it put down may stay.

## Each move, and the game seconds into it when it is cut.
const TIMES: Dictionary[StringName, float] = {&"blood_orbs": 1.3, &"sacrifice_demon": 0.8, &"call_offerlings": 0.6, &"raise_altar": 1.3,
		&"blood_chain": 1.2, &"ring_of_sacrifice": 2.0, &"blood_scythe": 0.5, &"trade_lives": 0.6, &"grasp_spots": 0.6,
		&"blood_rain": 1.2, &"death_seal": 1.4, &"last_rite": 3.0}
const MARKED: Array[StringName] = [&"call_offerlings", &"blood_scythe", &"grasp_spots", &"blood_rain"]


func run() -> void:
	watch()
	await test_cuts()
	await test_deaths()
	await test_barrier()
	await test_end()


## Nothing a move changed or put down may stay when it is cut, or when the boss dies in it.
func bare() -> bool:
	for kind: String in ["BloodOrb", "BloodThread", "BloodChain", "BloodMover", "BloodPulse", "VictimMark", "DeathSeal", "DemonPool"]:
		if not left(kind).is_empty():
			return false
	for prop in left("DemonProp"):
		if not (prop as Enemy).is_dead:
			return false
	return left("MeshInstance3D").all(func(node: Node) -> bool: return node.name != &"DrainRing")


## The boss with a demon and a black spot by the commander, in the stage the move belongs to.
func begin(id: StringName) -> void:
	await meet(4.0)
	set_hp_share(boss, 0.24 if id == &"last_rite" else 0.55)
	await frames(2)
	demon(at(30.0, LANE - 4.0))
	demon(at(30.0, LANE - 14.0))
	rules.drop_spot(at(30.0, LANE))
	start(id)
	await after(TIMES[id])


func test_cuts() -> void:
	var numbers := load("res://data/bosses/demon/sacrifice_hierophant.tres") as DemonBossData
	assert_true(numbers.moves.size() == 12 and TIMES.keys().all(func(id: StringName) -> bool: return numbers.find_move(id) != null), "twelve moves")
	for id in TIMES:
		await begin(id)
		boss.stop_attack_sequence()
		await frames(3)
		if MARKED.has(id):
			assert_true(clears > 0, "%s takes its marks back" % id)
		heal_up()
		var whole := not boss.bleeding and not boss.is_shielded() and not boss.is_sealing() and boss.get_taken_mult() == 1.0
		var clear := bare()
		var hp := boss.current_core_hp
		await until(func() -> bool: return false, 2.5)
		assert_true(boss.move == null and whole and clear and hurt() == 0 and boss.current_core_hp == hp, "%s cut short leaves nothing" % id)
	await meet(4.0)
	# The first two boss waves have no armour to break; a later one has.
	boss.apply_wave_scale(1.0, 1.0, 1.0, 15)
	set_hp_share(boss, 1.0)
	assert_true(not may(&"call_offerlings"), "behind its armour it has no use for blood")
	start(&"raise_altar")
	await over()
	start(&"blood_rain")
	await after(1.2)
	boss.take_damage(DamageInfo.new(boss.max_armor_hp * 5))
	await frames(3)
	assert_true(boss.current_phase == Enums.BossPhase.TRANSITION and boss.move == null and bare(), "the armour breaks: the move, the altar and the drops go")


func test_deaths() -> void:
	for id: StringName in [&"blood_orbs", &"raise_altar", &"death_seal", &"last_rite", &"ring_of_sacrifice"]:
		await begin(id)
		boss.kill_as_commander()
		await frames(3)
		assert_true(boss.is_dead and bare(), "nor does its death in %s" % id)
		await until(func() -> bool: return get_tree().get_nodes_in_group(&"boss").is_empty(), 3.0)
	await meet(8.0)
	set_hp_share(boss, 0.7)
	start(&"call_offerlings")
	await over()
	boss.kill_as_commander()
	await until(func() -> bool: return false, 1.0)
	assert_true(offerlings().size() == 3, "the offerlings it raised stay to be fought")


## With the commander down it turns on the barrier, and stays outside of it.
func test_barrier() -> void:
	await clean()
	await put_commander(at(30.0, LANE))
	commander.health.hp = 0
	boss = spawn_boss(&"sacrifice_hierophant", at(13.0, LANE), false) as SacrificeHierophant
	var used := {}
	boss.move_started.connect(func(id: StringName) -> void: used[id] = true)
	var hp := barrier.health.hp
	var near := [INF]
	await until(func() -> bool:
		near[0] = minf(near[0], flat(boss.global_position, Vector3.ZERO))
		return false, 16.0)
	print("moves at the barrier: %s" % [used.keys()])
	assert_true(barrier.health.hp < hp and near[0] > 7.0, "without a commander it strikes the barrier from outside (%.1f m)" % near[0])
	assert_true(used.keys().all(func(id: StringName) -> bool: return boss.boss().find_move(id).hits_barrier), "with the moves that are for it")
	await clean()


## Its end is a scene of its own: it is taken down where it stood, is gone in time, and nothing of it stays on the field.
func test_end() -> void:
	await meet(9.0)
	set_hp_share(boss, 0.2)
	await frames(5)
	var model := boss.find_children("*", "SacrificeHierophantModel", true, false)[0] as SacrificeHierophantModel
	var stood := model.global_position.y
	boss.kill_as_commander()
	await until(func() -> bool: return false, 1.7)
	assert_true(boss.is_dead and is_instance_valid(model) and model.plays_dead and model.global_position.y < stood - 1.0, "those it stood on pull it under")
	assert_true(left("FallenScythe").size() == 1 and left("BuriedHands").size() == 1, "the scythe has fallen from its hand, and hands have hold of it")
	assert_true(hurt() == 0, "its end hurts nobody")
	var body: WeakRef = weakref(model)
	await until(func() -> bool: return body.get_ref() == null, 3.0)
	assert_true(body.get_ref() == null, "then it is gone")
	await until(func() -> bool: return false, 7.0)
	for kind: String in ["BloodPicture", "BloodSpikes", "FallenScythe", "BuriedHands", "BloodTail", "DemonBeam"]:
		assert_true(left(kind).is_empty(), "nothing of it stays: %s" % kind)
	await clean()
