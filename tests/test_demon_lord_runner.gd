extends DemonBossTest
## The Demon Lord in its armour, on the real level: each move warns, hits who stays, misses who
## leaves and leaves nothing behind when it is cut short; the stages; the fight on its own. The rite and the true body have runners of their own.

const CENTRE := Vector2(31.0, 79.0)

var lord: DemonLord
var _marks: Array = []


## Every cue moves the camera here, not only those of one or two moves: how each is felt is under test.
var _whole_feel := load("res://data/bosses/demon/demon_lord_feel.tres") as BossFeel


func run() -> void:
	_whole_feel.shaking.clear()
	EventBus.telegraph_started.connect(func(kind: StringName, _p: Vector3, _r: float, _t: float) -> void: _marks.append(kind))
	EventBus.band_telegraph_started.connect(func(kind: StringName, _p: Vector3, _i: float, _r: float, _t: float) -> void: _marks.append(kind))
	EventBus.melee_telegraph_started.connect(func(kind: StringName, _p: Vector3, _f: Vector3, _r: float, _a: float, _w: float, _t: float) -> void:
		_marks.append(kind))
	test_data()
	await test_armour_moves()
	await test_whirl()
	await test_hammer()
	await test_sides()
	await test_plates()
	await test_charge()
	await test_pillars()
	await test_cut()
	await test_stages()
	await test_feet()
	await test_feel()
	await test_call()
	await test_aftershock()
	await test_voice_and_weight()
	await test_alone()
	await test_false_death()
	await test_seals_of_the_run()


## The lord in the open crossway with the commander so many metres from it, at a share of its HP.
func setup(gap: float, share: float = 1.0, notches: int = 0) -> void:
	await clean()
	await put_commander(at(CENTRE.x, CENTRE.y))
	lord = spawn_boss(&"demon_lord", at(CENTRE.x, CENTRE.y) + side() * gap, true, notches) as DemonLord
	if share < 0.5:
		# The true body has a whole bar of its own.
		lord.put_in_stage(3)
	if share < 1.0:
		set_hp_share(lord, share)
	await frames(3)
	_marks.clear()
	commander.health.hp = 100000


## Along the ring road, square to the way out from the barrier.
func side() -> Vector3:
	return at(1.0, CENTRE.y + 90.0)


func hurt() -> bool:
	return commander.health.hp < 100000


## Starts a move and takes the commander far off as soon as it warned.
func play_and_leave(id: StringName, seconds: float = 0.1) -> void:
	lord.start_move_id(id, commander)
	await until(func() -> bool: return lord.move_time >= seconds, 5.0)
	commander.global_position = at(31.0, 40.0)
	await until(func() -> bool: return lord.move == null, 25.0)


func over() -> bool:
	return await until(func() -> bool: return lord.move == null, 25.0)


func test_data() -> void:
	var data := load("res://data/bosses/demon/demon_lord.tres") as DemonLordData
	var ids := {}
	var sound := true
	for m in data.moves:
		ids[m.id] = true
		sound = sound and (m.windup >= 0.6 or m.id == &"soul_reap") and m.power <= 2.2
	assert_true(ids.size() == 19 and sound, "nineteen moves, none without a wind-up")
	var poses := preload("res://entities/enemy/demon/boss/demon_lord/lord_poses.gd")
	assert_true(data.moves.all(func(m: DemonBossMove) -> bool: return poses.POSES.has(m.pose)), "each with a pose that it knows")
	assert_true(data.armor_hp + data.core_hp == 1400 and is_equal_approx(data.armor_hp / 1400.0, 1.0 - data.stages[0]), "the armour is the first stage")


## Each hits who stays where it strikes and misses who does what it asks for.
func test_armour_moves() -> void:
	var stays := {&"great_cleave": 2.8, &"wide_sweep": 6.0, &"armour_stomp": 2.8}
	for id: StringName in stays:
		await setup(stays[id])
		lord.start_move_id(id, commander)
		assert_true(_marks.any(DemonArea.is_mark) and not hurt(), "%s warns first" % id)
		await over()
		assert_true(hurt(), "%s hits who stays" % id)
		await setup(stays[id])
		await play_and_leave(id)
		assert_true(not hurt(), "%s misses who leaves" % id)
	await setup(6.0)
	lord.start_move_id(&"wide_sweep", commander)
	commander.global_position = lord.feet() + lord._facing() * 3.2
	await over()
	assert_true(not hurt(), "close up to it the sweep goes over the commander")


## A sweep takes it all the way round, and leaves it facing the way it did.
func test_whirl() -> void:
	await setup(6.0)
	var model := lord.find_child("DemonLordModel", true, false) as DemonLordModel
	lord.start_move_id(&"wide_sweep", commander)
	var behind := [false]
	await until(func() -> bool:
		behind[0] = behind[0] or cos(model.rotation.y) < -0.5
		return lord.move == null, 6.0)
	await frames(20)
	assert_true(behind[0] and absf(wrapf(model.rotation.y, -PI, PI)) < 0.2, "the sweep turns it once round")


## Out of the first ring and in after it is safe, and so is the side that a blow has just struck. The hammer is
## gone with the armour.
func test_hammer() -> void:
	await setup(7.5)
	var gap := lord.own().quake_rings[0]
	lord.start_move_id(&"hammer_quake", commander)
	await until(func() -> bool: return lord.move_time >= lord.move.windup + 0.05, 4.0)
	assert_true(not hurt(), "out of the first ring the hammer does not reach")
	commander.global_position = lord.feet() + lord._facing() * (gap - 2.0)
	await until(func() -> bool: return lord.armour.is_open(), 6.0)
	assert_true(not hurt(), "then it is safe near by")
	await setup(3.0)
	lord.start_move_id(&"hammer_quake", commander)
	await over()
	assert_true(hurt(), "who stays at its feet is struck")
	for is_left: bool in [true, false]:
		await setup(3.0)
		lord.start_move_id(&"twin_blows", commander)
		await frames(3)
		var right := lord._facing().cross(Vector3.UP)
		commander.global_position = lord.feet() + right * (-4.0 if is_left else 4.0)
		await until(func() -> bool: return lord.move_time >= lord.move.windup + 0.05, 4.0)
		assert_true(hurt() == is_left, "the hammer strikes its left, not its right")
	await setup(9.0)
	var model := lord.find_child("DemonLordModel", true, false) as DemonLordModel
	var claw := model.find_child("HandL", true, false) as Node3D
	assert_true(model.hammer().visible and not claw.visible, "it holds the hammer")
	set_hp_share(lord, 0.4)
	await frames(3)
	assert_true(lord.stage == 2 and not model.hammer().visible and claw.visible, "without its armour it has a claw instead")


func test_sides() -> void:
	await setup(3.0)
	var armour := lord.armour
	var ahead := lord._facing()
	assert_true(armour.side_of(lord.feet() + ahead) == LordArmour.Flank.FRONT and armour.side_of(lord.feet() - ahead) == LordArmour.Flank.BACK, "ahead and behind")
	assert_true(armour.side_of(lord.feet() + ahead.cross(Vector3.UP)) == LordArmour.Flank.RIGHT, "its right hand is its right side")
	await frames(3)
	assert_true(armour.compass != null, "the ring lies under it")
	for id: StringName in LordArmour.OPENS:
		await setup(9.0 if id == &"lord_charge" else 3.0)
		lord.start_move_id(id, commander)
		await until(func() -> bool: return lord.armour.is_open(), 5.0)
		var side: int = LordArmour.OPENS[id]
		var yaw := lord.rotation.y
		assert_true(lord.armour.left[side] > lord.own().open_seconds - 0.5 and lord.armour.left.filter(func(t: float) -> bool: return t > 0.0).size() == 1, "%s opens its own side" % id)
		await frames(40)
		commander.global_position = lord.feet() + lord.armour.middle_of(side) * 3.0
		await frames(3)
		assert_true(is_equal_approx(yaw, lord.rotation.y) and lord.armour.open_side_at(commander.global_position) == side, "%s: it stands still for a moment" % id)
		assert_true(lord.pose != &"kneel", "%s: on its feet" % id)
		lord._rest = 0.0
		await over()
		assert_true(lord.armour.is_open(), "%s: the side is still open as it fights on" % id)
		lord._rest = 100000.0
		await until(func() -> bool: return not lord.armour.is_open(), 6.0)
		assert_true(not lord.armour.is_open(), "%s: then it shuts" % id)


## What the armour lets through from each place, and what becomes of a plate.
func test_plates() -> void:
	await setup(3.0)
	lord.start_move_id(&"armour_stomp", commander)
	await until(func() -> bool: return lord.armour.is_open(), 5.0)
	var side := LordArmour.Flank.FRONT
	commander.global_position = lord.feet() + lord.armour.middle_of(side) * 3.0
	var tower_hit := DamageInfo.new(10, Enums.DamageType.PHYSICAL, null)
	assert_true(is_equal_approx(lord.get_taken_mult(sword_hit(10)), 2.0), "struck from the open side it takes twice as much")
	assert_true(is_equal_approx(lord.get_taken_mult(tower_hit), 0.3), "a tower gets little through")
	commander.global_position = lord.feet() - lord.armour.middle_of(side) * 3.0
	assert_true(is_equal_approx(lord.get_taken_mult(sword_hit(10)), 0.3), "nor does the sword from another side")
	commander.global_position = lord.feet() + lord.armour.middle_of(side) * 3.0
	var before := lord.current_armor_hp
	for i in 6:
		lord.take_damage(sword_hit(10))
	assert_true(not lord.armour.lost[side] and lord.current_armor_hp == before and lord.armour.worn[side] == 120.0, "a few cuts are not enough for a plate, and cost it no HP")
	for i in 10:
		if not lord.armour.lost[side]:
			lord.take_damage(sword_hit(10))
	assert_true(lord.armour.lost[side] and before - lord.current_armor_hp == 140, "enough of it tears the plate off, with a fifth of the armour (%d)" % (before - lord.current_armor_hp))
	assert_true(not (lord.model().find_child("PlateChest", true, false) as Node3D).visible, "which is gone from its body")
	assert_true(is_equal_approx(lord.get_taken_mult(sword_hit(10)), 0.4375) and is_equal_approx(lord.get_taken_mult(tower_hit), 0.4375), "and with a plate less more gets through all round")
	assert_true(lord.armour.side_after(&"armour_stomp") == LordArmour.Flank.RIGHT, "the next one of that move is the next side round")
	before = lord.current_armor_hp
	lord.take_damage(sword_hit(100))
	assert_true(before - lord.current_armor_hp == 44, "a hit anywhere else still costs it HP (%d)" % (before - lord.current_armor_hp))
	await over()
	set_hp_share(lord, 0.52)
	for i in 4:
		lord.take_damage(sword_hit(50))
	assert_true(lord.current_armor_hp == 0 and lord.current_core_hp == lord.max_core_hp, "what breaks the armour goes no further")
	await until(func() -> bool: return lord.stage == 2 and lord.current_phase == Enums.BossPhase.EXPOSED, 6.0)
	await frames(3)
	assert_true(lord.stage == 2 and lord.armour.compass == null and is_equal_approx(lord.get_taken_mult(sword_hit(10)), 1.0), "in the flesh there is no ring and no armour")


func test_charge() -> void:
	await setup(9.0)
	var from := lord.feet()
	lord.start_move_id(&"lord_charge", commander)
	assert_true(_marks.any(DemonArea.is_mark) and lord.feet().is_equal_approx(from), "the charge warns before it goes")
	await until(func() -> bool: return lord.armour.is_open(), 5.0)
	assert_true(hurt() and flat(from, lord.feet()) > 9.0 and lord.collision_layer != 0, "and runs through the commander")
	await setup(9.0)
	await play_and_leave(&"lord_charge")
	assert_true(not hurt(), "who steps aside is not hit")


## A pillar in the way of the sword, and of the charge comes down, and they are caught in it.
func test_pillars() -> void:
	var field := StonePillars.find(get_tree())
	for id: StringName in [&"great_cleave", &"lord_charge"]:
		await setup(9.0)
		field.restore()
		await frames(3)
		var pillar := get_tree().get_nodes_in_group(StonePillars.GROUP)[6] as CollisionShape3D
		var middle := pillar.global_position * Vector3(1.0, 0.0, 1.0)
		var way := middle.normalized().cross(Vector3.UP)
		lord.global_position = middle - way * 7.0
		commander.global_position = middle + way * 3.0
		await frames(2)
		lord.start_move_id(id, commander)
		await until(func() -> bool: return lord.armour.is_open(), 5.0)
		var sides := lord.armour.left.filter(func(t: float) -> bool: return t > 0.0).size()
		assert_true(not field.stands(pillar) and left("PillarFall").size() + level.find_children("PillarFall*", "", true, false).size() > 0, "%s brings the pillar down" % id)
		assert_true(sides == 4, "%s opens %d sides" % [id, sides])
		await over()
		await frames(3)
		var ray := PhysicsRayQueryParameters3D.create(middle - way * 4.0 + Vector3.UP, middle + way * 4.0 + Vector3.UP, Tower.SHOT_BLOCKER_LAYER)
		assert_true(lord.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "%s: nothing is safe behind it any more" % id)
	field.restore()
	await frames(3)
	assert_true(get_tree().get_nodes_in_group(StonePillars.GROUP).size() == 9, "all nine stand again")


func test_cut() -> void:
	for id: StringName in LordArmour.OPENS:
		await setup(6.0)
		lord.start_move_id(id, commander)
		await until(func() -> bool: return lord.move_time >= 0.5, 5.0)
		lord.stop_attack_sequence()
		# Nothing of its own accord while the test looks for what the cut move still does.
		lord._rest = 100000.0
		await frames(3)
		var clear := lord.placed().is_empty() and lord.lift == 0.0 and lord.collision_layer != 0 and lord._marks.is_empty()
		await frames(110)
		assert_true(clear and not hurt() and not commander.is_stunned, "%s cut short leaves nothing" % id)


func test_stages() -> void:
	await setup(6.0)
	var model := lord.find_child("DemonLordModel", true, false) as DemonLordModel
	var plate := model.find_child("PlateChest", true, false) as Node3D
	var wing := model.find_child("WingL", true, false) as Node3D
	assert_true(plate.visible and not wing.visible, "it comes in armour")
	set_hp_share(lord, 0.4)
	await frames(3)
	assert_true(lord.stage == 2 and not plate.visible and not wing.visible, "the rite is held without it")
	lord.put_in_stage(3)
	await frames(3)
	assert_true(lord.stage == 3 and not plate.visible and wing.visible, "the true body has wings and no armour")
	lord.start_move_id(&"pounce", commander)
	await frames(10)
	lord.kill_as_commander()
	await frames(4)
	assert_true(lord.is_dead and left("LordShadow").is_empty() and get_tree().get_nodes_in_group(&"enemy").is_empty(), "dead it leaves nothing")
	assert_true(is_instance_valid(lord) and lord.find_child("Death", true, false) != null, "it falls before it is gone")
	assert_true(await until(func() -> bool: return get_tree().get_nodes_in_group(&"boss").is_empty(), 9.0), "it burns to nothing")
	assert_true(await until(func() -> bool: return left("LordSoul").is_empty() and left("LordGhost").is_empty(), 3.0), "and so do the souls it let go")


## Emptied before its last stage it falls as if dead, pays nothing, and rises with a full bar.
func test_false_death() -> void:
	await setup(4.0)
	set_hp_share(lord, 0.05)
	await frames(3)
	var paid := [0]
	var on_paid := func() -> void: paid[0] += 1
	EventBus.boss_defeated.connect(on_paid)
	lord.start_move_id(&"abyss_pit", commander)
	await frames(5)
	lord.take_damage(sword_hit(5000))
	await frames(3)
	assert_true(lord.is_down() and not lord.is_dead and lord.current_core_hp == 0 and lord.move == null, "it falls")
	assert_true(not lord.can_be_targeted() and lord.take_damage(sword_hit(500)) == 0 and lord.placed().is_empty(), "nothing reaches it and nothing of it is left")
	await until(func() -> bool: return not lord.is_down(), 6.0)
	assert_true(lord.stage == 3 and lord.current_core_hp == 1400 and lord.max_armor_hp == 0 and is_equal_approx(lord.get_hp_fraction(), 1.0), "it rises with all of its HP")
	assert_true(paid[0] == 0 and lord.is_in_group(&"enemy") and lord._get_phase_name() == &"STAGE_3", "and nothing was paid for it")
	await frames(5)
	var skin := lord.model().find_child("Body", true, false) as MeshInstance3D
	assert_true(not (skin.get_active_material(0) as ShaderMaterial).shader.resource_path.ends_with("demon_lord_ash.gdshader"), "its skin is its own again")
	lord.take_damage(sword_hit(5000))
	await frames(3)
	assert_true(lord.is_dead and paid[0] == 1, "the second time it is dead, and paid for once")
	EventBus.boss_defeated.disconnect(on_paid)


## Walking, the foot that stands stays where it was put down.
func test_feet() -> void:
	await setup(20.0)
	var model := lord.find_child("DemonLordModel", true, false) as DemonLordModel
	var worst := 0.0
	var steps := [0]
	model.stepped.connect(func() -> void: steps[0] += 1)
	var from := lord.global_position
	var was: Array[Vector3] = [Vector3.INF, Vector3.INF]
	for i in 240:
		await get_tree().process_frame
		for k in 2:
			var stands: bool = not model._gait.in_swing(k) and model._on_feet >= 1.0
			var at: Vector3 = model._gait.spots[k]
			if stands and was[k].is_finite():
				worst = maxf(worst, at.distance_to(was[k]))
			was[k] = at if stands else Vector3.INF
	assert_true(flat(from, lord.global_position) > 2.0 and steps[0] >= 2, "it walks up step by step (%.1f m, %d steps)" % [flat(from, lord.global_position), steps[0]])
	assert_true(worst < 0.01, "a standing foot does not slide (%.3f m)" % worst)


## Three demons of three kinds come out of portals round it every 30 seconds, whatever else it does.
func test_call() -> void:
	await setup(8.0)
	var numbers := lord.own()
	var called := func() -> Array: return get_tree().get_nodes_in_group(&"enemy").filter(func(unit: Node) -> bool: return unit != lord and not (unit as Enemy).is_dead)
	assert_true(is_equal_approx(numbers.call_every, 30.0) and numbers.call_count == 3, "three every 30 seconds")
	var before: int = called.call().size()
	lord.call_up.left = numbers.call_warning + 0.1
	await until(func() -> bool: return not get_tree().root.find_children("*", "AbyssPortal", true, false).is_empty(), 2.0)
	assert_true(called.call().size() == before and lord.call_up._spots.size() == 3, "their portals show first")
	await until(func() -> bool: return lord.call_up.alive() == 3, 4.0)
	var kinds := {}
	var near := true
	for unit: Enemy in lord.call_up._called:
		kinds[unit.data.id] = true
		near = near and flat(unit.global_position, lord.global_position) < numbers.call_reach + 4.0
	assert_true(lord.call_up.alive() == 3 and kinds.size() == 3 and near, "then three of three kinds stand round it %s" % [kinds.keys()])
	assert_true(lord.call_up.left > 28.0 and lord.call_up._spots.is_empty(), "and the clock starts anew (%.1f s)" % lord.call_up.left)
	for i in 2:
		lord.call_up.left = numbers.call_warning + 0.05
		await until(func() -> bool: return lord.call_up.alive() == 6 + 3 * i, 4.0)
	lord.call_up.left = numbers.call_warning + 0.05
	await frames(150)
	assert_true(lord.call_up.alive() == 9 and lord.call_up._spots.is_empty(), "no more than nine of them at once (%d)" % lord.call_up.alive())
	for unit: Enemy in lord.call_up._called.duplicate():
		unit.health.died.emit()
	await frames(3)
	lord.call_up.left = numbers.call_warning + 0.05
	await frames(20)
	assert_true(lord.call_up._spots.size() == 3, "with room again it calls again")
	# Gone into the dark just before they come.
	lord.call_up.left = 0.1
	lord.vanish(true)
	await frames(3)
	assert_true(lord.call_up._spots.is_empty(), "gone into the dark its portals shut")
	lord.vanish(false)
	await frames(3)
	assert_true(lord.call_up._spots.size() == 3 and lord.call_up.alive() == 0 and lord.call_up.left > numbers.call_warning - 0.5,
		"back again, new ones give their whole warning (%.2f s)" % lord.call_up.left)
	lord._fall_down()
	await frames(5)
	assert_true(lord.call_up._spots.is_empty() and lord.call_up.alive() == 0, "as it falls the portals shut and nobody comes")
	await clean()


## A blow at the commander that reaches the barrier takes a little of its HP, once a move and never the last of it.
func test_aftershock() -> void:
	var barrier_hp := func(share: float) -> void: barrier.health.hp = roundi(barrier.health.max_hp * share)
	var lost := func(from: float) -> float: return from - float(barrier.health.hp) / barrier.health.max_hp
	var rings: Array[float] = []
	var count := func(share: float, _way: Vector3) -> void: rings.append(share)
	barrier.jarred.connect(count)
	for number in [1, 3]:
		await clean()
		await put_commander(at(9.0, CENTRE.y))
		lord = spawn_boss(&"demon_lord", at(12.0, CENTRE.y)) as DemonLord
		if number == 3:
			lord.put_in_stage(3)
		lord._rest = 100000.0
		await frames(3)
		barrier_hp.call(1.0)
		rings.clear()
		lord.start_move_id(&"hammer_quake" if number == 1 else &"lord_slashes", commander)
		await until(func() -> bool: return lord.move == null, 25.0)
		assert_true(is_equal_approx(lost.call(1.0), 0.02) and rings.size() > 1, "stage %d: a move of several blows takes 2%% once (%.3f, %d rings)" % [number, lost.call(1.0), rings.size()])
	var m := lord.boss().find_move(&"black_apocalypse")
	var ground := DemonArea.circle(lord.feet(), m.size)
	var strike_with := func(id: StringName, share: float) -> float:
		barrier_hp.call(share)
		lord._has_shaken = false
		lord.strike_hero([ground], lord.boss().find_move(id), false)
		return lost.call(share)
	assert_true(is_equal_approx(strike_with.call(&"black_apocalypse", 1.0), 0.05), "the end of all takes 5%")
	rings.clear()
	assert_true(is_equal_approx(strike_with.call(&"abyss_eye", 1.0), 0.0) and rings.size() == 1, "the eye nothing, though it rings")
	assert_true(is_equal_approx(strike_with.call(&"black_apocalypse", 0.12), 0.02), "a tenth is always left")
	assert_true(is_equal_approx(strike_with.call(&"black_apocalypse", 0.05), 0.0), "and below that it takes nothing")
	barrier_hp.call(1.0)
	lord._has_shaken = false
	lord.strike_hero([DemonArea.circle(lord.feet(), 1.0)], m, false)
	assert_true(is_equal_approx(lost.call(1.0), 0.0), "a blow that does not reach it leaves it alone")
	# With the commander away the barrier is what it strikes at.
	commander.health.hp = 0
	Enemy.invalidate_node_cache()
	lord.land(DemonArea.circle(lord.feet(), 12.0), lord.boss().find_move(&"armour_stomp"))
	var plain: float = lost.call(1.0)
	barrier_hp.call(0.02)
	lord.land(DemonArea.circle(lord.feet(), 12.0), lord.boss().find_move(&"armour_stomp"))
	assert_true(plain > 0.0 and lost.call(0.02) > 0.0, "a blow at the barrier itself is a plain one, below a tenth too (%.3f)" % plain)
	commander.health.hp = 100000
	Enemy.invalidate_node_cache()
	barrier.jarred.disconnect(count)
	barrier_hp.call(1.0)
	await clean()


## A heavy blow shakes the camera once and holds the game for a moment; one that strikes nothing or falls far off does not.
func test_feel() -> void:
	var numbers := (load("res://data/bosses/demon/demon_lord.tres") as DemonLordData).feel
	var shakes: Array[Array] = []
	var on_shake := func(much: float, source: StringName) -> void: shakes.append([much, source])
	EventBus.screen_shake_requested.connect(on_shake)
	await setup(5.0)
	shakes.clear()
	lord.start_move_id(&"great_cleave", commander)
	var held: float = await longest_stop(3.0)
	assert_true(hurt() and shakes.size() == 1 and shakes[0][1] == &"boss_impact", "a heavy blow is one impact shake %s" % [shakes])
	var wanted: float = numbers.find_cue(&"great_cleave").stop_hit
	assert_true(held > wanted * 0.5 and held <= TimeManager.HIT_STOP_MAX + 0.05, "and holds the game for a moment (%.3f s of %.3f)" % [held, wanted])
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "which then runs on as before")
	await setup(5.0)
	shakes.clear()
	lord.start_move_id(&"wide_sweep", commander)
	await frames(6)
	commander.global_position = lord.global_position - lord._facing() * 14.0
	held = await longest_stop(2.5)
	assert_true(not hurt() and shakes.is_empty() and held == 0.0, "a sweep through empty air is not felt %s" % [shakes])
	lord.feel(&"pounce", true, commander.global_position + Vector3(numbers.far + 1.0, 0.0, 0.0))
	assert_true(shakes.is_empty(), "nor is a blow far off")
	await frames(20)
	lord.feel(&"armour_stomp", true, commander.global_position)
	lord.feel(&"eyes_last", true, commander.global_position)
	lord.feel(&"pounce", true, commander.global_position)
	var sum := 0.0
	for shake in shakes:
		sum += shake[0]
	assert_true(is_equal_approx(sum, numbers.find_cue(&"pounce").strength(true)), "blows on top of each other are as strong as the strongest (%.2f)" % sum)
	await longest_stop(0.6)
	shakes.clear()
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	lord.feel(&"armour_stomp", true, commander.global_position)
	held = await longest_stop(0.5)
	assert_true(held == 0.0 and shakes[0][0] < numbers.find_cue(&"armour_stomp").strength(true), "with less flashing it only shakes, and less")
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	EventBus.screen_shake_requested.disconnect(on_shake)


## Every move is felt and heard: a cue of its own weight, and a file for each sound of the voice. Pillars that fall together
## come down as one.
func test_voice_and_weight() -> void:
	var data := load("res://data/bosses/demon/demon_lord.tres") as DemonLordData
	var unfelt: Array = data.moves.filter(func(m: DemonBossMove) -> bool: return m.id != &"soul_reap" and data.feel.find_cue(m.id) == null)
	assert_true(unfelt.is_empty(), "every blow has its weight")
	var mute: Array = DemonLordSfx.CUES.keys().filter(func(cue: StringName) -> bool:
		var takes: int = DemonLordSfx.CUES[cue][2]
		return not ResourceLoader.exists("res://audio/sfx/demon_lord/%s.wav" % (cue if takes == 0 else StringName("%s_%d" % [cue, takes]))))
	assert_true(mute.is_empty(), "every sound has its file %s" % [mute])
	await setup(6.0)
	var field := StonePillars.find(get_tree())
	field.restore()
	await frames(3)
	var shakes: Array[float] = []
	var on_shake := func(much: float, _source: StringName) -> void: shakes.append(much)
	EventBus.screen_shake_requested.connect(on_shake)
	for pillar: Node3D in get_tree().get_nodes_in_group(StonePillars.GROUP):
		lord.break_pillar(pillar, Vector3.FORWARD)
	await frames(75)
	EventBus.screen_shake_requested.disconnect(on_shake)
	var most: float = data.feel.find_cue(&"pillar_breaks").strength(true) + data.feel.find_cue(&"pillar_lands").strength(true)
	var sum := 0.0
	for much in shakes:
		sum += much
	assert_true(sum <= most + 0.001 and shakes.size() <= 2, "nine pillars at once shake no harder than one %s" % [shakes])
	field.restore()
	await frames(3)


## Real seconds of the longest hit stop in the next seconds of real time.
func longest_stop(seconds: float) -> float:
	var from := TimeManager.real_time
	var began := -1.0
	var longest := 0.0
	while TimeManager.real_time - from < seconds:
		await get_tree().process_frame
		if not TimeManager.is_hit_stopped():
			began = -1.0
			continue
		if began < 0.0:
			began = TimeManager.real_time
		longest = maxf(longest, TimeManager.real_time - began)
	return longest


## Left to itself in its first and its last stage it plays different moves and stays on the ground it can walk.
func test_alone() -> void:
	for share: float in [1.0, 0.25]:
		await setup(6.0, share)
		var played := {}
		var worst := [INF, 0.0]
		lord.move_started.connect(func(id: StringName) -> void: played[id] = true)
		lord._rest = 0.0
		await until(func() -> bool:
			worst[0] = minf(worst[0], lord.barrier_gap(lord.feet()))
			var map := lord.get_world_3d().navigation_map
			worst[1] = maxf(worst[1], flat(NavigationServer3D.map_get_closest_point(map, lord.feet()), lord.feet()))
			return played.size() >= 4, 60.0)
		assert_true(played.size() >= 3, "at %d%% it plays its moves: %s" % [roundi(share * 100.0), played.keys()])
		assert_true(worst[0] > 0.5 and worst[1] < 2.0, "never in the barrier nor off the ground (%.1f, %.1f)" % worst)
	await clean()


## The way a run goes: the seals of the victory wave are still there when the hidden boss comes behind it.
func test_seals_of_the_run() -> void:
	await clean()
	waves.enemy_container = level
	for i in 9:
		rules.add_seal()
	waves.fixed_bosses = {10: &"black_dragon", GameConfig.victory_wave: &"brood_queen"}
	EventBus.wave_started.emit(10, true)
	waves._clear_wave(10, 10)
	assert_true(rules.seals == 0 and rules.boss_notches() == 0, "an ordinary boss wave uses its seals up")
	for i in 9:
		rules.add_seal()
	waves.current_wave = GameConfig.victory_wave
	EventBus.wave_started.emit(GameConfig.victory_wave, true)
	waves._clear_wave(GameConfig.victory_wave, GameConfig.victory_wave)
	assert_true(rules.seals == 9, "clearing the victory wave keeps them")
	waves._begin_fake_victory()
	waves._on_hidden_victory_closed()
	waves._start_hidden_fight()
	var hidden := waves._boss_instance as DemonLord
	assert_true(hidden != null and hidden.notches == 9, "the Demon Lord comes with them")
	if hidden != null:
		assert_true(hidden.eclipse.beats_of(hidden.boss().find_move(&"eclipse")) == 5, "and its sun burns longer for them")
	EventBus.hidden_wave_ended.emit()
	assert_true(rules.seals == 0 and rules.boss_notches() == 0, "once it has fallen they start over")
	waves.hidden_wave = WaveManager.HiddenWave.NONE
	TimeManager.reset()
	await clean()
