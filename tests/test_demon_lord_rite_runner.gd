extends DemonBossTest
## The Demon Lord's rite, on the real level: where it is held, the gate, the souls and the four shades, what each
## leaves when it is over or cut short, how the Dark Seals add to it, and the rite on its own.

var lord: DemonLord
var _marks := [0]


func run() -> void:
	EventBus.telegraph_started.connect(func(_k: StringName, _p: Vector3, _r: float, _t: float) -> void: _marks[0] += 1)
	EventBus.melee_telegraph_started.connect(func(_k: StringName, _p: Vector3, _f: Vector3, _r: float, _a: float, _w: float, _t: float) -> void: _marks[0] += 1)
	await test_rounds()
	await test_place()
	await test_gates()
	await test_souls()
	await test_black()
	await test_shadow()
	await test_chained()
	await test_brood()
	await test_cut()
	await test_alone()


func setup(notches: int = 0) -> void:
	await clean()
	await put_commander(at(31.0, 79.0))
	lord = spawn_boss(&"demon_lord", at(31.0, 95.0), true, notches) as DemonLord
	set_hp_share(lord, 0.6)
	await frames(3)
	_marks[0] = 0
	commander.health.hp = 100000


func hurt() -> bool:
	return commander.health.hp < 100000


func over(seconds: float = 25.0) -> bool:
	return await until(func() -> bool: return lord.move == null, seconds)


func reach(seconds: float) -> void:
	await until(func() -> bool: return lord.move_time >= seconds or lord.move == null, 25.0)


## Game seconds the slide to the rite takes at the start of the running move.
func lead() -> float:
	return maxf(lord._slide_end, 0.0)


func test_rounds() -> void:
	await setup(2)
	assert_true(lord.shades_left.size() == 4, "a round has the four shades")
	for id in DemonLord.SHADES:
		lord.count_shade(id)
	assert_true(lord.shades_left.size() == 2, "two seals call two of them again")
	for i in 2:
		lord.count_shade(lord.shades_left[0])
	assert_true(lord.shades_left.size() == 4, "then a new round begins")
	lord._target = commander
	lord.count_shade(&"shade_black")
	assert_true(not lord._may_use(lord.boss().find_move(&"shade_black"), 9.0) and lord._may_use(lord.boss().find_move(&"shade_brood"), 9.0),
			"a shade comes once a round")
	await setup(40)
	for id in DemonLord.SHADES:
		lord.count_shade(id)
	assert_true(lord.shades_left.size() == lord.own().notch_cap, "however many seals, no more than the cap")


func test_place() -> void:
	await setup()
	await play(lord, &"soul_drain")
	assert_true(lord.rite != Vector3.INF and flat(lord.feet(), lord.rite) < 0.5, "it slides to the place of the rite")
	assert_true(flat(lord.rite, Vector3.ZERO) >= 14.5 and flat(lord.rite, commander.global_position) < 12.0, "open ground near the commander, off the barrier")
	var stood := lord.feet()
	await frames(60)
	assert_true(flat(lord.feet(), stood) < 0.3, "and stands there")
	var first := lord.rite
	await put_commander(at(31.0, 0.0))
	await play(lord, &"soul_drain")
	assert_true(flat(lord.rite, first) > 5.0 and flat(lord.rite, commander.global_position) < 18.0, "it follows a commander that leaves")


func test_gates() -> void:
	await setup()
	lord.start_move_id(&"open_gates", commander)
	await reach(lead() + 0.5)
	var portals := left("DemonPortal")
	assert_true(portals.size() == 1 and lord._cast_bar != null and lord.ritual.gate_units_alive() == 0, "a portal opens under a bar before anyone comes out")
	var gate: Vector3 = portals[0].global_position
	assert_true(flat(gate, Vector3.ZERO) > 25.0, "at the far part of lane 1 (%.0f m)" % flat(gate, Vector3.ZERO))
	# Where each one is as it comes out.
	var came := {}
	await until(func() -> bool:
		for unit in lord.ritual._gate_units:
			if not came.has(unit):
				came[unit] = flat(unit.global_position, gate)
		return lord.move == null, 25.0)
	var count := lord.ritual.gate_units_alive()
	assert_true(count >= 2 and count <= 4 and left("DemonPortal").is_empty(), "two to four demons come out and it shuts (%d)" % count)
	assert_true(lord.ritual._gate_units.all(func(unit: Enemy) -> bool: return DarkPointGame.DEMONS.has(unit.data.id) and came[unit] < 2.0), "of this map's kinds, at the gate")
	await play(lord, &"open_gates")
	assert_true(not lord.ritual.may_open_gates(lord.boss().find_move(&"open_gates")), "not while so many are out")


func test_souls() -> void:
	await setup()
	assert_true(not lord.ritual.has_spots() and not lord._may_use(lord.boss().find_move(&"soul_drain"), 9.0), "no souls without black spots")
	for i in 3:
		rules.drop_spot(at(31.0, 100.0 + i * 5.0))
	lord._target = commander
	assert_true(lord._may_use(lord.boss().find_move(&"soul_drain"), 9.0), "with some it draws them")
	var hp := lord.current_core_hp
	await play(lord, &"soul_drain")
	assert_true(rules.spot_count() == 0 and lord.current_core_hp == hp + 3 * roundi(lord.max_core_hp * lord.own().soul_heal), "each heals a little")
	rules.drop_spot(commander.global_position)
	hp = lord.current_core_hp
	await play(lord, &"soul_drain")
	assert_true(rules.spot_count() == 0 and lord.current_core_hp == hp, "a spot the commander walks over gives nothing")
	lord.heal_core(100000)
	assert_true(lord.current_core_hp == lord.max_core_hp, "never past its maximum")


func test_black() -> void:
	await setup()
	var blind := [0.0]
	EventBus.commander_blinded.connect(func(seconds: float) -> void: blind[0] = seconds)
	lord.start_move_id(&"shade_black", commander)
	await until(func() -> bool: return _marks[0] > 0, 5.0)
	var strip := lord._marks[0]
	assert_true(strip.touches(commander.global_position, 0.3) and not hurt(), "a strip through the commander is marked")
	assert_true(lord.ritual._clears_barrier(strip), "that leaves the barrier alone")
	var seen := [false]
	await until(func() -> bool:
		for ghost: Node in left("LordGhost"):
			seen[0] = seen[0] or (ghost as Node3D).visible
		return lord.move == null, 10.0)
	assert_true(seen[0] and hurt() and blind[0] > 0.0, "the shade passes, burns and blinds")
	assert_true(left("LordGhost").is_empty() and left("DemonPool").size() == 1, "fire is left, no ghost")
	await setup()
	blind[0] = 0.0
	lord.start_move_id(&"shade_black", commander)
	await until(func() -> bool: return _marks[0] > 0, 5.0)
	strip = lord._marks[0]
	commander.global_position += strip.way.cross(Vector3.UP) * 6.0
	await over()
	assert_true(not hurt() and blind[0] == 0.0, "beside the strip nothing happens")
	commander.global_position = at(9.5, 79.0)
	var clear := true
	for i in 10:
		clear = clear and lord.ritual._clears_barrier(lord.ritual.dragon_strip(lord.boss().find_move(&"shade_black")))
	assert_true(clear, "close to the barrier too")


func test_shadow() -> void:
	await setup()
	lord.start_move_id(&"shade_shadow", commander)
	await until(func() -> bool: return lord.ritual._seeking, 6.0)
	var doubles := lord.ritual.doubles.duplicate()
	assert_true(doubles.size() == 3 and _marks[0] >= 4, "three false lords, each place marked first")
	assert_true(left("MeshInstance3D").filter(func(n: Node) -> bool: return n.name.begins_with("LordRim")).size() == 1, "the true one has a rim of its own")
	assert_true(tr(doubles[0].data.display_name_key) != doubles[0].data.display_name_key, "a false one has a name")
	await until(hurt, 6.0)
	assert_true(hurt(), "the false ones strike")
	doubles[0].take_damage(sword_hit(1))
	assert_true(doubles[0].is_dead and lord.move != null, "one hit fells one")
	lord.take_damage(sword_hit(5))
	assert_true(lord.pose == &"kneel" and lord.ritual.doubles.is_empty(), "a hit on the true one ends it")
	await over()
	await frames(30)
	assert_true(left("LordDouble").is_empty() and lord.placed().is_empty(), "none is left")
	await setup()
	lord.start_move_id(&"shade_shadow", commander)
	await until(func() -> bool: return lord.ritual._seeking, 6.0)
	for false_lord in lord.ritual.doubles.duplicate():
		false_lord.take_damage(sword_hit(1))
	await frames(4)
	assert_true(lord.pose == &"kneel", "so does the fall of the last false one")
	await setup()
	lord.start_move_id(&"shade_shadow", commander)
	assert_true(await over(), "and so does time")
	await frames(30)
	assert_true(left("LordDouble").is_empty(), "with none left either")


func cage() -> LordCage:
	var found := left("LordCage")
	return found[0] as LordCage if not found.is_empty() else null


func test_chained() -> void:
	await setup()
	lord.start_move_id(&"shade_chained", commander)
	await until(func() -> bool: return cage() != null, 5.0)
	assert_true(_marks[0] == 1 and not cage().shut, "chains run in over a marked circle")
	await until(func() -> bool: return cage() != null and cage().shut, 5.0)
	var middle := cage().global_position
	var chains := lord.placed().filter(func(n: Node) -> bool: return n is DemonProp)
	assert_true(chains.size() == 4 and not hurt(), "and shut")
	commander.global_position = middle + at(1.0, 169.0) * 6.0
	await until(hurt, 1.0)
	assert_true(hurt(), "leaving hurts")
	await frames(35)
	assert_true(flat(commander.global_position, middle) < 5.5, "and drags the commander back (%.1f m)" % flat(commander.global_position, middle))
	for i in lord.own().chain_hits:
		assert_true(cage() != null, "the chain holds for hit %d" % (i + 1))
		chains[0].take_damage(sword_hit(50))
	await frames(3)
	assert_true(cage() == null and lord.placed().is_empty() and lord.pose == &"kneel", "one chain cut opens it all")
	await setup()
	lord.start_move_id(&"shade_chained", commander)
	await until(func() -> bool: return cage() != null, 5.0)
	commander.global_position = at(31.0, 45.0)
	await over(4.0)
	assert_true(lord.move == null and not hurt() and lord.placed().is_empty(), "nothing shuts round who has left")
	await setup()
	lord.start_move_id(&"shade_chained", commander)
	assert_true(await over(14.0) and hurt(), "left alone it opens by itself, after some blows inside")
	assert_true(lord.placed().is_empty(), "without a chain left")


func test_brood() -> void:
	await setup()
	lord.start_move_id(&"shade_brood", commander)
	await reach(lead() + 0.6)
	assert_true(_marks[0] >= 1 and left("DragonEgg").is_empty(), "circles come before the eggs")
	await over()
	var eggs := left("DragonEgg")
	assert_true(eggs.size() == 3, "three eggs lie round the commander (%d)" % eggs.size())
	assert_true(eggs.all(func(egg: Node) -> bool: return egg.layer == lord and flat(egg.global_position, commander.global_position) < 7.0), "of this lord's")
	lord.kill_as_commander()
	await frames(4)
	assert_true(left("DragonEgg").all(func(egg: Node) -> bool: return egg.is_dead), "they go when it dies")


func test_cut() -> void:
	for id: StringName in DemonLord.SHADES + [&"open_gates", &"soul_drain"] as Array[StringName]:
		for late: float in [0.5, 2.0]:
			await setup()
			for i in 6:
				rules.drop_spot(at(28.0, 110.0 + i * 3.0))
			lord.start_move_id(id, commander)
			await reach(lead() + late)
			lord.stop_attack_sequence()
			# Nothing of its own accord while the test looks for what the cut move still does.
			lord._rest = 100000.0
			commander.health.hp = 100000
			await frames(4)
			var clear := lord.placed().is_empty() and lord._marks.is_empty() and lord._cast_bar == null and lord.lift == 0.0 and lord.collision_layer != 0
			for node in left("DemonPool"):
				node.queue_free()
			commander.health.hp = 100000
			await until(func() -> bool: return false, 1.6)
			var gone := left("LordGhost").is_empty() and left("LordDouble").is_empty() and left("LordCage").is_empty() and left("DemonPortal").is_empty()
			assert_true(clear and gone and (id == &"open_gates" or not hurt()), "%s cut at %.1f s leaves nothing" % [id, late])


func test_alone() -> void:
	await setup(1)
	var played := {}
	lord.move_started.connect(func(id: StringName) -> void: played[id] = true)
	lord._rest = 0.0
	var least := [INF]
	await until(func() -> bool:
		least[0] = minf(least[0], lord.barrier_gap(lord.feet()))
		return false, 32.0)
	assert_true(played.size() >= 4 and played.keys().any(func(id: StringName) -> bool: return DemonLord.SHADES.has(id)), "it holds the rite by itself: %s" % [played.keys()])
	assert_true(least[0] > 1.0, "away from the barrier")
	await clean()
