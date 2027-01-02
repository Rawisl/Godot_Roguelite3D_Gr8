extends DemonBossTest
## The Demon Lord's last stage, on the real level: each move strikes who stands wrong and misses who does what it asks
## for, the echoes that do a blow again, what becomes of the pillars, what a cut move leaves, how he comes back on film
## and off it, and the stage on its own.

const MOVES: Array[StringName] = [&"wing_glide", &"pounce", &"lord_slashes", &"abyss_breath", &"black_apocalypse"]
const Film := preload("res://levels/cave/enemies/boss_break_cutscene.gd")

var lord: DemonLord


func run() -> void:
	await test_dash()
	await test_dash_into_pillar()
	await test_leap()
	await test_slashes()
	await test_breath()
	await test_apocalypse()
	await test_cut()
	await test_alone()
	await test_filmed_return()


func setup(gap: float = 8.0, share: float = 1.0) -> void:
	await clean()
	StonePillars.find(get_tree()).restore()
	await put_commander(at(31.0, 79.0))
	lord = spawn_boss(&"demon_lord", at(31.0, 79.0) + at(1.0, 169.0) * gap) as DemonLord
	lord.put_in_stage(3)
	if share < 1.0:
		set_hp_share(lord, share)
	lord._rest = 100000.0
	await frames(3)
	heal()


func heal() -> void:
	commander.health.hp = 100000


func hurt() -> bool:
	return commander.health.hp < 100000


func until_move(seconds: float) -> void:
	await until(func() -> bool: return lord.move == null or lord.move_time >= seconds, 25.0)


func over() -> void:
	await until(func() -> bool: return lord.move == null, 25.0)


## A move with other numbers than its own.
func with(id: StringName, changes: Dictionary) -> DemonBossMove:
	var m := lord.boss().find_move(id).duplicate() as DemonBossMove
	for name: StringName in changes:
		m.set(name, changes[name])
	return m


func test_dash() -> void:
	await setup()
	var from := lord.feet()
	lord.start_move(with(&"wing_glide", {&"hits": 1}), commander)
	assert_true(lord._marks.size() == 1 and lord.feet().is_equal_approx(from), "the dash warns before it goes")
	await until_move(1.6)
	assert_true(hurt() and flat(from, lord.feet()) > 9.0 and left("LordEcho").size() == 1, "it goes through the commander and leaves its echo behind")
	heal()
	await until_move(2.8)
	assert_true(hurt(), "which goes the same way once more")
	await over()
	await frames(30)
	assert_true(left("LordEcho").is_empty() and lord.lift == 0.0 and lord.collision_layer != 0, "then it is gone and he stands")
	await setup()
	lord.start_move(with(&"wing_glide", {&"hits": 1}), commander)
	commander.global_position += lord._facing().cross(Vector3.UP) * 4.0
	await over()
	assert_true(not hurt(), "to the side of it neither strikes")
	await setup()
	lord.start_move(with(&"wing_glide", {&"hits": 1}), commander)
	var aside := lord._facing().cross(Vector3.UP) * 4.0
	commander.global_position += aside
	await until_move(1.6)
	commander.global_position -= aside
	await over()
	assert_true(hurt(), "who steps back too early meets the echo")


## A pillar of the map between the two, the lord so far before it.
func by_pillar(gap: float) -> CollisionShape3D:
	var pillar := get_tree().get_nodes_in_group(StonePillars.GROUP).filter(func(p: Node) -> bool: return p.name == &"Pillar7")[0] as CollisionShape3D
	var middle := pillar.global_position * Vector3(1.0, 0.0, 1.0)
	var way := middle.normalized().cross(Vector3.UP)
	lord.global_position = middle - way * gap
	commander.global_position = middle + way * 3.0
	await frames(2)
	return pillar


func test_dash_into_pillar() -> void:
	await setup()
	var pillar := await by_pillar(7.0)
	lord.start_move(with(&"wing_glide", {&"hits": 1}), commander)
	await until_move(1.7)
	assert_true(not hurt() and not pillar.is_in_group(StonePillars.GROUP), "a pillar stops the dash and falls")


func test_leap() -> void:
	var m: DemonBossMove
	await setup()
	lord.start_move_id(&"pounce", commander)
	m = lord.move
	var land := m.duration + m.windup
	await until_move(1.0)
	assert_true(lord.lift > 1.0 and flat(lord.feet(), commander.global_position) < 4.0, "it leaps after the commander")
	var hp := lord.current_core_hp
	lord.take_damage(sword_hit(20))
	assert_true(lord.current_core_hp < hp, "the sword still reaches it")
	var lowest := [lord.global_position.y]
	var watch := func() -> void: lowest[0] = minf(lowest[0], lord.global_position.y)
	get_tree().physics_frame.connect(watch)
	await until_move(land + 0.1)
	assert_true(hurt() and lord.lift == 0.0, "it lands on who stays")
	await over()
	get_tree().physics_frame.disconnect(watch)
	assert_true(lowest[0] > -0.2 and lord.is_on_floor(), "and never sinks into the ground (%.2f m)" % lowest[0])
	var wave := land + lord.own().leap_wave_after
	# Out, in, and out again.
	await setup()
	lord.start_move_id(&"pounce", commander)
	await until_move(m.duration + 0.1)
	commander.global_position = lord.feet() + at(1.0, 79.0) * 7.0
	await until_move(land + 0.1)
	assert_true(not hurt(), "out of the circle it misses")
	commander.global_position = lord.feet() + at(1.0, 79.0) * 3.0
	await until_move(wave + 0.1)
	assert_true(not hurt(), "the ring that runs out leaves the middle alone")
	commander.global_position = lord.feet() + at(1.0, 79.0) * 7.0
	await over()
	assert_true(not hurt(), "and the echo strikes only the middle")
	await setup()
	lord.start_move_id(&"pounce", commander)
	await until_move(m.duration + 0.1)
	commander.global_position = lord.feet() + at(1.0, 79.0) * 7.0
	await until_move(wave + 0.1)
	assert_true(hurt(), "who stays out meets the ring")
	heal()
	commander.global_position = lord.feet() + at(1.0, 79.0) * 3.0
	await until_move(wave + 1.4)
	assert_true(hurt(), "who stays in meets the echo")


func test_slashes() -> void:
	await setup(6.0)
	lord.start_move_id(&"lord_slashes", commander)
	var order: Array[bool] = []
	var struck := [0]
	var known := [null]
	await until(func() -> bool:
		if not lord._marks.is_empty() and lord._marks[0] != known[0]:
			known[0] = lord._marks[0]
			var is_far: bool = lord._marks[0].inner > 0.0
			order.append(is_far)
			# Where this one does not reach.
			commander.global_position = lord.feet() + lord._facing() * (2.8 if is_far else 7.5)
		if hurt():
			struck[0] += 1
		return lord.move == null, 25.0)
	assert_true(order.size() == 6 and order.slice(0, 3) == order.slice(3, 6), "three cuts, and its echo does them in the same order: %s" % [order])
	assert_true(order.slice(0, 3).has(true) and order.slice(0, 3).has(false), "not all of one kind")
	assert_true(struck[0] == 0, "who reads them is never struck")
	for gap: float in [2.8, 8.0]:
		await setup(gap)
		lord.start_move_id(&"lord_slashes", commander)
		await over()
		assert_true(hurt(), "who stays at %.1f m is" % gap)


func test_breath() -> void:
	await setup(10.0)
	lord.start_move_id(&"abyss_breath", commander)
	await over()
	assert_true(hurt(), "the breath strikes who stands before it")
	await setup(10.0)
	lord.start_move_id(&"abyss_breath", commander)
	commander.global_position = lord.feet() - lord._facing() * 4.0
	await over()
	assert_true(not hurt(), "behind it nobody is struck")
	# Close to it a run keeps ahead of the beam, far off none does.
	var m := lord.boss().find_move(&"abyss_breath")
	var turns := deg_to_rad(m.arc_deg) / m.duration
	assert_true(turns * 3.5 < 6.0 and turns * 9.0 > 6.0, "it is outrun only close by")
	await setup()
	var pillar := await by_pillar(7.0)
	lord.start_move_id(&"abyss_breath", commander)
	await over()
	assert_true(not hurt() and not pillar.is_in_group(StonePillars.GROUP), "a pillar stops it once, and falls")


func test_apocalypse() -> void:
	await setup(8.0, 0.2)
	var m := lord.boss().find_move(&"black_apocalypse")
	lord._target = commander
	assert_true(lord._may_use(m, 8.0), "below a quarter of its HP it may end it all")
	set_hp_share(lord, 0.4)
	assert_true(not lord._may_use(m, 8.0), "above it never")
	set_hp_share(lord, 0.2)
	var pillar := await by_pillar(7.0)
	lord.start_move_id(&"black_apocalypse", commander)
	await until_move(m.windup + 0.1)
	assert_true(hurt() and not pillar.is_in_group(StonePillars.GROUP), "not even a pillar helps, and it falls")
	await setup(8.0, 0.2)
	lord.start_move_id(&"black_apocalypse", commander)
	commander.global_position = lord.feet() + lord._facing() * 3.5
	await until_move(m.windup + 0.1)
	assert_true(not hurt(), "at its feet it is safe")
	await until_move(m.windup + 1.5)
	assert_true(lord.pose == &"kneel" and m.recover >= 3.0, "then it kneels, worn out")
	assert_true((m.size - lord.own().ruin_hole - 4.0) <= (m.windup - 0.4) * 6.0, "from the edge of it there is time to come in")


func test_cut() -> void:
	for id in MOVES:
		await setup(6.0)
		lord.start_move_id(id, commander)
		await until_move(1.3)
		heal()
		lord.stop_attack_sequence()
		lord._rest = 100000.0
		await frames(3)
		var clear := lord.placed().is_empty() and lord.lift == 0.0 and lord.collision_layer != 0 and lord._marks.is_empty() and left("LordEcho").is_empty()
		await frames(130)
		assert_true(clear and not hurt(), "%s cut short leaves nothing" % id)


func test_alone() -> void:
	await setup(8.0)
	var played := {}
	var worst := [INF]
	lord.move_started.connect(func(id: StringName) -> void: played[id] = true)
	lord._rest = 0.0
	await until(func() -> bool:
		worst[0] = minf(worst[0], lord.barrier_gap(lord.feet()))
		return played.size() >= 4, 80.0)
	assert_true(played.size() >= 4 and worst[0] > 0.5, "by itself it plays all of them, never in the barrier: %s" % [played.keys()])


## With somebody to film it he comes back before the lens, and the same when that is skipped.
func test_filmed_return() -> void:
	var film := Film.new()
	add_child(film)
	film.add_to_group(StagedBoss.BREAK_STAGE)
	var view := Camera3D.new()
	add_child(view)
	view.make_current()
	for is_skipped: bool in [false, true]:
		await clean()
		await put_commander(at(31.0, 79.0))
		lord = spawn_boss(&"demon_lord", at(31.0, 95.0)) as DemonLord
		lord._enter_stage(2)
		set_hp_share(lord, 0.05)
		await frames(3)
		lord.take_damage(sword_hit(5000))
		await until(func() -> bool: return film.playing, 8.0)
		assert_true(film.playing and lord.is_down() and lord.stage == 2, "he stirs before the lens")
		if is_skipped:
			for i in 40:
				await get_tree().process_frame
			film.stop()
		for i in 900:
			if not film.playing:
				break
			await get_tree().process_frame
		assert_true(not film.playing and not TimeManager.is_paused and lord.stage == 3 and lord.current_core_hp == 1400 and not lord.is_down(),
				"%she stands in his last stage with all of his HP" % ("skipped, " if is_skipped else ""))
	view.queue_free()
	film.queue_free()
	await clean()
