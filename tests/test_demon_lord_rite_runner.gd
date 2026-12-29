extends DemonBossTest
## The Demon Lord's second stage, on the real level: when the sun burns and which ground, what a pillar stops, the stones
## it raises, the pit and the cracks, who is struck by them, what is left when a move is cut short, and the stage on its own.

const MOVES: Array[StringName] = [&"eclipse", &"abyss_eye", &"abyss_pit", &"abyss_rifts", &"shadow_claws", &"dusk_blades"]
const RUN_SPEED := 6.0

var lord: DemonLord


func run() -> void:
	await test_when_the_sun_burns()
	await test_near_and_far()
	await test_pillar_against_the_sun()
	await test_eye()
	await test_pit()
	await test_rifts()
	await test_claws()
	await test_sword()
	await test_who_is_struck()
	await test_cut()
	await test_alone()


func setup(gap: float = 8.0, notches: int = 0) -> void:
	await clean()
	StonePillars.find(get_tree()).restore()
	await put_commander(at(31.0, 79.0))
	lord = spawn_boss(&"demon_lord", at(31.0, 79.0) + at(1.0, 169.0) * gap, true, notches) as DemonLord
	set_hp_share(lord, 0.45)
	await frames(3)
	commander.health.hp = 100000


func hurt() -> bool:
	return commander.health.hp < 100000


func over() -> bool:
	return await until(func() -> bool: return lord.move == null, 25.0)


## One beat of the sun over the ground that is asked for.
func burn(is_outer: bool) -> void:
	var one := lord.boss().find_move(&"eclipse").duplicate() as DemonBossMove
	one.hits = 1
	for i in 30:
		lord.start_move(one, commander)
		if (lord._marks[0].inner > 0.0) == is_outer:
			return
		lord.stop_attack_sequence()


func test_when_the_sun_burns() -> void:
	await setup()
	assert_true(lord.stage == 2 and lord.eclipse.sun != null, "a black sun stands over the rite")
	lord._target = commander
	assert_true(lord._choose(8.0).id == &"eclipse", "the rite begins with it")
	lord.eclipse.count(lord.boss().find_move(&"eclipse"))
	assert_true(lord._choose(8.0).id != &"eclipse", "it does not burn twice in a row")
	lord.eclipse.count(lord.boss().find_move(&"abyss_pit"))
	assert_true(not lord.eclipse.is_due(), "nor after one move")
	lord.eclipse.count(lord.boss().find_move(&"abyss_pit"))
	assert_true(lord._choose(8.0).id == &"eclipse", "but after two")
	var m := lord.boss().find_move(&"eclipse")
	assert_true(lord.eclipse.beats_of(m) == 3, "three beats")
	lord.notches = 9
	assert_true(lord.eclipse.beats_of(m) == 5, "and two more at the most for its seals")
	lord._target = barrier
	assert_true(not lord._may_use(m, 3.0) and lord._may_use(lord.boss().find_move(&"great_cleave"), 3.0), "the sword is for the barrier")
	lord._target = commander
	assert_true(not lord._may_use(lord.boss().find_move(&"great_cleave"), 3.0), "and not for the commander any more")
	lord.put_in_stage(3)
	await frames(100)
	assert_true(lord.find_child("Sun", true, false) == null, "in the last stage the sun is gone")


func test_near_and_far() -> void:
	for row: Array in [[false, 3.5, true], [false, 9.0, false], [true, 12.0, true], [true, 5.5, false]]:
		await setup(row[1])
		burn(row[0])
		assert_true(lord._marks.size() == 1 and not hurt(), "the ground is marked first")
		await over()
		assert_true(hurt() == row[2], "%s ground, %.1f m off: %s" % ["far" if row[0] else "near", row[1], "struck" if row[2] else "safe"])
	# From the worst place a run and one dodge get out in time.
	var m := lord.boss().find_move(&"eclipse")
	var own := lord.own()
	assert_true((own.eclipse_reach - 4.0 - m.size) <= (m.windup - 0.4) * RUN_SPEED + 4.0, "from 18 m off there is time to come in")


## Puts a pillar of the map between the two, the commander so far behind it. Returns the pillar.
func behind_pillar(gap: float = 7.0) -> CollisionShape3D:
	var pillar := get_tree().get_nodes_in_group(StonePillars.GROUP).filter(func(p: Node) -> bool: return p.name == &"Pillar7")[0] as CollisionShape3D
	var middle := pillar.global_position * Vector3(1.0, 0.0, 1.0)
	var way := middle.normalized().cross(Vector3.UP)
	lord.global_position = middle - way * gap
	commander.global_position = middle + way * 3.0
	await frames(2)
	return pillar


func test_pillar_against_the_sun() -> void:
	await setup()
	var pillar := await behind_pillar()
	burn(true)
	assert_true(not left("LordShelter").is_empty(), "the safe ground behind it is shown")
	await over()
	assert_true(not hurt() and not pillar.is_in_group(StonePillars.GROUP), "a pillar stops the far fire once, and falls")


func test_eye() -> void:
	await setup(8.0)
	lord.start_move_id(&"abyss_eye", commander)
	await frames(3)
	assert_true(left("RaisedPillar").size() == 2 and left("LordEye").size() == 1, "it opens its eye, and two stones come up")
	for stone: RaisedPillar in left("RaisedPillar"):
		assert_true(flat(stone.global_position, commander.global_position) < 4.6, "within reach of the commander")
	await until(func() -> bool: return lord.move_time >= 2.7, 6.0)
	assert_true(hurt() and commander.is_stunned, "in the open its look strikes and stuns")
	await over()
	await frames(60)
	assert_true(left("RaisedPillar").is_empty() and left("LordEye").is_empty(), "then the stones are gone")
	commander.status.clear()
	await setup(8.0)
	lord.start_move_id(&"abyss_eye", commander)
	await frames(3)
	var stone := left("RaisedPillar")[0] as RaisedPillar
	var out := (stone.global_position - lord.feet()).normalized()
	commander.global_position = stone.global_position + out * 2.4
	await frames(3)
	assert_true(lord.eclipse.is_hidden(commander), "behind a stone nobody is seen")
	await over()
	assert_true(not hurt() and not commander.is_stunned and not is_instance_valid(stone), "nor struck, and the stone falls for it")
	await setup(8.0)
	var pillar := await behind_pillar()
	lord.start_move_id(&"abyss_eye", commander)
	await over()
	assert_true(not hurt() and not pillar.is_in_group(StonePillars.GROUP), "a pillar of the map does as well")


func test_pit() -> void:
	await setup(12.0)
	lord.start_move_id(&"abyss_pit", commander)
	await over()
	assert_true(hurt(), "who stands still is drawn in from 12 m off and struck")
	await setup(3.0)
	lord.start_move_id(&"abyss_pit", commander)
	var way := (commander.global_position - lord.feet()).normalized()
	await until(func() -> bool:
		if lord.move != null and lord.move_time > 0.4 and lord.move_time < 2.8:
			commander.global_position += way * RUN_SPEED * get_physics_process_delta_time()
		return lord.move == null or lord.move_time >= 2.9, 10.0)
	assert_true(not hurt(), "who runs from its feet gets out (%.1f m)" % flat(commander.global_position, lord.feet()))
	commander.global_position = lord.feet() + way * 6.0
	await over()
	assert_true(not hurt(), "and back on the ground that has burst the ring behind it does not reach")
	await setup(12.0)
	lord.start_move_id(&"abyss_pit", commander)
	await until(func() -> bool:
		commander.global_position = lord.feet() + way * 12.0
		return lord.move == null, 10.0)
	assert_true(hurt(), "who stays outside is caught by the ring")


func test_rifts() -> void:
	await setup(8.0)
	lord.start_move_id(&"abyss_rifts", commander)
	assert_true(lord._marks.size() == 6, "six cracks are marked")
	await until(func() -> bool: return lord.move_time >= 1.25, 5.0)
	assert_true(hurt(), "one of them runs through the commander")
	await setup(8.0)
	lord.start_move_id(&"abyss_rifts", commander)
	var out := lord._facing()
	commander.global_position = lord.feet() + out.rotated(Vector3.UP, PI / 6.0) * 6.0
	await until(func() -> bool: return lord.move_time >= 1.25, 5.0)
	assert_true(not hurt(), "between two of them it is safe")
	await until(func() -> bool: return lord.move_time >= 2.6, 5.0)
	assert_true(hurt(), "until the second six come up there")
	await setup(8.0)
	lord.start_move_id(&"abyss_rifts", commander)
	commander.global_position = lord.feet() + out.rotated(Vector3.UP, PI / 6.0) * 6.0
	await until(func() -> bool: return lord.move_time >= 1.25, 5.0)
	commander.global_position = lord.feet() + lord._facing() * 6.0
	await over()
	assert_true(not hurt(), "who changes places in time is never struck")
	await setup()
	var pillar := await behind_pillar(8.0)
	lord.start_move_id(&"abyss_rifts", commander)
	await until(func() -> bool: return lord.move_time >= 1.25, 5.0)
	assert_true(not hurt() and not pillar.is_in_group(StonePillars.GROUP), "a pillar stops a crack, and falls")


## It comes up by the commander four times, warns each time, and hits who stays and not who is out of reach by then.
func test_claws() -> void:
	for stays: bool in [true, false]:
		await setup(14.0)
		lord.start_move_id(&"shadow_claws", commander)
		var seen := {"gone": 0, "marks": 0, "near": 0, "blows": 0, "was_gone": false, "was_marked": false}
		await until(func() -> bool:
			var is_marked := not lord._marks.is_empty()
			if lord._is_gone and not seen.was_gone:
				seen.gone += 1
			if is_marked and not seen.was_marked:
				seen.marks += 1
				seen.near += int(flat(commander.global_position, lord.feet()) < 4.5 and not hurt() or stays)
				if not stays:
					commander.global_position = lord.feet() - lord._facing() * 8.0
			seen.was_gone = lord._is_gone
			seen.was_marked = is_marked
			return lord.move == null, 12.0)
		assert_true(seen.gone == 4 and seen.marks == 4 and seen.near == 4, "four times out of its shadow, close by, with a warning: %s" % [seen])
		assert_true(hurt() == stays, "its claw hits who stays" if stays else "and misses who gets out of its reach")
		assert_true(not lord._is_gone and lord.collision_layer != 0 and left("LordShadow").is_empty(), "then it is all there again")
	await setup(14.0)
	lord.start_move_id(&"shadow_claws", commander)
	await until(func() -> bool: return lord._is_gone, 3.0)
	lord.stop_attack_sequence()
	await frames(3)
	assert_true(not lord._is_gone and lord.collision_layer != 0 and lord.placed().is_empty(), "cut short in its shadow it stands there again")


## One line, all before it, three lines: each has its own way out, and who stays is cut.
func test_sword() -> void:
	await setup(6.0)
	lord.start_move_id(&"dusk_blades", commander)
	await over()
	assert_true(hurt(), "its sword hits who stays")
	await setup(6.0)
	var seen := {"cuts": 0, "lines": []}
	lord.start_move_id(&"dusk_blades", commander)
	var was := 0
	for i in 600:
		if lord.move == null:
			break
		var now := lord._marks.size()
		if now > 0 and was == 0:
			seen.lines.append(now)
			var ahead := lord._facing()
			# Aside of the line, out behind it, and between two of the three.
			var ways: Array[Vector3] = [ahead.cross(Vector3.UP) * 5.0, ahead * -5.0, ahead.rotated(Vector3.UP, deg_to_rad(16.0)) * 11.0]
			commander.global_position = lord.feet() + ways[seen.cuts % 3]
			seen.cuts += 1
		was = now
		await get_tree().physics_frame
	assert_true(seen.lines == [1, 1, 3] and not hurt(), "each cut has a way out: %s" % [seen])


## Nothing of the rite is meant for the barrier: it only feels the aftershock of a blow that reaches it.
func test_who_is_struck() -> void:
	await setup()
	lord.global_position = at(15.0, 79.0)
	commander.global_position = at(27.0, 79.0)
	await frames(2)
	var hp := barrier.health.hp
	burn(true)
	await over()
	lord.start_move_id(&"abyss_pit", commander)
	await over()
	var lost := float(hp - barrier.health.hp) / barrier.health.max_hp
	assert_true(hurt() and lost <= 2.0 * lord.own().aftershock_share + 0.0001, "the barrier only feels an aftershock of each of the two (%.3f)" % lost)


func test_cut() -> void:
	for id in MOVES:
		await setup(6.0)
		lord.start_move_id(id, commander)
		await until(func() -> bool: return lord.move_time >= 0.5, 5.0)
		lord.stop_attack_sequence()
		lord._rest = 100000.0
		await frames(3)
		var clear := lord.placed().is_empty() and lord._marks.is_empty() and left("RaisedPillar").is_empty()
		await frames(160)
		assert_true(clear and not hurt() and not commander.is_stunned, "%s cut short leaves nothing" % id)


func test_alone() -> void:
	await setup(8.0)
	var played: Array[StringName] = []
	lord.move_started.connect(func(id: StringName) -> void: played.append(id))
	lord._rest = 0.0
	await until(func() -> bool: return played.size() >= 7, 90.0)
	assert_true(played.size() >= 7 and played[0] == &"eclipse" and played[3] == &"eclipse" and played[6] == &"eclipse", "by itself the sun burns every third move: %s" % [played])
	await clean()
