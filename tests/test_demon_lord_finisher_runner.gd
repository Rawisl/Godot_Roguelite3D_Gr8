extends DemonBossTest
## The two moves of the Demon Lord that end before the lens: who is caught and who gets away, what being caught costs, and
## that the commander and the battle are given back however it ends.

const HP := 1000

var lord: DemonLord
var _view: Camera3D


func run() -> void:
	_view = Camera3D.new()
	_view.position = Vector3(0.0, 40.0, 40.0)
	add_child(_view)
	_view.make_current()
	await test_chains_catch()
	await test_chains_miss()
	await test_dark_catches()
	await test_dodge_in_time()
	await test_gone()
	await test_skipped_and_still()
	await test_killed()
	await test_when()
	await test_cut()


func setup(stage: int, gap: float = 8.0) -> void:
	await clean()
	StonePillars.find(get_tree()).restore()
	await put_commander(at(31.0, 79.0))
	commander.health.max_hp = HP
	commander.health.hp = HP
	lord = spawn_boss(&"demon_lord", at(31.0, 79.0) + at(1.0, 169.0) * gap) as DemonLord
	if stage == 3:
		lord.put_in_stage(3)
	else:
		set_hp_share(lord, 0.45)
	lord._rest = 100000.0
	await frames(3)
	heal()


func heal() -> void:
	commander.health.hp = HP


func until_move(seconds: float) -> void:
	await until(func() -> bool: return lord.move == null or lord.move_time >= seconds or lord.finisher() != null, 25.0)


## Waits for the film to end. False when it never does.
func film_over() -> bool:
	for i in 900:
		if lord.finisher() == null:
			return true
		await get_tree().process_frame
	return false


func is_free() -> bool:
	return not commander.is_grabbed() and not TimeManager.is_paused and lord.get_parent().process_mode != Node.PROCESS_MODE_ALWAYS \
			and lord.lift == 0.0 and get_viewport().get_camera_3d() == _view


func test_chains_catch() -> void:
	await setup(2)
	lord.start_move_id(&"execution", commander)
	assert_true(lord._marks.size() == 1 and is_equal_approx(lord._marks[0].arc_deg, 120.0), "the fan of the chains is marked")
	await until_move(4.0)
	assert_true(lord.finisher() != null and lord.finisher().playing and commander.is_grabbed() and TimeManager.is_paused, "caught, the battle stands still for it")
	for i in 40:
		await get_tree().process_frame
	assert_true(commander.global_position.y > 1.0 and commander.health.hp == HP, "it hangs in the chains and has not paid yet")
	assert_true(await film_over() and is_free(), "then all is given back")
	assert_true(commander.health.hp == HP - 400, "for two fifths of its HP, once (%d)" % commander.health.hp)
	assert_true(commander.global_position.y < 0.5 and flat(commander.global_position, NavigationServer3D.map_get_closest_point(lord.get_world_3d().navigation_map, commander.global_position)) < 0.8,
			"it lies on open ground")
	assert_true(lord.move != null, "and he rests a while")
	await until(func() -> bool: return lord.move == null, 5.0)
	assert_true(lord.move == null and commander.health.hp == HP - 400, "nothing comes after it")


func test_chains_miss() -> void:
	await setup(2)
	lord.start_move_id(&"execution", commander)
	commander.global_position = lord.feet() - lord._facing() * 3.0
	await until_move(2.2)
	assert_true(lord.finisher() == null and commander.health.hp == HP, "behind him nobody is caught")
	assert_true(await until(func() -> bool: return lord.move == null, 3.0) and lord.pose != &"kneel", "and he fights on without going down")
	await setup(2)
	lord.start_move_id(&"execution", commander)
	var pillar := get_tree().get_nodes_in_group(StonePillars.GROUP).filter(func(p: Node) -> bool: return p.name == &"Pillar7")[0] as CollisionShape3D
	var middle := pillar.global_position * Vector3(1.0, 0.0, 1.0)
	var way := middle.normalized().cross(Vector3.UP)
	lord.stop_attack_sequence()
	lord.global_position = middle - way * 7.0
	commander.global_position = middle + way * 3.0
	await frames(2)
	lord.start_move_id(&"execution", commander)
	await until_move(2.2)
	assert_true(lord.finisher() == null and commander.health.hp == HP and not pillar.is_in_group(StonePillars.GROUP), "a pillar takes the chains, and falls")


## Seconds into the move at which he grasps.
func grasp_at() -> float:
	var m := lord.boss().find_move(&"soul_reap")
	return lord.own().reap_gone_after + m.gap * m.hits + m.windup


func test_dark_catches() -> void:
	await setup(3)
	lord.start_move_id(&"soul_reap", commander)
	var way := at(1.0, 79.0).cross(Vector3.UP)
	await until(func() -> bool:
		if lord.finisher() == null:
			commander.global_position += way * 6.0 * get_physics_process_delta_time()
		return lord.finisher() != null or lord.move == null, 8.0)
	assert_true(lord.finisher() != null and commander.is_grabbed(), "running does not help against what comes out of the dark")
	for i in 70:
		await get_tree().process_frame
	assert_true(commander.global_position.y > 2.0 and lord.lift > 0.0, "he takes it up with him")
	assert_true(await film_over() and is_free() and commander.health.hp == HP - 400, "and throws it down for two fifths of its HP (%d)" % commander.health.hp)
	assert_true(lord.model().visible and lord.collision_layer != 0, "he stands there again")


func test_dodge_in_time() -> void:
	await setup(3)
	lord.start_move_id(&"soul_reap", commander)
	await until_move(grasp_at() - 0.15)
	await until(func() -> bool:
		commander.is_dodging = true
		return lord.finisher() != null or lord.move_time >= grasp_at() + 0.1, 5.0)
	commander.is_dodging = false
	assert_true(lord.finisher() == null and not commander.is_grabbed(), "a dodge after the third flash slips through his hand")
	await until_move(grasp_at() + 1.0)
	assert_true(lord.can_be_targeted() and lord.pose != &"kneel", "and he is there to be struck")
	assert_true(grasp_at() - lord.own().reap_gone_after - 3.0 * lord.boss().find_move(&"soul_reap").gap >= 0.4, "there is time to answer the flash")


func test_gone() -> void:
	await setup(3)
	lord.start_move_id(&"soul_reap", commander)
	await until_move(1.4)
	var hp := lord.current_core_hp
	lord.take_damage(sword_hit(50))
	assert_true(not lord.model().visible and not lord.can_be_targeted() and lord.current_core_hp == hp and left("Node3D").any(func(n: Node) -> bool: return n.name.begins_with("Gaze")),
			"in the dark there is nothing of him but his eyes")


func test_skipped_and_still() -> void:
	for id: StringName in [&"execution", &"soul_reap"]:
		await setup(2 if id == &"execution" else 3)
		lord.start_move_id(id, commander)
		await until_move(6.0)
		for i in 35:
			await get_tree().process_frame
		if lord.finisher() != null:
			lord.finisher().stop()
		await frames(3)
		assert_true(is_free() and commander.health.hp == HP - 400 and commander.global_position.y < 0.5, "%s skipped: the same price, and all is given back" % id)
	GameState._settings[&"reduced_motion"] = true
	await setup(2)
	lord.start_move_id(&"execution", commander)
	await until_move(6.0)
	await frames(3)
	assert_true(is_free() and commander.health.hp == HP - 400, "with less motion it is over at once")
	GameState._settings.erase(&"reduced_motion")


func test_killed() -> void:
	await setup(2)
	commander.health.hp = 300
	lord.start_move_id(&"execution", commander)
	await until_move(4.0)
	assert_true(await film_over() and commander.is_dead and is_free(), "one with less than that dies of it, and is let go")
	commander.is_dead = false
	heal()


func test_when() -> void:
	await setup(3)
	lord._target = commander
	var m := lord.boss().find_move(&"soul_reap")
	lord._last_move = &"wing_glide"
	assert_true(lord._may_use(m, 8.0), "he may do it after a lesser move")
	lord._last_move = &"black_apocalypse"
	assert_true(not lord._may_use(m, 8.0), "but not right after a great one")


func test_cut() -> void:
	for id: StringName in [&"execution", &"soul_reap"]:
		await setup(2 if id == &"execution" else 3)
		lord.start_move_id(id, commander)
		await until_move(1.4)
		lord.stop_attack_sequence()
		lord._rest = 100000.0
		await frames(3)
		var clear := lord.placed().is_empty() and lord._marks.is_empty() and lord.model().visible and lord.collision_layer != 0
		await frames(130)
		assert_true(clear and lord.finisher() == null and commander.health.hp == HP, "%s cut short leaves nothing" % id)
